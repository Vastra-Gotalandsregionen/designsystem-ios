import Foundation

/// The app's own condition for asking for an App Store rating, for example "at least five registered seizures".
///
/// This is the only part of the rating feature an app implements. The shared rules (time since download,
/// time since the last request, the dwell time on a screen) live in `VGRAppRatingEligibility` and
/// `View.appRatingTrigger(screen:criteria:)`.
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
