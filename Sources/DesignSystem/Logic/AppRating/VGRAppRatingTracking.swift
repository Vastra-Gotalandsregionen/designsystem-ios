import Foundation

/// The Matomo category of the rating events: `app_rating`. Shared with Android.
public enum VGRAppRatingTrackingScreen: TrackableScreen {
    case appRating

    public var identifier: String { "app_rating" }
}

/// The Matomo events of the rating feature. Shared with Android.
///
/// Only the request is tracked: Apple does not say whether the prompt was shown or whether the user
/// rated the app. Android's `review_request_failed` has no iOS counterpart, since Apple's call never fails.
public enum VGRAppRatingInteraction: TrackableInteraction, Equatable {
    /// All conditions held and the app asked StoreKit for the rating prompt. The name is the screen.
    case reviewRequested(VGRAppRatingSource)

    public var action: String {
        switch self {
            case .reviewRequested: return "review_requested"
        }
    }

    public var name: String? {
        switch self {
            case .reviewRequested(let source): return source.rawValue
        }
    }
}
