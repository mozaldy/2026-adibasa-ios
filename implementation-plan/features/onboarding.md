# Feature Plan: Onboarding

## Scope And Inputs
This feature covers the first-run onboarding flow before the main tab shell.

| Concern | Current Contract | Notes |
| --- | --- | --- |
| Onboarding screen | 3-page first-run flow before the main shell | paging with skip, next, and complete actions |
| Local state and page content | current page index plus a static page list | no backend dependency |
| Local persistence | boolean `onboarding_complete` flag | local-only storage |
| App gating | onboarding appears only when completion flag is false | decided during bootstrap |
| Bootstrap read | startup checks the same flag before entering the app shell | same source of truth as onboarding completion |

Page content observed in `OnboardingLocalDataSourceImpl.getOnboardingPages()`:

| Page | Title | Asset |
| --- | --- | --- |
| 1 | `Pembelajaran berbasis Gamifikasi` | `assets/images/badak_ngegame.png` |
| 2 | `Kamus Interaktif` | `assets/images/badak_berpendidikan_tinggi.png` |
| 3 | `Sistem Leveling` | `assets/images/badak_dapet_bintang.png` |

### Observed
- Onboarding is fully local and does not depend on backend state.
- The only persisted onboarding state is a single boolean flag, `onboarding_complete`.
- The Flutter flow is short, static, and designed as a once-only product intro rather than a multi-step account setup.

### Proposed
- Rebuild onboarding as a lightweight native first-run flow in SwiftUI with `TabView` paging or `ScrollView`-based paging that feels native on iPhone.
- Keep the same three value propositions and existing art unless product copy changes later.
- Persist only a boolean completion flag in `UserDefaults`, matching current scope exactly.

### Risks / Unknowns
- `lib/main.dart` and `SplashScreen` both participate in onboarding gating today; the iOS app should consolidate that into one authoritative bootstrap decision path.
- The repo does not define any analytics events for onboarding, so instrumentation requirements are currently unknown.

## Current Flutter Behavior
Observed runtime flow:

1. `SplashScreen` initializes anonymous auth.
2. `onboardingProvider.notifier.checkStatus()` reads the local completion flag.
3. If false, the app routes to `OnboardingRoute`.
4. The user can page manually, tap `Lewati` to jump to the last page, or tap `Lanjut` / completion CTA.
5. Completing onboarding calls `completeOnboarding()`, writes `onboarding_complete = true`, and replaces the route stack with `MainWrapperRoute`.

Observed UI behavior from `onboarding_screen.dart`:

| Element | Current Behavior |
| --- | --- |
| Brand header | Static `Adibasa` text at top |
| Pager | `PageView.builder` with page indicator |
| Buttons | Skip and next/complete controls via `OnboardingButtons` |
| Completion | Immediate write + route replacement |

### Observed
- The flow does not ask for notification permission, account creation, profile data, or personalization choices.
- The content is brand and capability oriented, not transactional.
- The route is replaced permanently after completion.

### Proposed
- Preserve the same behavioral contract: static informational flow, one local completion write, no backend mutation.
- Use native page controls and consistent bottom CTA spacing that respects safe areas and Dynamic Type.
- Keep the flow dismiss-less once entered from bootstrap; the user should continue into the app rather than being able to abandon startup.

### Risks / Unknowns
- If product later wants permission prompts or sign-up upsell during onboarding, that should be treated as a scoped product change, not parity work.
- Existing Flutter copy is Indonesian-only; the native app should still extract strings for localization readiness.

## Native iOS Translation
Recommended native structure:

| Native Type | Responsibility |
| --- | --- |
| `OnboardingPage` | Static model for title, description, asset name |
| `OnboardingStore` | Reads/writes completion flag |
| `OnboardingViewModel` | Current page index, skip/continue actions |
| `OnboardingView` | Full-screen paged onboarding |

Recommended UX decisions:

| Current Flutter Pattern | Native iOS Interpretation | Why |
| --- | --- | --- |
| Custom-styled page indicator | `PageTabViewStyle` page control or custom native-feeling indicator | Keeps iOS paging semantics |
| Top brand wordmark | Keep as a lightweight header | Preserves identity without over-designing the shell |
| Skip button jumps to last page | Keep behavior | Matches current product intent |
| Replace to main wrapper | Update `AppFlowStore` from `.onboarding` to `.main` | Cleaner bootstrap ownership |

Implementation notes for the future iOS project:

- Keep images bundled under the native project resources, preserving current filenames where practical.
- Use semantic spacing so the artwork can scale down on smaller iPhones and reflow at larger Dynamic Type sizes.
- Avoid a Flutter-like full-bleed custom layout that traps content below the home indicator.

### Observed
- The current flow is simple enough that introducing a coordinator-heavy implementation would be unnecessary.
- The only real state transition is `currentPage` and the terminal completion write.

### Proposed
- Implement onboarding early in Phase 1 because it is a clean, isolated way to validate app-flow state before backend-heavy features land.
- Keep the onboarding model static in code unless product explicitly moves content into remote config later.
- Treat onboarding as the first place to enforce native typography, dark mode, and accessibility baselines.

### Risks / Unknowns
- Large text could crowd the current illustration-driven layout if not tested early.
- If the art assets have transparent backgrounds designed only for light mode, dark-mode presentation may require subtle surfaces or gradients.

## Implementation Checklist
- Create native onboarding models for the three current pages using copy and image references from `OnboardingLocalDataSourceImpl`.
- Build `OnboardingStore` with a single `UserDefaults` key matching `onboarding_complete`.
- Add onboarding state to `AppFlowStore` so bootstrap owns the first-run decision.
- Build a paged SwiftUI onboarding screen with skip, continue, and finish actions.
- Ensure the finish action writes the flag before changing the app flow.
- Add accessibility labels for artwork and CTA buttons.
- Verify layout on compact-height iPhones and large text sizes.
- Extract all strings even if Indonesian remains the initial shipping language.

### Observed
- The repo already defines the page order and completion condition, so implementation should not invent new onboarding branches.
- No backend or auth coupling is required beyond app-flow gating.

### Proposed
- Keep this feature dependency-free except for the app-flow store.
- Use onboarding as a design-system proving ground for buttons, page indicators, and image/text vertical rhythm.

### Risks / Unknowns
- If the future iOS boilerplate project already has its own onboarding scaffolding, it must be simplified to this repo-backed scope.
- Copy or art revisions from product/design could invalidate snapshot-based UI tests if they are written too rigidly.

## Acceptance Criteria
- First launch with no completion flag routes to onboarding after bootstrap.
- The onboarding flow shows exactly three pages backed by the current repo content.
- `Skip` jumps to the last page without marking onboarding complete.
- Completing onboarding persists the completion flag and enters the main app shell.
- Relaunch after completion bypasses onboarding and goes directly to the main shell.
- The flow works in light and dark mode, supports Dynamic Type, and keeps controls reachable above the home indicator.

### Observed
- The current success condition is simple and deterministic.
- There is no partial onboarding progress persistence today.

### Proposed
- Use the acceptance criteria above as the exact parity gate for implementation.
- Treat any expansion beyond this scope as intentional product change, not hidden parity work.

### Risks / Unknowns
- If onboarding completion is ever reset by debug tooling or logout behavior in the native app, that would be a regression relative to current behavior.
