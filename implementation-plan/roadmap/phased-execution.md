# Phased Execution

## Sequencing Principles
The iOS implementation should follow an order that validates the highest-risk foundations early and delays the least-portable polish until behavior is trustworthy.

Sequencing rules:

| Principle | Why |
| --- | --- |
| Build stores/services before deep UI polish | Most risk lives in auth, progress, and backend contracts |
| Validate content/progress parity before custom map visuals | Prevents UI complexity from hiding logic bugs |
| Keep shared abstractions small but early | Avoid duplicate auth/session/persona implementations |
| Defer Android-only parity items | Prevents scope drag on the critical path |

### Observed
- The repo’s hardest logic sits below the widget layer.
- Lessons, progress, and auth have cross-feature impact and should not be left until late.

### Proposed
- Follow the phases below in order.
- Allow overlapping work only when dependencies are already stabilized.

### Risks / Unknowns
- Starting with high-fidelity UI before backend parity will create rework.
- Skipping shared abstractions early will create inconsistent implementations across features.

## Phase 1: Foundation And App Shell
Primary work:

- Set up native project structure from `02-ios-target-architecture.md`
- Configure Firebase for iOS
- Build with the latest Xcode and latest iOS SDK so standard SwiftUI components adopt Liquid Glass automatically
- Implement `AppFlowStore`, `AuthStore`, onboarding flag read/write, and bootstrap flow
- Build native `TabView` shell with placeholder roots for Learn, Dictionary, Leaderboard, Chat, and Profile
- Implement shared `APIClient` auth/session header support
- Implement shared design tokens, Liquid Glass policy, and basic reusable controls

Dependencies:

| Depends On | Notes |
| --- | --- |
| Firebase iOS app registration | required for auth/bootstrap |
| `GoogleService-Info.plist` | required for Firebase runtime |

### Observed
- This phase replaces `lib/main.dart`, `SplashScreen`, onboarding persistence, and the custom tab shell with native equivalents.

### Proposed
- Finish this phase before building real feature detail screens.
- Keep placeholder feature screens simple but navigable so shell and flow state can be verified.
- Remove custom bar/background styling pressure early; start from system bars, tab bars, toolbars, sheets, and forms first.

### Risks / Unknowns
- Missing iOS Firebase configuration is the main hard blocker here.
- Notification timing decisions should be documented before implementation begins.

## Phase 2: Content Loading And Learn Browse
Primary work:

- Implement Firestore content repositories for sections, units, and lessons
- Implement logical ID helpers and `reviewLessonId` normalization
- Build Learn tab root, section/unit browse, unit detail lesson path, and lesson start sheet
- Implement progress read model sufficient for unlock states and stars

Dependencies:

| Depends On | Notes |
| --- | --- |
| Phase 1 stores/services | bootstrap and shared Firebase access |
| Progress repository read path | needed for unlock state |

### Observed
- This phase establishes the data backbone required before challenge gameplay can be trusted.

### Proposed
- Validate Firestore decoding and unlock rules before custom visuals are heavily refined.
- Use simplified visuals temporarily if needed to prove correctness faster.

### Risks / Unknowns
- Firestore document shape mismatches may surface here for the first time.
- Logical ID bugs introduced now will cascade into later phases.

## Phase 3: Challenge Engine And Progress Persistence
Primary work:

- Implement challenge engine and per-type answer evaluation
- Implement retry sequencing, timer, star calculation, and level-complete flow
- Implement progress batch update, streak handling, learned words, and SRS logic
- Add strong unit-test coverage for progress and challenge behavior

Dependencies:

| Depends On | Notes |
| --- | --- |
| Phase 2 lesson content | gameplay cannot run without content |
| Progress repository | write path required for completion |

### Observed
- This is the most critical parity phase in the whole roadmap.

### Proposed
- Make this phase blocking for broader feature completion.
- Do not treat this as “UI polish”; most effort should go into deterministic logic and verification.

### Risks / Unknowns
- Backend write semantics may still reveal edge cases not inferable from code alone.
- Challenge-type UX adaptation must not alter answer-state outcomes.

## Phase 4: Auth, Profile, Persona, And Dictionary
Primary work:

- Build login/register/reset/change-password screens and flows
- Implement logged-in vs anonymous profile states
- Implement profile edit, logout, and persona editor
- Implement shared persona renderer and dictionary feature with learned-word filtering

Dependencies:

| Depends On | Notes |
| --- | --- |
| Phase 1 auth/bootstrap | needed for all profile/auth work |
| Phase 3 progress store | needed for profile stats and learned-word dictionary tab |

### Observed
- These features are important user-facing flows but do not need to block the earlier core progression work.

### Proposed
- Implement persona rendering once and reuse it immediately in Profile and Learn.
- Complete dictionary in this phase because it depends on learned words but not on the most complex backend writes.

### Risks / Unknowns
- Remote shirt options may still introduce asset/rendering surprises.
- Auth transitions must be retested after profile and settings flows are added.

## Phase 5: Leaderboard, Chat, Notifications, And Hardening
Primary work:

- Implement leaderboard feature and current-user rank behavior
- Implement character picker, chat detail, session store, and emotion rendering
- Implement notification registration and limited routing if backend payloads are available
- Refine connectivity, loading/error states, and shared feedback patterns

Dependencies:

| Depends On | Notes |
| --- | --- |
| Phase 1 API client | required for REST features |
| AuthStore | needed for chat gating and current-user personalization |

### Observed
- These features rely more on REST and session header behavior than on Firestore progression.

### Proposed
- Keep notification work scoped to what can be verified from backend artifacts.
- Finish REST features only after the shared client/session behavior is stable.

### Risks / Unknowns
- `X-Session-Id` and notification payload behavior are the least-documented integration areas.

## Phase 6: Accessibility, Polish, And Release Readiness
Primary work:

- Dynamic Type, VoiceOver, dark mode, and safe-area validation across all major flows
- XCUITest smoke coverage completion
- Manual staging parity checks against the Flutter app
- Release configuration review and deferred-scope confirmation

Deferred explicitly from v1 unless scope changes:

- `WidgetKit` equivalent of Android widget
- iOS update prompt strategy replacing Android `in_app_update`

### Observed
- The current Flutter app is not a strong accessibility or dark-mode baseline, so the native app must exceed it here.

### Proposed
- Treat this phase as required release work, not optional cleanup.
- Keep deferred scope documented so it does not silently creep back into the v1 release.

### Risks / Unknowns
- Late accessibility fixes can be expensive if views are built without semantic structure from the start.
