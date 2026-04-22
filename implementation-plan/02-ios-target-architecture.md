# 02. iOS Target Architecture

## Native Project Structure
The native iOS app should be organized by stable product seams, not by Flutter folder names.

Proposed top-level structure for the future Swift project:

| Native Area | Responsibility |
| --- | --- |
| `App/` | App entry, dependency graph, app flow bootstrap, environment wiring |
| `Core/DesignSystem/` | Colors, typography, spacing, feedback styles, Liquid Glass rules, reusable controls |
| `Core/Networking/` | REST client, auth/session headers, decoding, retry policy |
| `Core/Firebase/` | Firebase bootstrap, Auth, Firestore access, messaging |
| `Core/Models/` | Shared DTOs and domain value types |
| `Core/Stores/` | App-wide observable stores for auth, progress, app flow |
| `Features/Onboarding/` | Onboarding screens and local completion persistence |
| `Features/Auth/` | Login/register/reset/change password |
| `Features/LearnBrowse/` | Sections, units, lesson discovery, lesson start surfaces |
| `Features/Challenge/` | Gameplay engine, question UIs, answer evaluation, level completion |
| `Features/Dictionary/` | Local dictionary, learned-word filter, search/indexing |
| `Features/Leaderboard/` | Leaderboard tabs and current-user ranking |
| `Features/Chat/` | Character selection, conversation flow, mini/full presentation rules |
| `Features/Profile/` | Profile summary, settings, persona customization |
| `Features/SharedPersona/` | Layered persona rendering used across features |
| `Resources/` | Bundled assets, dictionary JSON, localized strings |
| `Tests/Unit/` | Business logic and repository/view-model tests |
| `Tests/UI/` | XCUITest smoke flows |

Suggested folder tree:

```text
App/
Core/
  Firebase/
  Networking/
  Models/
  Stores/
  DesignSystem/
  Utilities/
Features/
  Onboarding/
  Auth/
  LearnBrowse/
  Challenge/
  Dictionary/
  Leaderboard/
  Chat/
  Profile/
  SharedPersona/
Resources/
Tests/
  Unit/
  UI/
```

### Observed
- The Flutter app is already organized by feature, but shared logic is spread across `core`, `shared`, and feature providers.
- Lessons, progress, and persona rendering are cross-cutting enough that a straight feature-only split would still need shared native seams.

### Proposed
- Use a feature-first layout with an explicit `Core` layer and one shared persona module.
- Keep navigation/state ownership in `App` and `Core/Stores`, not inside individual screens.
- Put shared DTOs and value types under `Core/Models` to avoid circular feature dependencies.
- Put Liquid Glass adoption policy inside `Core/DesignSystem` so navigation/toolbars/sheets/search and any custom glass usage follow one consistent rule set.

### Risks / Unknowns
- If the new project already has a different folder convention, the semantic boundaries above still matter even if names change.
- Over-fragmenting into too many micro-modules would add complexity without helping v1 delivery.

## Architectural Pattern
Use `SwiftUI + MVVM + repository/service boundaries`.

Proposed ownership model:

| Layer | Native Responsibility | Notes |
| --- | --- | --- |
| View | SwiftUI screen/component | No backend calls, no persistence logic. |
| ViewModel | Screen state, user intents, flow events | Owns async loading and presentation state. |
| Store | Shared session/app-wide state | Auth, progress, and app-flow shared stores. |
| Repository | Domain-friendly read/write API | Bridges view-model/store logic to services. |
| Service | SDK/API implementation details | Firebase, Firestore, URLSession, APNs, audio. |
| DTO / Value Type | Codable models and IDs | Must preserve backend field semantics. |

Recommended native state containers:

| Concern | Native Owner |
| --- | --- |
| App bootstrap flow | `AppFlowStore` |
| Current auth user/session | `AuthStore` |
| Current progress snapshot | `ProgressStore` |
| Feature-local screen state | per-feature view model |
| Ephemeral chat session cache | `ChatSessionStore` in memory |

### Observed
- Flutter uses Riverpod pervasively, with a mix of `Provider`, `FutureProvider`, `StreamProvider`, `StateProvider`, `Notifier`, and legacy `StateNotifier`.
- Some state is shared globally even when it is only needed by a small cluster of screens.

### Proposed
- Replace Riverpod variety with a simpler native pattern: observable stores for shared app state, and view models for feature-local state.
- Keep repositories thin where the Flutter use-case layer is thin, but keep service boundaries strong around Firebase and REST.

### Risks / Unknowns
- If view models start owning SDK details directly, parity bugs and testability problems will follow quickly.
- If stores own too much screen-level state, the native app will recreate Flutter’s provider sprawl in a different form.

## Native Value Types And Shared Contracts
The iOS app should standardize the product’s backend-driven identifiers and DTOs.

Required native value types:

| Type | Why It Matters |
| --- | --- |
| `SectionID`, `UnitID`, `LessonID` | Stable Firestore document IDs for content fetches. |
| `LessonLogicalID` | Needed for progress lookup and serialization; format is `sectionOrder/unitOrder/lessonOrder`. |
| `ChallengeLogicalID` | Needed for SRS/progress; format is `lessonLogicalID-challengeOrder`. |
| `PersonaSelection` | Reusable layered avatar configuration. |
| `ProgressSnapshot` | Shared app read model derived from Firestore `users.progress`. |
| `LeaderboardMetric` | Two-tab leaderboard state: streak vs stars. |
| `ChatEmotion` | Drives avatar border styling and emotion image selection. |
| `SessionHeader` | Stores transient `X-Session-Id` for REST requests. |

### Observed
- Logical IDs are central to lesson/progress parity, but Flutter computes them in model constructors rather than encapsulating them as value types.
- Several product features consume the same conceptual data using different read patterns.

### Proposed
- Make IDs and shared DTOs explicit and strongly typed in Swift.
- Centralize JSON/Firestore field naming in DTOs instead of spreading string keys across screens.

### Risks / Unknowns
- Mis-modeling IDs would break progress restoration and review scheduling.
- Firestore documents may contain legacy shapes that require tolerant decoders.

## Shared Native Abstractions To Build Early
Create the following reusable abstractions before deep feature work starts:

| Abstraction | Scope | Driven By |
| --- | --- | --- |
| `AppFlowStore` | startup/onboarding/auth routing | `main.dart`, `splash_screen.dart` |
| `AuthStore` | current user, anonymous/user state, login/logout transitions | `auth_provider.dart`, `user_provider.dart` |
| `ProgressStore` | current progress snapshot, refresh/update hooks | `progress_provider.dart` |
| `APIClient` | REST execution with auth/session headers | `dio_provider.dart`, `session_interceptor.dart` |
| `PersonaRenderer` | avatar layering and remote/local clothes rendering | `persona_display.dart`, `persona_asset_renderer.dart` |
| `DesignSystem` | buttons, cards, feedback colors, typography, spacing, Liquid Glass policy | `shared/theme/**`, `shared/widgets/**` |
| `FeedbackPresenter` | alerts, banners, toasts, inline errors | `app_dialog.dart`, `error_display_service.dart`, `app_error_display.dart` |

### Observed
- These concerns appear in multiple features today and are not isolated to a single screen.
- The repo’s repeated usage patterns make them safe candidates for early abstraction.

### Proposed
- Implement these abstractions in Phase 1 or early Phase 2 before feature velocity increases.
- Keep them small and behavior-driven; each should map directly to an observed recurring need.
- Make the design system responsible for deciding where to rely on automatic Liquid Glass from standard components and where, if ever, to use custom `glassEffect` surfaces sparingly.

### Risks / Unknowns
- Delaying these abstractions will create duplication that is expensive to unwind.
- Building them too broadly before feature work will slow the team down without benefit.
