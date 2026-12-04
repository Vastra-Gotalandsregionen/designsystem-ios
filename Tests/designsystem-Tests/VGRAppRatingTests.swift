import XCTest
@testable import DesignSystem

/// Covers the rules of `VGRAppRatingEligibility` and what `VGRAppRatingRequester` records and reports.
@MainActor
final class VGRAppRatingTests: XCTestCase {

    private struct EntryCriteria: VGRAppRatingCriteria {
        let entries: Int
        func hasEnoughEntries() async -> Bool { entries >= 5 }
    }

    private let suiteName = "VGRAppRatingTests"
    private var defaults: UserDefaults!
    private var settings: VGRAppRatingSettings!
    private var calendar = Calendar(identifier: .gregorian)
    private var now = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        settings = VGRAppRatingSettings(defaults: defaults)
        calendar.timeZone = TimeZone(identifier: "Europe/Stockholm")!
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    private func date(months: Int, seconds: TimeInterval = 0) -> Date {
        calendar.date(byAdding: .month, value: months, to: now)!.addingTimeInterval(seconds)
    }

    private func eligibility(installedAt: Date?) -> VGRAppRatingEligibility {
        let now = now
        return VGRAppRatingEligibility(settings: settings,
                                    installDate: { installedAt },
                                    now: { now },
                                    calendar: calendar)
    }

    // MARK: - Time since install

    func testInstalledExactlyTwoMonthsAgoIsEligible() async {
        let result = await eligibility(installedAt: date(months: -2)).isEligible(criteria: EntryCriteria(entries: 5))
        XCTAssertTrue(result)
    }

    func testInstalledJustUnderTwoMonthsAgoIsNotEligible() async {
        let result = await eligibility(installedAt: date(months: -2, seconds: 1)).isEligible(criteria: EntryCriteria(entries: 5))
        XCTAssertFalse(result)
    }

    func testUnknownInstallDateIsNotEligible() async {
        let result = await eligibility(installedAt: nil).isEligible(criteria: EntryCriteria(entries: 5))
        XCTAssertFalse(result)
    }

    func testInstallDateIsReadOnceAndStored() async {
        let installedAt = date(months: -1)
        var reads = 0
        let now = now
        let eligibility = VGRAppRatingEligibility(settings: settings,
                                                  installDate: { reads += 1; return installedAt },
                                                  now: { now },
                                                  calendar: calendar)

        _ = await eligibility.isEligible(criteria: EntryCriteria(entries: 5))
        _ = await eligibility.isEligible(criteria: EntryCriteria(entries: 5))

        XCTAssertEqual(reads, 1)
        XCTAssertEqual(settings.installedAt, installedAt)
    }

    func testUnknownInstallDateIsNotStoredAndReadAgain() async {
        var reads = 0
        let now = now
        let eligibility = VGRAppRatingEligibility(settings: settings,
                                                  installDate: { reads += 1; return nil },
                                                  now: { now },
                                                  calendar: calendar)

        _ = await eligibility.isEligible(criteria: EntryCriteria(entries: 5))
        _ = await eligibility.isEligible(criteria: EntryCriteria(entries: 5))

        XCTAssertEqual(reads, 2)
        XCTAssertNil(settings.installedAt)
    }

    func testResetKeepsTheStoredInstallDate() {
        settings.installedAt = date(months: -3)
        settings.reset()
        XCTAssertEqual(settings.installedAt, date(months: -3))
    }

    // MARK: - App criteria

    func testFourEntriesIsNotEligible() async {
        let result = await eligibility(installedAt: date(months: -3)).isEligible(criteria: EntryCriteria(entries: 4))
        XCTAssertFalse(result)
    }

    func testFiveEntriesIsEligible() async {
        let result = await eligibility(installedAt: date(months: -3)).isEligible(criteria: EntryCriteria(entries: 5))
        XCTAssertTrue(result)
    }

    // MARK: - Time since last request

    func testRequestedExactlySixMonthsAgoIsEligible() async {
        settings.lastRequestedAt = date(months: -6)
        let result = await eligibility(installedAt: date(months: -12)).isEligible(criteria: EntryCriteria(entries: 5))
        XCTAssertTrue(result)
    }

    func testRequestedJustUnderSixMonthsAgoIsNotEligible() async {
        settings.lastRequestedAt = date(months: -6, seconds: 1)
        let result = await eligibility(installedAt: date(months: -12)).isEligible(criteria: EntryCriteria(entries: 5))
        XCTAssertFalse(result)
    }

    // MARK: - Requester

    func testEligibleRequestStoresDateTracksAndAsks() async {
        var tracked: [VGRAppRatingSource] = []
        var asked = 0
        let now = now
        let requester = VGRAppRatingRequester(eligibility: eligibility(installedAt: date(months: -3)),
                                           settings: settings,
                                           now: { now },
                                           track: { tracked.append($0) })

        let didRequest = await requester.requestIfEligible(from: .overview, criteria: EntryCriteria(entries: 5)) { asked += 1 }

        XCTAssertTrue(didRequest)
        XCTAssertEqual(asked, 1)
        XCTAssertEqual(tracked, [.overview])
        XCTAssertEqual(settings.lastRequestedAt, now)
    }

    func testIneligibleRequestDoesNothing() async {
        var tracked: [VGRAppRatingSource] = []
        var asked = 0
        let requester = VGRAppRatingRequester(eligibility: eligibility(installedAt: date(months: -3)),
                                           settings: settings,
                                           track: { tracked.append($0) })

        let didRequest = await requester.requestIfEligible(from: .calendar, criteria: EntryCriteria(entries: 4)) { asked += 1 }

        XCTAssertFalse(didRequest)
        XCTAssertEqual(asked, 0)
        XCTAssertTrue(tracked.isEmpty)
        XCTAssertNil(settings.lastRequestedAt)
    }

    /// The user leaves the screen while the rules are checked: the visit's task is cancelled, so nothing happens.
    func testVisitEndingDuringTheCheckDoesNothing() async {
        struct LeavesDuringCheck: VGRAppRatingCriteria {
            func hasEnoughEntries() async -> Bool {
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
        }
        var tracked: [VGRAppRatingSource] = []
        var asked = 0
        let requester = VGRAppRatingRequester(eligibility: eligibility(installedAt: date(months: -3)),
                                           settings: settings,
                                           track: { tracked.append($0) })

        let didRequest = await Task {
            await requester.requestIfEligible(from: .calendar, criteria: LeavesDuringCheck()) { asked += 1 }
        }.value

        XCTAssertFalse(didRequest)
        XCTAssertEqual(asked, 0)
        XCTAssertTrue(tracked.isEmpty)
        XCTAssertNil(settings.lastRequestedAt)
    }

    func testSecondRequestRightAfterIsBlocked() async {
        var asked = 0
        let requester = VGRAppRatingRequester(eligibility: eligibility(installedAt: date(months: -3)),
                                           settings: settings,
                                           now: { [now] in now },
                                           track: { _ in })

        await requester.requestIfEligible(from: .calendar, criteria: EntryCriteria(entries: 5)) { asked += 1 }
        await requester.requestIfEligible(from: .calendar, criteria: EntryCriteria(entries: 5)) { asked += 1 }

        XCTAssertEqual(asked, 1)
    }

    func testResetAllowsANewRequest() {
        settings.lastRequestedAt = now
        settings.reset()
        XCTAssertNil(settings.lastRequestedAt)
    }

    // MARK: - Matomo

    func testMatomoEventMatchesAndroid() {
        let interaction = VGRAppRatingInteraction.reviewRequested(.calendar)
        XCTAssertEqual(VGRAppRatingTrackingScreen.appRating.identifier, "app_rating")
        XCTAssertEqual(interaction.action, "review_requested")
        XCTAssertEqual(interaction.name, "calendar")
        XCTAssertEqual(VGRAppRatingInteraction.reviewRequested(.overview).name, "overview")
        XCTAssertNil(interaction.value)
    }
}
