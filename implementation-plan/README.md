# Adibasa Native iOS Implementation Plan

## Package Intent
This folder is a handoff package for rebuilding the current Flutter app in a separate native iOS project.

It is based on the observed repository contents under:

- `lib/main.dart`
- `lib/routes/app_route.dart`
- `lib/core/**`
- `lib/shared/**`
- `lib/features/**`
- `assets/**`
- `data/kamus_jawa_indo.json`
- `android/app/**`
- `ios/Runner/**`

This package is intentionally implementation-grade:

- it records what the Flutter app does today
- it identifies where behavior must be preserved
- it identifies where the UX should change to follow Apple Human Interface Guidelines
- it defines a phased sequence for implementing the native iOS app in Swift
- it is self-contained enough to execute in a separate iOS repo even if the original Flutter source is not copied alongside it

### Observed
- The Flutter app is a single-app repository with 10 product features under `lib/features/**`.
- The dominant user-facing flows are onboarding, anonymous-first bootstrap, learning progression, dictionary lookup, leaderboard, chatbot, and profile/persona customization.
- The current app is not a pure local-only app. It uses Firebase Auth, Cloud Firestore, REST APIs via `Dio`, Firebase Messaging permission/bootstrap code, and Android-only widget/update integrations.

### Proposed
- Use this folder as the authoritative planning package when starting the native Swift project.
- Treat repository-backed observations as the parity baseline, and treat all proposed iOS adaptations in this package as the approved native interpretation.
- Keep this package in the new iOS repo as living documentation until parity and release hardening are complete.
- Keep the main planning docs self-contained. A future coding agent should be able to execute from this folder without access to the original Flutter repo.
- Keep any original-repo provenance isolated to `appendix/source-provenance.md` so it does not clutter execution guidance.

### Risks / Unknowns
- The repo does not contain live backend schemas or sample Firestore documents, so a few backend assumptions still need confirmation.
- `lib/firebase_options.dart` contains Android and web config only; iOS Firebase setup must be recreated later.
- Some README claims do not match the codebase and should not be treated as product truth unless separately confirmed.

## Locked Decisions
The following defaults are locked for the native iOS implementation unless future product direction changes.

| Decision | Locked Value | Why |
| --- | --- | --- |
| Deployment target | `iOS 26+` | Aligns the implementation with Apple’s current Liquid Glass design language and latest SDK behaviors. |
| SDK / toolchain | `Latest Xcode + latest iOS SDK` | Apple’s current Liquid Glass guidance assumes rebuilding with the latest SDKs. |
| UI stack | `SwiftUI first` | Matches the requested technical target and is sufficient for all observed flows. |
| Visual system | `Apple Liquid Glass by default` | Apple’s latest guidance is to let standard SwiftUI navigation, bars, sheets, and controls adopt Liquid Glass automatically. |
| Interop | `UIKit only when needed` | Reserve UIKit for gaps such as advanced system integrations or highly custom surfaces. |
| App architecture | `MVVM + service/repository boundaries` | Best fit for the repo’s existing separation of presentation, domain, and data concerns. |
| Networking | `URLSession` | Adequate for the observed REST API surface. |
| Auth/backend SDKs | `Firebase Apple SDK + REST client` | Required for parity with Firebase Auth, Firestore, and token-based REST calls. |
| Secrets | `Keychain` | Appropriate for any persisted secrets/session-sensitive values. |
| Local persistence | `UserDefaults for onboarding only` | Matches observed usage; no evidence yet that local database persistence is required for v1. |
| Widget/update scope | `Defer from v1` | Current implementations are Android-specific and should not delay core in-app parity. |
| Testing | `XCTest + XCUITest` | Matches requested technical target and the size of the feature set. |

### Observed
- The repo includes Android-specific code for a home-screen widget in `android/app/src/main/kotlin/com/adibasa/app/**`.
- The Flutter app uses `in_app_update` only from `lib/features/splash/presentation/screens/splash_screen.dart`, which is Android/Play oriented.
- Dark mode is not truly implemented today: `themeModeProvider` is fixed to `ThemeMode.light`, and `darkTheme` is set to the same light theme in `lib/main.dart`.

### Proposed
- Build v1 around core in-app parity only.
- Make the iOS app genuinely ready for dark mode and Dynamic Type even though Flutter currently is not.
- Build the app with the latest iOS SDK and use standard SwiftUI navigation, tab, toolbar, search, sheet, and control APIs so the app picks up Liquid Glass automatically where Apple intends it.
- Keep platform extensions such as `WidgetKit` and update prompting documented as post-v1 work.

### Risks / Unknowns
- Future stakeholders may want a widget in v1; if that changes, `WidgetKit` will need a separate native extension target and shared progress feed.
- If sub-iOS-26 support becomes mandatory later, the implementation should keep Liquid Glass as the primary design target and add graceful fallback behavior for older releases instead of redesigning the app around the fallback.

## Reading Order
Use the package in this sequence:

1. `00-current-flutter-baseline.md`
2. `01-observed-product-architecture.md`
3. `02-ios-target-architecture.md`
4. `03-navigation-app-shell-and-state.md`
5. `04-design-system-and-hig-adaptation.md`
6. `05-backend-firestore-and-persistence.md`
7. `06-platform-integrations-and-gaps.md`
8. `features/*.md`
9. `verification/*.md`
10. `roadmap/*.md`
11. `risks/*.md`
12. `appendix/source-provenance.md` if a human reviewer wants auditability back to the original repo

### Package Map
| Path | Purpose |
| --- | --- |
| `00-current-flutter-baseline.md` | Verified repo baseline, dependencies, assets, generated files, and test/analyzer status. |
| `01-observed-product-architecture.md` | Current app architecture and feature inventory from the Flutter repo. |
| `02-ios-target-architecture.md` | Proposed native iOS module and folder structure. |
| `03-navigation-app-shell-and-state.md` | App shell, flow gating, navigation translation, and state ownership. |
| `04-design-system-and-hig-adaptation.md` | Native design guidance and HIG-driven behavior changes. |
| `05-backend-firestore-and-persistence.md` | Backend contracts, storage, DTOs, and ID/token/session handling. |
| `06-platform-integrations-and-gaps.md` | Notifications, audio, connectivity, image loading, and platform gaps. |
| `features/` | Feature-by-feature implementation specs. |
| `verification/` | Parity matrix and test plan. |
| `roadmap/` | Execution sequence and milestone acceptance criteria. |
| `risks/` | Risk register and unresolved questions. |
| `appendix/source-provenance.md` | Optional human-only provenance back to the original Flutter repo. Not required for implementation. |

### Observed
- The repo is large enough that reading it feature-first without a shared baseline would invite inconsistent implementation decisions.
- `lib/features/lesson/**` and `lib/features/profile/**` are the most complex UI surfaces.
- Critical product logic is distributed across multiple areas, especially lessons/progress (`lib/features/lesson/**` plus `lib/features/progress/**`) and auth/profile (`lib/features/authentication/**` plus `lib/features/profile/**`).

### Proposed
- Follow the reading order above before writing Swift code.
- Treat `05-backend-firestore-and-persistence.md` as the backend contract source of truth while implementing feature docs.
- Use the parity matrix during implementation to verify where iOS should preserve behavior and where it should intentionally adapt.

### Risks / Unknowns
- If engineers skip directly to a feature file without reading the backend/state docs, they may reintroduce Flutter-specific assumptions into the iOS app.
- The lesson/progress split is subtle; incorrect ownership boundaries would cause parity regressions.

## How To Use This In A Separate iOS Boilerplate Project
- Copy the entire `implementation-plan/` folder into the new Swift repo unchanged.
- Implement the roadmap phases in order from `roadmap/phased-execution.md`.
- Create native modules and targets only after aligning the actual iOS project structure to `02-ios-target-architecture.md`.
- Do not clone Flutter UI literally. Preserve business outcomes and data semantics, but use the HIG and Liquid Glass adaptations documented in `04-design-system-and-hig-adaptation.md`.
- If the coding agent does not have access to the original Flutter repo, it should still proceed from this package.
- Ignore `appendix/source-provenance.md` during normal implementation unless a human needs to audit how a decision was derived.

### Observed
- The current Flutter app contains several intentionally custom surfaces: the lesson map, lesson mountain path, draggable result panel, persona renderer, and custom bottom navigation bar.
- Those surfaces express product identity, but not all of them align with native iOS interaction expectations.

### Proposed
- Keep the product identity, tone, and gamification while translating the navigation chrome, sheets, dialogs, indexing, and input ergonomics into native iOS patterns.
- Use this package as the decision record so the separate iOS project does not need to rediscover repository facts.

### Risks / Unknowns
- If the new project introduces backend or UX changes beyond this package, the parity matrix and risk register should be updated before implementation continues.
