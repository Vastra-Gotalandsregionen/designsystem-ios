import Foundation

/// Storage for the message center: one `Data` value per key.
/// The message center stores which messages are read and when threshold warnings started.
public protocol VGRMessageStorage: AnyObject {
    func data(for key: String) -> Data?
    /// Stores `data` under `key`. nil removes the value
    func set(_ data: Data?, for key: String)
}

/// Storage in UserDefaults. Removed together with the app.
public final class VGRUserDefaultsMessageStorage: VGRMessageStorage {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func data(for key: String) -> Data? {
        defaults.data(forKey: key)
    }

    public func set(_ data: Data?, for key: String) {
        if let data {
            defaults.set(data, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
}

/// Storage kept in memory, for tests and previews.
public final class VGRInMemoryMessageStorage: VGRMessageStorage {
    private var values: [String: Data] = [:]

    public init() {}

    public func data(for key: String) -> Data? {
        values[key]
    }

    public func set(_ data: Data?, for key: String) {
        values[key] = data
    }
}
