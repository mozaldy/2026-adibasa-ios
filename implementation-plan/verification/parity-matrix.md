# Parity Matrix

## Purpose And Interpretation Rules
Use this file as the implementation-time parity checklist between the current Flutter app and the future native iOS app.

Definitions used below:

| Term | Meaning |
| --- | --- |
| `Preserve` | Native iOS implementation should keep the current behavior/business outcome |
| `Adapt` | Native iOS implementation should intentionally change the interaction to match Apple HIG while preserving user outcome |
| `Defer` | Out of iOS v1 scope, documented and intentionally postponed |

### Observed
- The Flutter app mixes business-critical behavior with several cross-platform UI conventions.
- Without an explicit parity matrix, implementation could drift into either over-cloning Flutter UI or over-changing product behavior.

### Proposed
- Treat this file as the source of truth for what must stay identical vs what should become more native.
- Update this matrix in the future iOS repo if product scope changes.

### Risks / Unknowns
- If teams skip documenting intentional adaptations, later QA may label correct iOS-native changes as regressions.
- Some backend-facing rows still depend on staging validation because this repo lacks live payload samples.

## Flow-By-Flow Parity Matrix
| Area | Flutter Baseline | iOS Directive | Status |
| --- | --- | --- | --- |
| App bootstrap | Firebase init, notification permission request, anonymous user init, onboarding gate | `Preserve` bootstrap ordering at a business level, but `Adapt` notification timing if product allows | Planned |
| Splash | Long branded loading surface in `SplashScreen` | `Adapt` to standard launch screen + lightweight bootstrap view | Planned |
| Onboarding | 3 static pages, skip to last page, local completion flag | `Preserve` | Planned |
| Main shell | 5 tabs via custom bottom nav | `Adapt` to native `TabView` while preserving destinations/order | Planned |
| Learn section browse | Section/unit progression from Firestore content | `Preserve` | Planned |
| Learn overlay navigation | Internal slide-up lesson overlay | `Adapt` to more explicit native navigation hierarchy | Planned |
| Lesson start | Popover from lesson button | `Adapt` to bottom sheet | Planned |
| Lesson unlock rules | First lesson unlocked, later lessons depend on previous stars | `Preserve` | Planned |
| Challenge types | multiple choice, ordering, matching cards | `Preserve` | Planned |
| Wrong-answer retry | wrong challenge appended to end of queue | `Preserve` | Planned |
| Challenge feedback | draggable result panel + audio | `Adapt` feedback surface, `Preserve` feedback timing and outcome | Planned |
| Challenge exit | confirmation before losing lesson progress | `Preserve` | Planned |
| Level complete | stars, celebration, retry, next lesson | `Preserve` with minor native visual adaptation | Planned |
| Progress write | one batch update at lesson completion | `Preserve` | Planned |
| Dictionary corpus | bundled JSON file | `Preserve` | Planned |
| Dictionary tabs | all vs learned | `Preserve` | Planned |
| Dictionary browse UI | search + alphabet sidebar + expandable rows | `Adapt` to search-first native list/index strategy | Planned |
| Leaderboard metrics | streak and stars | `Preserve` | Planned |
| Leaderboard switcher | custom tab UI | `Adapt` to segmented control | Planned |
| Leaderboard current-user footer | show current user even if not in top list | `Preserve` | Planned |
| Chat character picker | REST-backed character selection | `Preserve` | Planned |
| Chat initial greeting | automatic `"Hello"` for first-time character session | `Preserve` | Planned |
| Chat auth gating | anonymous users cannot send messages | `Preserve` | Planned |
| Chat mini/full route split | separate `ChatScreen` and `ChatMiniScreen` | `Adapt` to one native chat detail experience | Planned |
| Chat session persistence | in-memory only | `Preserve` | Planned |
| Profile anonymous vs logged-in states | distinct root behavior | `Preserve` | Planned |
| Settings | edit profile, change password, logout | `Preserve` | Planned |
| Persona editor | layered avatar, selectable character/clothes | `Preserve` | Planned |
| Notification deep link | cold-start currently routes through splash | `Preserve` only as needed until clearer payload routing exists | Planned |
| Android widget | Android-only method-channel/widget provider | `Defer` from iOS v1 | Planned |
| Android in-app update | `in_app_update` on splash | `Defer` from iOS v1 | Planned |

### Observed
- Most business logic rows are `Preserve`.
- Most HIG-driven changes are navigation and presentation mechanics, not data behavior.

### Proposed
- Use the matrix during code review to reject accidental behavior drift and also to defend intentional native adaptations.
- Keep the `Status` column current in the future iOS repo as phases progress.

### Risks / Unknowns
- Notification routing cannot be fully specified until payload samples are available.
- Some dictionary and chat visual adaptations may need final design approval even though the business behavior is already clear.

## High-Risk Parity Areas
These rows should receive the strongest automated and manual verification:

| Risk Area | Why High Risk |
| --- | --- |
| Anonymous auth lifecycle | Affects first launch, login/register transitions, and gated features |
| Lesson logical IDs | Drives progress, unlocks, SRS |
| Batch progress update | Updates stars, streaks, learned words, and SRS together |
| SRS calculation | Long-term review scheduling depends on it |
| Review challenge ordering | Due/soonest/day-group ordering affects lesson composition |
| Persona rendering | Shared visual identity across multiple features |
| REST session header | Chat and leaderboard may depend on backend session continuity |

### Observed
- The highest-risk areas are mostly non-visual and cross-feature.
- Several of them span more than one Flutter feature folder.

### Proposed
- Make these areas blocking items for unit tests and parity QA before broad UI polish.
- Use the dedicated feature, backend, and test-strategy docs as the first comparison points during implementation.

### Risks / Unknowns
- The lack of live backend fixtures increases the importance of tolerant decoders and staging verification.

## Sign-Off Checklist
- Every `Preserve` row has an implementation owner and at least one verification step.
- Every `Adapt` row is documented in the feature doc and not treated as an accidental regression.
- Every `Defer` row is explicitly excluded from the v1 milestone acceptance criteria.
- Staging validation has been completed for auth, progress, lesson content, leaderboard, and chat.

### Observed
- The repo is rich enough to define parity expectations, but not enough to guarantee backend edge cases without staging.

### Proposed
- Use this checklist before implementation starts and again before release.

### Risks / Unknowns
- If sign-off happens without staging checks, backend mismatches may be discovered too late.
