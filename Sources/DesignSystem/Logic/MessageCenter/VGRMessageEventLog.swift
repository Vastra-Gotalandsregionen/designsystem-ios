import Foundation

/// A period during which a condition, such as a threshold warning, applied.
public struct VGRMessageEvent: Codable, Hashable, Sendable {
    /// The condition, for example "headache"
    public let key: String
    /// When the condition was first seen as active
    public let start: Date
    /// When the condition was first seen as no longer active. nil while it still applies
    public var end: Date?
    /// Stable id: the key and the day the event started, for example "headache-2026-12-28".
    /// Set when the event is created and stored, so it does not change with the time zone
    public let id: String

    public init(key: String, start: Date, end: Date? = nil) {
        self.key = key
        self.start = start
        self.end = end
        let day = start.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        self.id = "\(key)-\(day)"
    }
}

/// Turns a condition that is recalculated over and over into events with a start and an end.
public protocol VGRMessageEventLogging {
    func update(key: String, isActive: Bool, now: Date)
    func events(for key: String) -> [VGRMessageEvent]
}

/// Keeps the events as a JSON encoded list in a `VGRMessageStorage`, so threshold warnings
/// get a date and stay in the message center as history after they stop applying.
public final class VGRMessageEventLog: VGRMessageEventLogging {
    private let storage: VGRMessageStorage
    private let key: String

    public init(storage: VGRMessageStorage, key: String) {
        self.storage = storage
        self.key = key
    }

    private var allEvents: [VGRMessageEvent] {
        get {
            guard let data = storage.data(for: key),
                  let events = try? JSONDecoder().decode([VGRMessageEvent].self, from: data) else { return [] }
            return events
        }
        set {
            storage.set(try? JSONEncoder().encode(newValue), for: key)
        }
    }

    /// Records the current state of a condition:
    /// - active with no open event: the latest event is reopened if it ended the same day, otherwise a new event
    ///   starts at `now`. Reopening keeps ids unique, since an id names the day the event started
    /// - not active with an open event: that event ends at `now`
    /// - otherwise nothing changes
    public func update(key: String, isActive: Bool, now: Date) {
        var events = allEvents
        let openIndex = events.firstIndex { $0.key == key && $0.end == nil }

        switch (isActive, openIndex) {
        case (false, .some(let index)):
            events[index].end = now
        case (true, .none):
            if let latestIndex = latestIndex(of: key, in: events),
               let end = events[latestIndex].end,
               Calendar.current.isDate(end, inSameDayAs: now) {
                events[latestIndex].end = nil
            } else {
                events.append(VGRMessageEvent(key: key, start: now, end: nil))
            }
        default:
            return
        }
        allEvents = events
    }

    private func latestIndex(of key: String, in events: [VGRMessageEvent]) -> Int? {
        events.indices
            .filter { events[$0].key == key }
            .max { events[$0].start < events[$1].start }
    }

    /// The events for `key`, newest first
    public func events(for key: String) -> [VGRMessageEvent] {
        allEvents
            .filter { $0.key == key }
            .sorted { $0.start > $1.start }
    }
}
