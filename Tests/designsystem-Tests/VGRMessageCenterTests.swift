import XCTest
@testable import DesignSystem

/// Covers the message center logic: read status, the event log for threshold warnings and grouping by month.
final class VGRMessageCenterTests: XCTestCase {

    private var storage: VGRInMemoryMessageStorage!
    private let day1 = Date(timeIntervalSince1970: 1_800_000_000)
    private var day2: Date { day1.addingTimeInterval(86_400) }
    private var day3: Date { day1.addingTimeInterval(2 * 86_400) }

    override func setUp() {
        storage = VGRInMemoryMessageStorage()
    }

    private func message(_ id: String, date: Date? = nil, category: VGRMessageCategory = .news) -> VGRMessage {
        VGRMessage(id: id, category: category, title: "Title \(id)", text: "Text", date: date ?? day1, iconName: nil)
    }

    // MARK: - Read status

    func testMarkReadMakesMessageRead() {
        let store = VGRMessageReadStore(storage: storage, key: "read")
        XCTAssertFalse(store.isRead("a"))
        store.markRead("a")
        XCTAssertTrue(store.isRead("a"))
    }

    func testUnreadCountIgnoresRead() {
        let store = VGRMessageReadStore(storage: storage, key: "read")
        store.markRead("b")
        let messages = [message("a"), message("b"), message("c")]
        XCTAssertEqual(store.unreadCount(in: messages), 2)
    }

    func testReadStatusSurvivesNewInstanceOfStore() {
        VGRMessageReadStore(storage: storage, key: "read").markRead("a")
        XCTAssertTrue(VGRMessageReadStore(storage: storage, key: "read").isRead("a"))
    }

    func testKeychainStorageRoundTrip() throws {
        let keychain = VGRKeychainMessageStorage(service: "test.\(UUID().uuidString)")
        let data = Data("hello".utf8)
        keychain.set(data, for: "key")
        guard let stored = keychain.data(for: "key") else {
            throw XCTSkip("Keychain is not available in this test environment (no host app)")
        }
        XCTAssertEqual(stored, data)
        keychain.set(nil, for: "key")
        XCTAssertNil(keychain.data(for: "key"))
    }

    // MARK: - Event log

    func testFirstActiveUpdateStartsEvent() {
        let log = VGRMessageEventLog(storage: storage, key: "events")
        log.update(key: "headache", isActive: true, now: day1)
        let events = log.events(for: "headache")
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.start, day1)
        XCTAssertNil(events.first?.end)
    }

    func testRepeatedActiveUpdatesKeepOneEvent() {
        let log = VGRMessageEventLog(storage: storage, key: "events")
        log.update(key: "headache", isActive: true, now: day1)
        log.update(key: "headache", isActive: true, now: day2)
        log.update(key: "headache", isActive: true, now: day3)
        let events = log.events(for: "headache")
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.start, day1)
    }

    func testInactiveUpdateEndsEvent() {
        let log = VGRMessageEventLog(storage: storage, key: "events")
        log.update(key: "headache", isActive: true, now: day1)
        log.update(key: "headache", isActive: false, now: day2)
        XCTAssertEqual(log.events(for: "headache").first?.end, day2)
    }

    func testEndedEventStaysInHistory() {
        let log = VGRMessageEventLog(storage: storage, key: "events")
        log.update(key: "headache", isActive: true, now: day1)
        log.update(key: "headache", isActive: false, now: day2)
        XCTAssertEqual(log.events(for: "headache").count, 1)
    }

    func testReactivationCreatesNewEvent() {
        let log = VGRMessageEventLog(storage: storage, key: "events")
        log.update(key: "headache", isActive: true, now: day1)
        log.update(key: "headache", isActive: false, now: day2)
        log.update(key: "headache", isActive: true, now: day3)
        let events = log.events(for: "headache")
        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events.first?.start, day3)
        XCTAssertNil(events.first?.end)
    }

    func testInactiveWithoutEventDoesNothing() {
        let log = VGRMessageEventLog(storage: storage, key: "events")
        log.update(key: "headache", isActive: false, now: day1)
        XCTAssertTrue(log.events(for: "headache").isEmpty)
    }

    func testEventIdUsesKeyAndStartDay() {
        let log = VGRMessageEventLog(storage: storage, key: "events")
        log.update(key: "headache", isActive: true, now: day1)
        XCTAssertEqual(log.events(for: "headache").first?.id, "headache-2027-01-15")
    }

    func testEventsForOtherKeysAreSeparate() {
        let log = VGRMessageEventLog(storage: storage, key: "events")
        log.update(key: "headache", isActive: true, now: day1)
        log.update(key: "medication", isActive: false, now: day1)
        XCTAssertTrue(log.events(for: "medication").isEmpty)
        XCTAssertEqual(log.events(for: "headache").count, 1)
    }
}
