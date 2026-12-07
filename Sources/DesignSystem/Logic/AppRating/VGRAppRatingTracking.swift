import Foundation

/// The Matomo event of the rating feature, shared with Android: `review_requested` without a name,
/// on the app's own screen as category (for example `calendar` or `overview`).
///
/// Only the request is tracked: Apple does not say whether the prompt was shown or whether the user
/// rated the app. Android's `review_request_failed` has no iOS counterpart, since Apple's call never fails.
public enum VGRAppRatingInteraction: TrackableInteraction, Equatable {
    /// All conditions held and the app asked StoreKit for the rating prompt.
    case reviewRequested

    public var action: String {
        switch self {
            case .reviewRequested: return "review_requested"
        }
    }
}
