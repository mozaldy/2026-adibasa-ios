# Open Questions And Repo Gaps

## How To Use This File
This file lists unresolved questions where the planning package alone is not enough. Each item names the missing artifact, decision, or external confirmation needed to de-risk implementation.

### Observed
- The repo is detailed enough to plan implementation, but not enough to eliminate all integration uncertainty.

### Proposed
- Resolve high-priority questions before or during the earliest relevant phase, not after feature code is already deep.
- Keep this file execution-focused. Original-repo provenance lives in `appendix/source-provenance.md`.

### Risks / Unknowns
- If these questions are deferred too long, the future iOS implementation will make assumptions that later require rework.

## Backend And Data Questions
| Priority | Question | What To Review Next |
| --- | --- | --- |
| High | What do live `sections` documents actually look like, including optional fields and any legacy challenge shapes? | Firestore export or staging screenshots for `sections/{section}/units/{unit}/lessons/{lesson}` |
| High | Are any live `review_lesson_id` values still Firestore doc IDs instead of logical IDs? | Real unit documents from staging |
| High | What is the exact live shape of `users/{uid}.progress`, especially legacy `lesson_stars` and timestamp fields? | Firestore user document samples from old and current accounts |
| High | What is the actual Firestore payload shape for `persona/clothes.items`? | Staging `persona/clothes` document |
| High | Does backend chat/leaderboard require `X-Session-Id` continuity only within a runtime or across restarts? | Backend API/session documentation or staging traces |
| Medium | Are there any additional leaderboard fields or persona variants not surfaced in current models? | Real leaderboard API responses |
| Medium | Are there additional chat emotions or character metadata values beyond the current enum/model expectations? | Real `/characters` and `/chat` responses |

### Observed
- Most open questions involve live backend payloads rather than ambiguous local code.

### Proposed
- Gather these artifacts before or during Phases 1 through 3.
- Preserve tolerant decoding even after samples arrive, because legacy data may persist in production.

### Risks / Unknowns
- Until samples are reviewed, some decoder edge cases will remain hypothetical.

## Platform And Configuration Questions
| Priority | Question | What To Review Next |
| --- | --- | --- |
| High | What is the correct iOS Firebase app configuration? | Firebase console app registration and `GoogleService-Info.plist` |
| High | What APNs entitlements, team IDs, and capabilities are required for push? | Apple Developer portal configuration and backend push setup |
| Medium | What notification payloads should route into the app, and to which destinations? | Sample push payloads and product routing rules |
| Medium | Is there any iOS-specific requirement for update prompting in v1 despite Android-only update prompting today? | Product decision, App Store release strategy |
| Low | Is there future demand for a WidgetKit extension in v1 or shortly after? | Product roadmap confirmation |

### Observed
- The Flutter repo is missing the core iOS platform artifacts required for Firebase and push implementation.

### Proposed
- Treat the Firebase and push questions as blockers for execution, not documentation-only gaps.
- Keep widget/update questions explicitly separate so they do not contaminate v1 scope unintentionally.

### Risks / Unknowns
- Notification routing cannot be finalized responsibly without payload examples.

## Product And UX Questions
| Priority | Question | What To Review Next |
| --- | --- | --- |
| Medium | Should notification permission timing stay at app launch or move to a more contextual moment on iOS? | Product decision informed by HIG |
| Medium | Is the separate mini-chat route a required product behavior or only a presentation choice? | Product/design review |
| Medium | Does the team want the Learn flow to preserve the slide-up lesson overlay, or is push navigation preferred on iOS? | Product/design review |
| Low | Should the dictionary keep indexed side navigation if search-first native UX proves sufficient? | UX review after first native prototype |
| Low | Is iPad a supported experience target for v1, or only size-class-safe fallback? | Product/device support decision |

### Observed
- These are mostly adaptation questions, not backend contract questions.

### Proposed
- Resolve them through explicit product/design decisions and then record the result in the future iOS repo.
- Until then, the plan defaults remain: native tab bar, native push/sheet navigation, one chat detail experience, and search-first dictionary UX.

### Risks / Unknowns
- Unresolved product adaptation questions can cause churn late in UI implementation even when the data layer is already stable.

## Provenance Note
If a human reviewer later regains access to the original Flutter repo and needs to audit a specific decision, use `appendix/source-provenance.md`. The main implementation flow should not depend on that access.

### Observed
- The main planning package is now intended to be executable without the original repo.

### Proposed
- Treat provenance as optional human audit support, not as a required implementation input.

### Risks / Unknowns
- Some edge cases may still be easier to validate if a human can compare against the original repo, but the plan should remain sufficient without it.
