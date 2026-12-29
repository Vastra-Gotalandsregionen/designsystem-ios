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

    func testUserDefaultsStorageRoundTrip() throws {
        let suiteName = "VGRMessageCenterTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let storage = VGRUserDefaultsMessageStorage(defaults: defaults)
        let data = Data("hello".utf8)

        storage.set(data, for: "key")
        XCTAssertEqual(VGRUserDefaultsMessageStorage(defaults: defaults).data(for: "key"), data)

        storage.set(nil, for: "key")
        XCTAssertNil(storage.data(for: "key"))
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

    // MARK: - Sections by month

    private var swedishCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Stockholm") ?? .current
        calendar.locale = Locale(identifier: "sv_SE")
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        swedishCalendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }

    func testGroupsByMonthNewestFirst() {
        let messages = [message("a", date: date(2026, 8, 3)), message("b", date: date(2026, 9, 1))]
        let sections = VGRMessageSection.sections(for: messages, now: date(2026, 12, 1), calendar: swedishCalendar)
        XCTAssertEqual(sections.map(\.id), ["2026-09", "2026-08"])
    }

    func testSectionTitleCountsMessages() {
        let messages = (1...4).map { message("m\($0)", date: date(2026, 8, $0)) }
        let sections = VGRMessageSection.sections(for: messages, now: date(2026, 12, 1), calendar: swedishCalendar)
        XCTAssertEqual(sections.map(\.title), ["Augusti (4)"])
    }

    func testSectionTitleShowsYearOnlyForOtherYears() {
        let messages = [message("a", date: date(2026, 12, 20)), message("b", date: date(2027, 1, 5))]
        let sections = VGRMessageSection.sections(for: messages, now: date(2027, 1, 10), calendar: swedishCalendar)
        XCTAssertEqual(sections.map(\.title), ["Januari (1)", "December 2026 (1)"])
    }

    func testEmptyMonthsAreNotListed() {
        let messages = [message("a", date: date(2026, 8, 3)), message("b", date: date(2026, 10, 1))]
        let sections = VGRMessageSection.sections(for: messages, now: date(2026, 12, 1), calendar: swedishCalendar)
        XCTAssertEqual(sections.count, 2)
    }

    func testMessagesInSectionNewestFirst() {
        let messages = [message("old", date: date(2026, 8, 3)), message("new", date: date(2026, 8, 20))]
        let sections = VGRMessageSection.sections(for: messages, now: date(2026, 12, 1), calendar: swedishCalendar)
        XCTAssertEqual(sections.first?.messages.map(\.id), ["new", "old"])
    }

    // MARK: - View model and button

    @MainActor
    func testSelectMarksMessageRead() {
        let store = VGRMessageReadStore(storage: storage, key: "read")
        let first = message("a")
        let viewModel = VGRMessageCenterViewModel(messages: [first, message("b")], readStore: store)
        XCTAssertEqual(viewModel.unreadCount, 2)

        viewModel.select(first)

        XCTAssertTrue(viewModel.isRead(first))
        XCTAssertEqual(viewModel.unreadCount, 1)
        XCTAssertTrue(store.isRead("a"), "the read status is stored, not only kept in the view model")
    }

    @MainActor
    func testSectionsBuiltFromMessages() {
        let store = VGRMessageReadStore(storage: storage, key: "read")
        let messages = [message("a", date: date(2026, 8, 3)), message("b", date: date(2026, 9, 1))]
        let viewModel = VGRMessageCenterViewModel(messages: messages,
                                                  readStore: store,
                                                  now: date(2026, 12, 1),
                                                  calendar: swedishCalendar)
        XCTAssertEqual(viewModel.sections.map(\.title), ["September (1)", "Augusti (1)"])
    }

    func testAccessibilityLabelWithoutUnread() {
        XCTAssertEqual(VGRMessageCenterButton.accessibilityLabel(unreadCount: 0), "Meddelanden")
    }

    func testAccessibilityLabelWithUnread() {
        XCTAssertEqual(VGRMessageCenterButton.accessibilityLabel(unreadCount: 2), "Meddelanden, 2 olästa")
    }

    // MARK: - Date on news

    private func decodeVersion(_ json: String) throws -> VGRWhatsNewVersion {
        try JSONDecoder().decode(VGRWhatsNewVersion.self, from: Data(json.utf8))
    }

    func testWhatsNewDecodesDate() throws {
        let version = try decodeVersion("""
        { "id": "1.9.5", "title": "Ljust eller mörkt", "body": "Text", "date": "2026-12-08", "changes": [] }
        """)
        XCTAssertEqual(version.date, swedishCalendar.date(from: DateComponents(year: 2026, month: 12, day: 8)))
    }

    func testWhatsNewWithoutDateDecodes() throws {
        let version = try decodeVersion("""
        { "id": "1.9.5", "title": "Ljust eller mörkt", "body": "Text", "changes": [] }
        """)
        XCTAssertNil(version.date)
        XCTAssertEqual(version.title, "Ljust eller mörkt")
    }

    func testWhatsNewWithInvalidDateDecodesWithoutDate() throws {
        let version = try decodeVersion("""
        { "id": "1.9.5", "title": "T", "body": "B", "date": "8 december", "changes": [] }
        """)
        XCTAssertNil(version.date)
    }

    func testReactivationSameDayReopensEvent() {
        let log = VGRMessageEventLog(storage: storage, key: "events")
        log.update(key: "headache", isActive: true, now: day1)
        log.update(key: "headache", isActive: false, now: day1.addingTimeInterval(600))
        log.update(key: "headache", isActive: true, now: day1.addingTimeInterval(1200))
        let events = log.events(for: "headache")
        XCTAssertEqual(events.count, 1, "an event that ended the same day is reopened, so ids stay unique")
        XCTAssertNil(events.first?.end)
    }

    func testEventIdIsStoredNotRecomputed() throws {
        /// An event created in another time zone: its id names the day it started there, not here
        let stored = """
        [{ "key": "headache", "id": "headache-2026-12-28", "start": "2026-12-27T12:00:00Z" }]
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let events = try decoder.decode([VGRMessageEvent].self, from: Data(stored.utf8))
        storage.set(try JSONEncoder().encode(events), for: "events")

        let log = VGRMessageEventLog(storage: storage, key: "events")

        XCTAssertEqual(log.events(for: "headache").first?.id, "headache-2026-12-28",
                       "a read warning must keep its id when the time zone changes")
    }

    func testEventsForOtherKeysAreSeparate() {
        let log = VGRMessageEventLog(storage: storage, key: "events")
        log.update(key: "headache", isActive: true, now: day1)
        log.update(key: "medication", isActive: false, now: day1)
        XCTAssertTrue(log.events(for: "medication").isEmpty)
        XCTAssertEqual(log.events(for: "headache").count, 1)
    }

    // MARK: - News opened from the message center

    func testWhatsNewDateTextIsSwedishLongDate() {
        let date = swedishCalendar.date(from: DateComponents(year: 2022, month: 9, day: 19, hour: 12))!
        XCTAssertEqual(VGRWhatsNewItemView.dateText(date), "19 september 2022")
    }

    func testWhatsNewTitleIsSingleNewsWhenOpenedFromMessageCenter() {
        let screen = VGRWhatsNewScreen([], title: "message_center.category.news".localizedBundle, date: nil) {}
        XCTAssertEqual(screen.currentTabTitle, "Nyhet")
    }

    func testWhatsNewTitleDefaultsToNews() {
        let screen = VGRWhatsNewScreen([]) {}
        XCTAssertEqual(screen.currentTabTitle, "Nyheter")
    }
}
