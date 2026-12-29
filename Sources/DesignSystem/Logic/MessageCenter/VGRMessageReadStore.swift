import Foundation

/// Read status of messages, by message id.
public protocol VGRMessageReadStoring {
    func isRead(_ id: String) -> Bool
    func markRead(_ id: String)
}

/// Keeps the ids of read messages as a JSON encoded list in a `VGRMessageStorage`.
/// Read is separate from dismissed: a read message stays in the message center.
public final class VGRMessageReadStore: VGRMessageReadStoring {
    private let storage: VGRMessageStorage
    private let key: String

    public init(storage: VGRMessageStorage, key: String) {
        self.storage = storage
        self.key = key
    }

    private var readIds: Set<String> {
        guard let data = storage.data(for: key),
              let ids = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return Set(ids)
    }

    public func isRead(_ id: String) -> Bool {
        readIds.contains(id)
    }

    /// Marks the message as read. Does nothing if it already is
    public func markRead(_ id: String) {
        var ids = readIds
        guard ids.insert(id).inserted else { return }
        storage.set(try? JSONEncoder().encode(ids.sorted()), for: key)
    }

    /// The number of messages in `messages` that are not read
    public func unreadCount(in messages: [VGRMessage]) -> Int {
        let ids = readIds
        return messages.filter { !ids.contains($0.id) }.count
    }
}
