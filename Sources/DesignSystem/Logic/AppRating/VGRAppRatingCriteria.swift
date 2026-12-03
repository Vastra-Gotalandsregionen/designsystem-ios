import Foundation

/// The app's own condition for asking for an App Store rating, for example "at least five registered seizures".
///
/// This is the only part of the rating feature an app implements. The shared rules (time since download,
/// time since the last request, the dwell time on a screen) live in `VGRAppRatingEligibility` and
/// `View.appRatingTrigger(source:criteria:)`.
///
/// ```swift
/// struct AttackCountCriteria: VGRAppRatingCriteria {
///     let service: AttackEventService
///     func hasEnoughEntries() async -> Bool { service.getAttackEventCount() >= 5 }
/// }
/// ```
@MainActor
public protocol VGRAppRatingCriteria {
    /// Whether the user has registered enough in the app to be asked for a rating.
    func hasEnoughEntries() async -> Bool
}

/// The screen a rating request was made from. Sent to Matomo as the event name.
///
/// The names are shared with Android, so add new ones here rather than in an app.
public struct VGRAppRatingSource: RawRepresentable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// The calendar screen.
    public static let calendar = VGRAppRatingSource(rawValue: "calendar")
    /// The overview screen.
    public static let overview = VGRAppRatingSource(rawValue: "overview")
}
