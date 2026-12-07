# AppRating

Asks for an App Store rating at a good moment, with Apple's own prompt (`RequestReviewAction`) and no question of our own before it. Shared by the apps; each app only says what "used enough" means.

The rules are shared with Android (decisions B1–B5 in the "Betyg i appen" canvas):

- the user has stayed on the screen **15 seconds in a row**. B2 also asked for a tap; it was dropped on 2026-12-04, since listening for taps blocked the screen's own taps and never sees VoiceOver. The modifier adds no gestures,
- at least **2 months** since the app was first downloaded (`AppTransaction.originalPurchaseDate`),
- at least **6 months** since our last request,
- the app's own criteria, for example at least 5 registered seizures.

Apple then decides whether the prompt is shown: at most 3 times in 365 days, **always in development builds, never in TestFlight**.

## What's in the module

| File | Role |
|---|---|
| `VGRAppRatingCriteria` | Protocol the app implements: `hasEnoughEntries() async -> Bool`. |
| `VGRAppRatingSettings` | `lastRequestedAt` and the download date `installedAt` in `UserDefaults` (StoreKit is asked once per installation), and `reset()` for developer menus. |
| `VGRAppRatingEligibility` | The time rules and the app's criteria. Injectable clock and install date. |
| `VGRAppRatingRequester` | Stores the date, tracks the Matomo event and calls `requestReview`. `requestWithoutRules` skips the rules and tracks nothing, for developer menus. |
| `VGRAppRatingTriggerModifier` | `.appRatingTrigger(screen:criteria:)` – the 15 seconds, on the root view inside the screen's `NavigationStack`. `.appRatingPaused(_:)` pauses it. |
| `VGRAppRatingTracking` | The Matomo event, `VGRAppRatingInteraction.reviewRequested`. |

## Usage

```swift
struct AttackCountCriteria: VGRAppRatingCriteria {
    let service: AttackEventService
    func hasEnoughEntries() async -> Bool { service.getAttackEventCount() >= 5 }
}

NavigationStack {
    CalendarContent()
        .appRatingTrigger(screen: EpilepsyApp.calendar, criteria: AttackCountCriteria(service: service))
}
```

`screen` is the screen's own `TrackableScreen`, the one its view is tracked with. It becomes the Matomo category of the event, as on Android.

Put the trigger on the root view inside the `NavigationStack`, not on the stack. Then a pushed page ends the visit, so its sheets cannot get the prompt on top of them.

Pause it while a sheet covers the screen, so the prompt never lands on top of a form:

```swift
TabView { … }
    .appRatingPaused(activeSheet != nil)
```

`.appRatingPaused(_:)` adds to a pause set further up, so a screen can also pause for its own sheets. Put it outside the trigger:

```swift
content
    .appRatingTrigger(screen: EpilepsyApp.calendar, criteria: criteria)
    .appRatingPaused(showFilterSheet)
```

A developer menu can reset the date and force a request. It is not tracked, like the rest of the developer menu:

```swift
@Environment(\.requestReview) private var requestReview

VGRAppRatingSettings().reset()
VGRAppRatingRequester().requestWithoutRules { requestReview() }
```

## Matomo

| Category | Action | Name | When |
|---|---|---|---|
| the screen, e.g. `calendar` / `overview` | `review_requested` | – | All rules held and the app asked StoreKit for the prompt |

Android also sends `review_request_failed`. iOS has no counterpart: Apple's call returns nothing, not even on failure. Whether the prompt was shown or the user rated cannot be measured; ratings are followed in App Store Connect.

## If the download date is unknown

`AppTransaction.shared` can fail, for example without network or in the simulator without a StoreKit configuration. Then the app does not ask on that visit, rather than guess a date. Use the developer menu's forced request to test the prompt.
