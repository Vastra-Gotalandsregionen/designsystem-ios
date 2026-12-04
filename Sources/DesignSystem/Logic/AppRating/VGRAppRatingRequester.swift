import Foundation

/// Asks for an App Store rating when `VGRAppRatingEligibility` allows it, and records the request.
///
/// On a request it stores the date, sends `app_rating / review_requested / <source>` to Matomo and
/// calls `requestReview` (SwiftUI's `RequestReviewAction`). Apple then decides whether the prompt
/// is shown: at most three times in 365 days, always in development builds, never in TestFlight.
@MainActor
public struct VGRAppRatingRequester {
    let eligibility: VGRAppRatingEligibility
    let settings: VGRAppRatingSettings
    let now: () -> Date
    let track: @MainActor (VGRAppRatingSource) -> Void

    /// - Parameters:
    ///   - eligibility: The rules for when to ask.
    ///   - settings: Where the date of the request is stored. Use the same as `eligibility`'s.
    ///   - now: The clock.
    ///   - track: Reports the request. Defaults to Matomo via `Tracker.shared`.
    public init(
        eligibility: VGRAppRatingEligibility = VGRAppRatingEligibility(),
        settings: VGRAppRatingSettings = VGRAppRatingSettings(),
        now: @escaping () -> Date = { Date() },
        track: @escaping @MainActor (VGRAppRatingSource) -> Void = { source in
            Tracker.shared.trackEvent(VGRAppRatingInteraction.reviewRequested(source), on: VGRAppRatingTrackingScreen.appRating)
        }
    ) {
        self.eligibility = eligibility
        self.settings = settings
        self.now = now
        self.track = track
    }

    /// Asks for a rating if the app may ask now.
    ///
    /// When the calling task is cancelled during the check, for example because the user left the screen,
    /// nothing happens: no date is stored, nothing is tracked and the prompt is not requested.
    ///
    /// - Returns: Whether the request was made.
    @discardableResult
    public func requestIfEligible(from source: VGRAppRatingSource,
                                  criteria: any VGRAppRatingCriteria,
                                  requestReview: @MainActor () -> Void) async -> Bool {
        guard await eligibility.isEligible(criteria: criteria), !Task.isCancelled else { return false }
        request(from: source, requestReview: requestReview)
        return true
    }

    /// Asks for a rating without checking the rules. For developer menus.
    public func request(from source: VGRAppRatingSource, requestReview: @MainActor () -> Void) {
        settings.lastRequestedAt = now()
        track(source)
        requestReview()
    }
}
