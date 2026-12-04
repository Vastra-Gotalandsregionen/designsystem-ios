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

    /// Asks for an App Store rating once the user has stayed on this screen and used it.
    ///
    /// A visit counts when the screen has been visible for `VGRAppRatingTriggerModifier.dwellTime`
    /// (15 seconds) in a row with the app active, and the user has tapped at least once during it.
    /// The visit starts over when the screen disappears, the app leaves the foreground or
    /// `\.appRatingPaused` turns on. Then `VGRAppRatingRequester` checks the remaining rules and asks.
    ///
    /// Taps are observed with a UIKit recognizer that never takes a touch, so the screen's own buttons,
    /// list rows and scrolling work as before.
    ///
    /// ```swift
    /// CalendarScreen()
    ///     .appRatingTrigger(source: .calendar, criteria: AttackCountCriteria(service: service))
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
    @State private var hasTapped = false
    @State private var hasDwelled = false
    @State private var hasEvaluated = false

    /// A visit is running while the screen is visible, the app is active and nothing pauses it.
    private var isVisitActive: Bool {
        isVisible && scenePhase == .active && !isPaused
    }

    public func body(content: Content) -> some View {
        content
            .gesture(TapObserver {
                guard isVisitActive else { return }
                hasTapped = true
                evaluate()
            })
            .onAppear { isVisible = true }
            .onDisappear { isVisible = false }
            .onChange(of: isVisitActive) { _, isActive in
                if !isActive {
                    hasTapped = false
                    hasDwelled = false
                    hasEvaluated = false
                }
            }
            .task(id: isVisitActive) {
                guard isVisitActive else { return }
                do {
                    try await Task.sleep(for: Self.dwellTime)
                } catch {
                    return
                }
                hasDwelled = true
                evaluate()
            }
    }

    /// Checks the rules once per visit, when both the dwell time and a tap have happened.
    private func evaluate() {
        guard hasDwelled, hasTapped, !hasEvaluated else { return }
        hasEvaluated = true

        Task { @MainActor in
            await requester.requestIfEligible(from: source, criteria: criteria) {
                requestReview()
            }
        }
    }
}

/// Notices taps anywhere on a screen without taking them from the screen's own controls.
///
/// A SwiftUI `simultaneousGesture(TapGesture())` on a screen with a `ScrollView` or `List` stops the
/// buttons and rows inside from receiving taps on iOS 18 and later. A UIKit tap recognizer that recognizes
/// alongside every other recognizer and neither cancels nor delays touches only watches.
private struct TapObserver: UIGestureRecognizerRepresentable {
    let onTap: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UITapGestureRecognizer {
        let recognizer = UITapGestureRecognizer()
        recognizer.cancelsTouchesInView = false
        recognizer.delaysTouchesBegan = false
        recognizer.delaysTouchesEnded = false
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UITapGestureRecognizer, context: Context) {
        if recognizer.state == .ended {
            onTap()
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
