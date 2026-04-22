# Test Strategy

## Testing Goals And Scope
The native iOS app needs broader automated coverage than the current Flutter app.

Current Flutter automated coverage found in `test/**`:

| Area | Covered Today |
| --- | --- |
| Chat datasource/repository/use cases | Yes |
| Dictionary datasource/repository/use cases | Yes |
| Onboarding | No |
| Authentication | No |
| Lessons/challenge engine | No |
| Progress/SRS | No |
| Leaderboard | No |
| Profile/persona | No |

### Observed
- The repo’s current tests protect only a small subset of the actual product risk.
- The highest-risk migration areas are mostly untested in Flutter today.

### Proposed
- Use `XCTest` for all business logic, repositories, and view models.
- Use `XCUITest` for smoke coverage of critical end-to-end flows.
- Add manual QA scripts for backend-integrated paths that still depend on staging data or push payloads.

### Risks / Unknowns
- Without stronger tests in the native app, parity regressions will likely appear in auth/progress flows long after UI work looks finished.

## Unit Test Matrix
Recommended `XCTest` coverage:

| Native Area | Required Tests |
| --- | --- |
| `AuthService` / `AuthRepository` | anonymous bootstrap, register-link, login from anonymous state, logout, reset password, change password reauth |
| `OnboardingStore` | completion flag read/write |
| `LessonRepository` | Firestore decoding, `reviewLessonId` normalization, ordering by `order` |
| `LearnProgressRules` | lesson unlock rules, unit-finish helpers |
| `ChallengeEngine` | challenge mixing, retry queue behavior, learned-word addition |
| `AnswerEvaluator` | correctness for multiple choice, ordering, matching cards |
| `StarCalculator` | star output based on duration and accuracy |
| `ProgressRepository` | batch update composition, streak logic, highest-stars retention, learned-word merge |
| `SRSCalculator` | correct and incorrect outcome calculations, clamping behavior |
| `ReviewSelector` | due-date filtering, fallback ordering, per-day shuffle policy |
| `DictionaryRepository` | JSON decode, search, learned-word filtering |
| `LeaderboardRepository` | top-streak/top-star decode, tolerant name parsing |
| `ChatRepository` / `ChatSessionStore` | character decode, response decode, initial greeting rules, unauthorized gating, pending-request cancellation |
| `ProfileComposer` | logged-in vs anonymous view model composition, stats mapping |
| `PersonaRenderer` helpers | local asset selection, remote shirt option handling, fallback behavior |

### Observed
- The future native app can isolate these behaviors more cleanly than the current Flutter implementation.
- The repo already gives enough logic detail to define deterministic unit tests.

### Proposed
- Build logic-heavy tests in parallel with implementation phases rather than deferring them until the end.
- Use fixture-based DTO tests for Firestore-like documents and REST responses.

### Risks / Unknowns
- Real Firestore and REST payloads may still reveal decoder edge cases not covered by code-inferred fixtures.

## UI Smoke Test Plan
Recommended `XCUITest` smoke flows:

| Flow | Must Verify |
| --- | --- |
| First launch | bootstrap succeeds, onboarding appears when flag is unset |
| Onboarding completion | finish onboarding and land in main shell |
| Learn flow | open Learn tab, select unit, start lesson |
| Challenge completion | finish a short lesson and see level-complete view |
| Dictionary | switch tabs, search, open a result |
| Auth + Profile | log in, view profile, update display name, log out |
| Chat | select character, send message as logged-in user |
| Leaderboard | switch metrics and pull to refresh |

Recommended test doubles:

| Area | Preferred Strategy |
| --- | --- |
| REST | stubbed `URLProtocol` or injected mock `APIClient` |
| Firebase/Auth/Firestore | repository/service protocol mocks for most UI tests; live staging used only for dedicated integration passes |
| Resources | bundled local fixtures for dictionary and content tests |

### Observed
- The most important UI flows cross feature boundaries, especially bootstrap, auth, and challenge completion.
- Fully live backend UI tests would be brittle and hard to maintain.

### Proposed
- Keep UI smoke tests mostly deterministic using mocks/stubs.
- Reserve staging integration runs for a smaller manual or semi-automated test suite.

### Risks / Unknowns
- If the future native app over-couples screens directly to SDK instances, UI test isolation will become much harder.

## Manual QA And Staging Validation
Manual QA checklist for staging-backed verification:

1. Verify anonymous first launch and subsequent registered upgrade.
2. Compare a known account’s unlock states and stars between Flutter and iOS.
3. Complete a lesson with wrong-answer retries and confirm progress changes in Firestore.
4. Validate learned words appear in Dictionary after lesson completion.
5. Validate leaderboard current-user footer behavior for anonymous and registered users.
6. Validate chat character list, initial greeting, emotion changes, and message sending.
7. Validate persona save, then verify updated avatar in Profile, Learn, and Leaderboard contexts.
8. Validate notification cold start if payload examples become available.

### Observed
- Some integrations cannot be fully trusted without staging because this repo omits live backend samples and notification payloads.

### Proposed
- Keep a written manual QA script in the future iOS repo and update it as backend unknowns are resolved.
- Run manual parity checks side by side against the current Flutter app for high-risk flows.

### Risks / Unknowns
- Notification routing and some session-header behavior will remain partially speculative until backend artifacts are shared.

## Exit Criteria For Test Readiness
- All logic-heavy features listed in the unit test matrix have coverage.
- XCUITest smoke flows pass on at least one compact iPhone simulator and one larger iPhone simulator.
- Staging validation has been completed for auth, lessons/progress, leaderboard, chat, and persona update.
- No v1 milestone is considered done unless its acceptance criteria and associated smoke tests are green.

### Observed
- The app’s risk profile justifies stricter exit criteria than the current Flutter repo uses.

### Proposed
- Use this file together with `roadmap/milestone-acceptance-criteria.md` as the quality bar for execution.

### Risks / Unknowns
- If backend staging is unstable, some manual integration checks may need to be repeated late in the cycle.
