import Foundation
import Observation

/// Holds the messages of the message center grouped by month, and their read status.
///
/// No `ViewState`: the messages are passed in and the read status is read synchronously, so nothing loads.
@MainActor
@Observable
public final class VGRMessageCenterViewModel {
    private let readStore: VGRMessageReadStoring
    private let messages: [VGRMessage]

    /// The messages by month, newest month first
    public private(set) var sections: [VGRMessageSection]
    /// The number of messages that are not read
    public private(set) var unreadCount: Int = 0
    /// Ids read during this session, so rows update right away
    private var readIds: Set<String> = []

    public init(messages: [VGRMessage],
                readStore: VGRMessageReadStoring,
                now: Date = .now,
                calendar: Calendar = .current) {
        self.messages = messages
        self.readStore = readStore
        self.sections = VGRMessageSection.sections(for: messages, now: now, calendar: calendar)
        self.readIds = Set(messages.filter { readStore.isRead($0.id) }.map(\.id))
        self.unreadCount = messages.count - readIds.count
    }

    public func isRead(_ message: VGRMessage) -> Bool {
        readIds.contains(message.id)
    }

    /// Marks the message as read. Call it when the user opens the message
    public func select(_ message: VGRMessage) {
        readStore.markRead(message.id)
        readIds.insert(message.id)
        unreadCount = messages.count - readIds.count
    }
}
