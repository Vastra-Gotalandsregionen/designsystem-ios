import Foundation
import OSLog
import StoreKit

/// Decides whether the app may ask for an App Store rating right now.
///
/// All of these must hold:
/// - at least `minimumMonthsSinceInstall` months since the app was first downloaded,
/// - at least `minimumMonthsBetweenRequests` months since the last request (or no request yet),
/// - the app's own `VGRAppRatingCriteria`.
///
/// The download date comes from `AppTransaction.originalPurchaseDate`, which survives reinstalls.
/// It is stored in `VGRAppRatingSettings` once known, so StoreKit is asked once per installation, not per visit.
/// When it cannot be read (no network, the simulator without a StoreKit configuration) the answer is
/// "not now": the next visit tries again, rather than guessing a date.
@MainActor
public struct VGRAppRatingEligibility {
    /// Months from the first download until the app may ask.
    public static let minimumMonthsSinceInstall = 2
    /// Months between two requests.
    public static let minimumMonthsBetweenRequests = 6

    private static let logger = Logger(subsystem: "DesignSystem", category: "AppRating")

    let settings: VGRAppRatingSettings
    let installDate: @MainActor () async -> Date?
    let now: () -> Date
    let calendar: Calendar

    /// - Parameters:
    ///   - settings: Where the date of the last request is stored.
    ///   - installDate: Returns when the app was first downloaded, or `nil` if unknown. Injectable for tests.
    ///   - now: The clock. Injectable for tests.
    ///   - calendar: The calendar used for month arithmetic.
    public init(
        settings: VGRAppRatingSettings = VGRAppRatingSettings(),
        installDate: @escaping @MainActor () async -> Date? = { await VGRAppRatingEligibility.appTransactionInstallDate() },
        now: @escaping () -> Date = { Date() },
        calendar: Calendar = .current
    ) {
        self.settings = settings
        self.installDate = installDate
        self.now = now
        self.calendar = calendar
    }

    /// Whether the app may ask for a rating now. The cheap checks run first, the app's criteria last.
    public func isEligible(criteria: any VGRAppRatingCriteria) async -> Bool {
        let now = now()

        if let lastRequestedAt = settings.lastRequestedAt,
           let nextAllowed = calendar.date(byAdding: .month, value: Self.minimumMonthsBetweenRequests, to: lastRequestedAt),
           now < nextAllowed {
            return false
        }

        guard let installedAt = await storedOrReadInstallDate(),
              let allowedFrom = calendar.date(byAdding: .month, value: Self.minimumMonthsSinceInstall, to: installedAt),
              now >= allowedFrom else {
            return false
        }

        return await criteria.hasEnoughEntries()
    }

    /// The download date from settings, or read once with `installDate` and stored.
    /// An unknown date is not stored, so the next visit reads it again.
    private func storedOrReadInstallDate() async -> Date? {
        if let stored = settings.installedAt {
            return stored
        }
        let read = await installDate()
        if let read {
            settings.installedAt = read
        }
        return read
    }

    /// The date the user first downloaded the app, from StoreKit's app transaction.
    ///
    /// The date only gates when to ask, so an unverified transaction is accepted as well.
    public static func appTransactionInstallDate() async -> Date? {
        do {
            let result = try await AppTransaction.shared
            return result.unsafePayloadValue.originalPurchaseDate
        } catch {
            logger.info("No app transaction, skipping the rating request: \(error.localizedDescription)")
            return nil
        }
    }
}
