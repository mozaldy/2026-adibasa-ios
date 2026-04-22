# Milestone Acceptance Criteria

## Usage
This file turns the roadmap into explicit “done” conditions. A phase is not complete when code exists; it is complete when the criteria below are satisfied.

### Observed
- The current repo does not provide a native implementation baseline, so completion must be defined explicitly rather than informally.

### Proposed
- Use these criteria as phase gates during execution in the future iOS repo.
- Pair each gate with the tests in `verification/test-strategy.md`.

### Risks / Unknowns
- If milestones are closed based on UI progress instead of these criteria, backend and parity bugs will be pushed downstream.

## Phase 1 Done
- The app is building with the latest Xcode and latest iOS SDK.
- Firebase initializes successfully on iOS using project-specific configuration.
- App bootstrap produces one of three states: bootstrapping, onboarding, or main shell.
- Anonymous user creation/restoration works from a clean install.
- Onboarding completion flag is read and written correctly.
- Native five-tab shell is present with placeholder or initial root content for all major tabs.
- Shared API client injects Firebase auth token and stores/forwards `X-Session-Id`.
- Basic design tokens, Liquid Glass usage rules, and shared reusable controls exist and are in active use.
- Navigation and control surfaces rely on standard SwiftUI components first, without custom bar backgrounds that fight Liquid Glass.

### Observed
- This milestone replaces foundational behavior currently spread across `main.dart`, splash, and route shell code.

### Proposed
- Do not move to Phase 2 until these conditions are satisfied on-device/simulator.

### Risks / Unknowns
- If Firebase setup is incomplete, all later backend-heavy phases will be blocked or partially mocked.

## Phase 2 Done
- Sections, units, and lessons load from Firestore with correct ordering.
- Logical ID generation is implemented and validated.
- `reviewLessonId` normalization behavior matches Flutter expectations.
- Learn tab shows section and unit progression with correct unlock/completion states based on progress.
- Unit detail or equivalent native lesson view displays lesson order, star state, and lock state correctly.
- Starting a lesson from a native bottom sheet or equivalent is wired to the challenge engine entry point.

### Observed
- This milestone proves content decoding and browse parity, which are prerequisites for gameplay parity.

### Proposed
- Phase 2 is only done when known sample content can be browsed without unlock mismatches.

### Risks / Unknowns
- Live content irregularities may still surface if staging data differs from code assumptions.

## Phase 3 Done
- All three challenge types are implemented and behave correctly.
- Wrong-answer retry appends the challenge to the end of the queue.
- Lesson timer and star calculation match the Flutter business rules.
- Batch progress update writes lesson progress, streaks, learned words, and SRS together in one authoritative path.
- Level-complete flow supports retry and next lesson behavior.
- Unit tests cover challenge evaluation, star calculation, SRS, and batch progress update behavior.
- Manual comparison against at least one Flutter lesson confirms behavioral parity.

### Observed
- This is the core product milestone; without it, the app is not functionally equivalent to the Flutter version.

### Proposed
- Treat any unresolved progress or SRS discrepancy as a hard stop before Phase 4 is declared complete.

### Risks / Unknowns
- Subtle backend write mismatches can appear only after repeated lesson play and review cycles.

## Phase 4 Done
- Login, register, reset password, logout, edit profile, and change password all work end to end.
- Anonymous vs registered profile states match the current product behavior.
- Profile stats reflect progress data correctly.
- Persona renderer works in Profile and at least one non-Profile surface.
- Persona editor loads options, saves changes, and refreshes the shared avatar state.
- Dictionary loads the local corpus, supports all/learned tabs, and reflects learned words from progress.

### Observed
- This milestone finishes the major user-account and local-reference surfaces.

### Proposed
- Require both automated tests and manual spot checks before closing this phase.

### Risks / Unknowns
- Persona rendering may still need asset-quality tuning even after basic functionality is correct.

## Phase 5 Done
- Leaderboard loads both metrics and shows correct current-user behavior.
- Chat loads characters, supports authenticated messaging, blocks anonymous messaging, and handles emotion-driven UI updates.
- Shared API client/session behavior is validated against staging for leaderboard and chat.
- Notification registration exists and any in-scope routing is documented and working for the supported payloads.
- Shared connectivity, loading, and error-state handling is consistent across REST-backed features.

### Observed
- This milestone completes the non-core but still product-significant network features.

### Proposed
- Close this phase only after staging verification confirms REST/session behavior.

### Risks / Unknowns
- Notification routing may remain partial if backend payloads are still unavailable.

## Phase 6 Done
- Light and dark mode are validated across all major flows.
- Dynamic Type and VoiceOver checks are complete for onboarding, learn, challenge, dictionary, chat, leaderboard, and profile.
- XCUITest smoke suite passes for the agreed critical flows.
- Manual staging parity checklist has been completed.
- Deferred items remain explicitly deferred and are not blocking release.
- No Swift/Xcode implementation work exists for Android-only widget/update parity in v1.

### Observed
- The native app should exceed the current Flutter app in platform quality even while matching business behavior.

### Proposed
- Consider the app release-ready only when this milestone is green.

### Risks / Unknowns
- Accessibility or dark-mode issues found late can still force redesign work if they were not considered during earlier phases.
