# Feature Plan: Leaderboard

## Scope And Inputs
This feature covers leaderboard data loading, metric switching, current-user rank treatment, refresh behavior, and logged-out handling.

| Concern | Current Contract | Notes |
| --- | --- | --- |
| Leaderboard screen | metric switching, refresh, ranked list, current-user footer | single-tab-root feature |
| Remote datasource | REST endpoints for streak and stars | shared API client required |
| Model decoding | fallback display-name handling and optional persona payload | decoder must be tolerant |
| Feature state | current tab, loading, list, and error | straightforward view-model state |
| User state | current user identity affects footer behavior | anonymous vs registered matters |
| Progress dependency | current user fallback rank metrics come from progress | used when current user is not on returned board |

Endpoints observed:

| Metric | Endpoint |
| --- | --- |
| Streak | `GET /progress/leaderboard/top_streaks` |
| Stars | `GET /progress/leaderboard/top_stars` |

### Observed
- Leaderboard is REST-backed, not Firestore-backed.
- The feature is partly public and partly personalized: the global list loads, but the current-user rank treatment depends on auth state.
- Persona data may be embedded in leaderboard responses.

### Proposed
- Preserve the two-metric leaderboard and REST contract exactly.
- Express the metric switch as a native segmented control or equivalent.
- Keep personalized current-user treatment consistent with Flutter.

### Risks / Unknowns
- Real API response variation is not visible in the repo, so DTOs should be resilient.
- Persona payload completeness in leaderboard responses is not guaranteed by the code alone.

## Current Flutter Behavior
Observed from `LeaderboardScreen`:

| Behavior | Current Logic |
| --- | --- |
| Initial load | triggers `getLeaderboard()` after first frame |
| Tab switch | switches between streak and star metrics |
| Refresh | `RefreshIndicator` reloads current metric |
| Top 3 users | rendered in custom podium |
| Remaining users | rendered in ranked list |
| Current logged-in user on board | shown again as highlighted current-user card |
| Current logged-in user not on board | synthetic `LeaderboardUser` built from current progress |
| Anonymous user | sees unauthorized prompt instead of current-user rank |

Fallback display-name behavior from `LeaderboardUserModel.fromJson()`:

- If `display_name` is missing and `photo_url` exists, Flutter attempts to parse a `text` query parameter from the URL.
- If that fails, it falls back to `uid` and then `'User'`.

### Observed
- The feature is tolerant of imperfect backend payloads.
- Personalized current-user rendering is important even when the user is not in the top list.
- The current podium UI is visually custom but not functionally complex.

### Proposed
- Preserve the tolerant payload parsing and current-user fallback behavior.
- Keep a branded top-three treatment if desired, but use native layout and typography discipline.
- Use pull-to-refresh and clear loading/empty/error states in the iOS implementation.

### Risks / Unknowns
- The server may return variable payload sizes or missing persona fields that the native decoder must not crash on.
- The current “show current user below the list” behavior must be preserved intentionally, not rediscovered late.

## Native iOS Translation
Recommended native structure:

| Native Surface | Responsibility |
| --- | --- |
| Leaderboard root | segmented metric switch + ranked content |
| Top ranks section | top 3 presentation |
| Rank list section | remaining users |
| Current user summary | footer card shown conditionally |

Recommended UX decisions:

| Current Flutter Pattern | Native Interpretation | Why |
| --- | --- | --- |
| Custom tab bar | Segmented control | Standard metric switching pattern |
| RefreshIndicator | pull-to-refresh | Native expectation |
| Unauthorized inline widget | native inline callout with login CTA if desired | More native presentation |

### Observed
- The feature’s navigation demands are light; it fits cleanly as a single tab root screen.
- The main parity challenge is data treatment, not navigation.

### Proposed
- Keep the screen one level deep inside the Leaderboard tab.
- Preserve top-three emphasis, but avoid overbuilding the visuals before backend parsing and current-user rules are correct.

### Risks / Unknowns
- If product later wants tap-through profiles from leaderboard rows, that would be a scope expansion not evidenced in this repo.

## Implementation Checklist
- Implement `LeaderboardRepository` with the two observed endpoints.
- Add auth/session header injection through the shared native `APIClient`.
- Decode `LeaderboardUser` payloads tolerantly, including display-name fallback behavior.
- Build a view model for loading, refresh, metric switching, and current-user footer logic.
- Reuse persona rendering if leaderboard responses include persona data.
- Add unit tests for parsing, metric switching, and current-user footer derivation.

### Observed
- This feature has clear REST seams and a small number of state transitions.
- It depends on `AuthStore`, `ProgressStore`, and `APIClient`.

### Proposed
- Implement leaderboard after core networking/auth header infrastructure exists.
- Verify both anonymous and logged-in states explicitly in UI tests.

### Risks / Unknowns
- Backend rate limits or auth requirements for these endpoints are not documented in the repo.
- If the server requires a valid `X-Session-Id`, the shared API client must already be in place.

## Acceptance Criteria
- The app loads top-streak and top-star leaderboards from the observed endpoints.
- Switching metrics reloads or updates the list correctly.
- Pull-to-refresh reloads the active metric.
- Top users and remaining users render in ranked order.
- Logged-in users see a highlighted current-user summary even when they are not present in the returned leaderboard list.
- Anonymous users do not see a current-user ranking card and instead see the current login prompt/callout behavior.
- Missing or partial display-name data is handled gracefully.

### Observed
- The current feature has straightforward parity conditions.
- The most important personalized rule is the current-user footer behavior.

### Proposed
- Use the acceptance criteria above as the implementation gate for leaderboard parity.
- Add manual QA against both logged-in and anonymous accounts.

### Risks / Unknowns
- Final copy and visual treatment of the anonymous prompt may change in the native app, but gating semantics must not.
