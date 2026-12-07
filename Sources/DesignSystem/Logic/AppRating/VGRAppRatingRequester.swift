import Foundation

/// Asks for an App Store rating when `VGRAppRatingEligibility` allows it, and records the request.
///
/// On a request it stores the date, sends `review_requested` to Matomo on the screen the user is on and
/// calls `requestReview` (SwiftUI's `RequestReviewAction`). Apple then decides whether the prompt
/// is shown: at most three times in 365 days, always in development builds, never in TestFlight.
@MainActor
public struct VGRAppRatingRequester {
    let eligibility: VGRAppRatingEligibility
    let settings: VGRAppRatingSettings
    let now: () -> Date
    let track: @MainActor (any TrackableScreen) -> Void

    /// - Parameters:
    ///   - eligibility: The rules for when to ask.
    ///   - settings: Where the date of the request is stored. Use the same as `eligibility`'s.
    ///   - now: The clock.
    ///   - track: Reports the request on the given screen. Defaults to Matomo via `Tracker.shared`.
    public init(
        eligibility: VGRAppRatingEligibility = VGRAppRatingEligibility(),
        settings: VGRAppRatingSettings = VGRAppRatingSettings(),
        now: @escaping () -> Date = { Date() },
        track: @escaping @MainActor (any TrackableScreen) -> Void = { screen in
            Tracker.shared.trackEvent(VGRAppRatingInteraction.reviewRequested, on: screen)
        }
    ) {
        self.eligibility = eligibility
        self.settings = settings
        self.now = now
        self.track = track
    }

    /// Asks for a rating if the app may ask now, and reports it on `screen`, the Matomo category.
    ///
    /// When the calling task is cancelled during the check, for example because the user left the screen,
    /// nothing happens: no date is stored, nothing is tracked and the prompt is not requested.
    ///
    /// - Returns: Whether the request was made.
    @discardableResult
    public func requestIfEligible(on screen: any TrackableScreen,
                                  criteria: any VGRAppRatingCriteria,
                                  requestReview: @MainActor () -> Void) async -> Bool {
        guard await eligibility.isEligible(criteria: criteria), !Task.isCancelled else { return false }
        settings.lastRequestedAt = now()
        track(screen)
        requestReview()
        return true
    }

    /// Asks for a rating without checking the rules. For developer menus: stores the date like a real
    /// request but sends nothing to Matomo, since developer menus are not tracked.
    public func requestWithoutRules(requestReview: @MainActor () -> Void) {
        settings.lastRequestedAt = now()
        requestReview()
    }
}
