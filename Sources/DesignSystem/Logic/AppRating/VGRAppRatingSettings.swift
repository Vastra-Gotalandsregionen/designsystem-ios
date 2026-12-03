import Foundation

/// Stores when the app last asked for an App Store rating.
///
/// Only the date is stored. Apple never says whether the rating prompt was shown or whether the user
/// rated the app, so the date marks our request, not a rating.
public struct VGRAppRatingSettings {
    static let lastRequestedAtKey = "app_rating_last_requested_at"

    let defaults: UserDefaults

    /// - Parameter defaults: Where the date is stored. Injectable so tests can use an isolated suite.
    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// When the app last asked for a rating, or `nil` if it never has.
    public var lastRequestedAt: Date? {
        get { defaults.object(forKey: Self.lastRequestedAtKey) as? Date }
        nonmutating set { defaults.set(newValue, forKey: Self.lastRequestedAtKey) }
    }

    /// Forgets the last request, so the next eligible visit asks again. Used from developer menus.
    public func reset() {
        defaults.removeObject(forKey: Self.lastRequestedAtKey)
    }
}
