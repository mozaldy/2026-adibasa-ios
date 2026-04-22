# 06. Platform Integrations And Gaps

## Firebase, Notifications, And iOS Setup Gaps
Observed platform state:

| Concern | Current Repo Evidence |
| --- | --- |
| Firebase iOS config | Missing; `lib/firebase_options.dart` throws for iOS |
| `GoogleService-Info.plist` | Not present in repo |
| iOS AppDelegate | `ios/Runner/AppDelegate.swift` is default Flutter template only |
| Notification permission | Requested in Dart at launch via `requestPermission()` |
| Initial notification routing | `checkInitialMessage()` routes to `SplashScreen` |
| APNs/entitlements | No iOS entitlements file observed |

### Observed
- iOS Firebase support is not configured in the Flutter repo.
- Notification handling is only partially implemented and currently does not target a concrete feature destination.

### Proposed
- In the native iOS project, create proper Firebase iOS setup from scratch: app registration, `GoogleService-Info.plist`, push capability, APNs token bridging, and FCM registration.
- Keep notification handling in scope only to the extent supported by product/backend evidence.
- Define native notification routing through `AppFlowStore` rather than routing everything through splash.

### Risks / Unknowns
- APNs and FCM backend payload format is not available in the repo.
- Notification deep-link destinations may require backend coordination before implementation.

## Audio, Connectivity, And Image Loading
Observed integrations:

| Concern | Current Behavior |
| --- | --- |
| Challenge feedback audio | plays `audio/benar.mp3` or `audio/salah.mp3` |
| Level-complete star audio | plays `audio/benar.mp3` per star |
| Connectivity check | online/offline stream and spot checks |
| Connectivity UI | top offline banner |
| Network image loading | cached network images and remote clothes rendering |

### Observed
- Audio is lightweight and local-asset based.
- Connectivity is used both for preflight checks and passive UI signaling.
- Remote image use is limited but important for chatbot emotions and persona clothes.

### Proposed
- Use native audio playback for short bundled feedback sounds and optional haptic pairing.
- Add an iOS-native connectivity monitor for non-blocking offline indication; do not rely solely on preflight checks.
- Use an image-loading/caching approach appropriate to the chosen stack, but keep remote caching behavior.

### Risks / Unknowns
- If persona clothing URLs are large or unstable, image caching policy may need tuning.
- Challenge feedback sound timing must not lag behind answer-state UI changes.

## Android-Only Capabilities And v1 Scope Decision
Observed Android-only functionality:

| Capability | Repo Evidence | iOS v1 Scope |
| --- | --- | --- |
| Home-screen widget | `lib/core/infrastructure/widget_service.dart`, `android/app/src/main/kotlin/com/adibasa/app/**` | Deferred |
| Play in-app update | `features/splash/presentation/screens/splash_screen.dart`, `in_app_update` | Deferred |

Observed detail:

- The widget path is Android-specific despite `home_widget` being declared in `pubspec.yaml`.
- Dart code talks to Android widget functionality through a custom `MethodChannel('com.adibasa.app/widget')`.
- `InAppUpdate` is checked during splash and attempts immediate update on Android if allowed.

### Observed
- These features are not portable as-is to iOS.
- They are not core blockers for the main in-app product flows.

### Proposed
- Exclude widget and update prompting from v1 parity acceptance criteria.
- Document post-v1 follow-up:
  - `WidgetKit` extension fed by shared progress data
  - App Store version check / update prompt strategy appropriate for iOS

### Risks / Unknowns
- Stakeholders may still expect the native iOS app to launch with a widget.
- If a widget becomes mandatory before launch, the roadmap must be re-sequenced.

## Missing Configuration And Evidence To Collect Later
The following artifacts are not available in the repo but are required or highly useful for implementation:

| Missing Item | Why It Matters |
| --- | --- |
| iOS Firebase app registration values | Required to bootstrap Firebase on iOS |
| APNs entitlement and key/team setup | Required for push notifications |
| Real sample Firestore documents for `sections`, `users.progress`, `persona/clothes` | Needed to validate decoders against live data |
| Real REST responses for `/characters`, `/chat`, leaderboard endpoints | Needed for safer DTO validation |
| Backend/session documentation for `X-Session-Id` | Needed to confirm scope and persistence expectations |
| Notification payload examples | Needed to define routing behavior in iOS |

### Observed
- The codebase gives enough information to plan the implementation, but not enough to validate all backend payload edge cases.
- The iOS runner files do not contain Adibasa-specific native setup.

### Proposed
- Start the iOS implementation only after collecting these artifacts or by building resilient decoders and validating against staging data early.
- Track each missing item in `risks/open-questions-and-repo-gaps.md`.

### Risks / Unknowns
- Missing backend samples are the largest source of integration risk after logical ID/progress parity.
- Notification and session behavior may require backend work that is not visible from this repo.
