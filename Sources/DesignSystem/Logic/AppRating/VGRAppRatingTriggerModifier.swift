import StoreKit
import SwiftUI

public extension EnvironmentValues {
    /// Pauses every `appRatingTrigger` below it, for example while a sheet is presented over the screen,
    /// so the rating prompt never appears on top of a form. A pause ends the visit: the 15 seconds start over.
    @Entry var appRatingPaused: Bool = false
}

public extension View {
    /// Pauses the `appRatingTrigger`s in this view while `paused` is true. Adds to a pause set further up,
    /// so a screen can pause for its own sheets without overriding the root's pause.
    func appRatingPaused(_ paused: Bool) -> some View {
        transformEnvironment(\.appRatingPaused) { isPaused in
            isPaused = isPaused || paused
        }
    }

    /// Asks for an App Store rating once the user has stayed on this screen.
    ///
    /// A visit counts when the screen has been visible for `VGRAppRatingTriggerModifier.dwellTime`
    /// (15 seconds) in a row with the app active. The visit starts over when the screen disappears,
    /// the app leaves the foreground or `\.appRatingPaused` turns on. Then `VGRAppRatingRequester`
    /// checks the remaining rules and asks. If the visit ends while the rules are checked, it does not ask.
    ///
    /// The modifier only watches visibility: it adds no gestures and does not change how the screen responds.
    ///
    /// Put it on the root view inside the screen's `NavigationStack`, so a pushed page ends the visit.
    ///
    /// ```swift
    /// NavigationStack {
    ///     CalendarContent()
    ///         .appRatingTrigger(source: .calendar, criteria: AttackCountCriteria(service: service))
    /// }
    /// ```
    func appRatingTrigger(source: VGRAppRatingSource,
                          criteria: any VGRAppRatingCriteria,
                          requester: VGRAppRatingRequester = VGRAppRatingRequester()) -> some View {
        modifier(VGRAppRatingTriggerModifier(source: source, criteria: criteria, requester: requester))
    }
}

/// See `View.appRatingTrigger(source:criteria:requester:)`.
public struct VGRAppRatingTriggerModifier: ViewModifier {
    /// How long the user must stay on the screen in a row.
    public static let dwellTime: Duration = .seconds(15)

    let source: VGRAppRatingSource
    let criteria: any VGRAppRatingCriteria
    let requester: VGRAppRatingRequester

    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appRatingPaused) private var isPaused

    @State private var isVisible = false

    /// A visit is running while the screen is visible, the app is active and nothing pauses it.
    private var isVisitActive: Bool {
        isVisible && scenePhase == .active && !isPaused
    }

    public func body(content: Content) -> some View {
        content
            .onAppear { isVisible = true }
            .onDisappear { isVisible = false }
            /// A new task starts with each visit. SwiftUI cancels it when the visit ends, which stops the
            /// wait, and the requester then skips a check that is still running.
            .task(id: isVisitActive) {
                guard isVisitActive else { return }
                do {
                    try await Task.sleep(for: Self.dwellTime)
                } catch {
                    return
                }
                await requester.requestIfEligible(from: source, criteria: criteria) {
                    requestReview()
                }
            }
    }
}
