# Feature Plan: Challenge Game And Level Completion

## Scope And Inputs
This feature covers lesson start, challenge sequencing, answer evaluation, retry behavior, timer, star scoring, progress writes, and level-complete celebration.

| Concern | Current Contract | Notes |
| --- | --- | --- |
| Challenge screen | one lesson-wide gameplay loop | owns sequencing, exit, and completion behavior |
| Game state | lesson start mixes new and review challenges, tracks timer, stars, and next lesson | logic-heavy |
| Answer evaluation | correctness rules exist for all challenge types | must be deterministic and testable |
| Star scoring | stars are calculated from duration and accuracy | parity-critical |
| Progress write orchestration | challenge results collapse into one batch progress update | single authoritative write path |
| Result feedback UI | answer cards plus a post-answer feedback surface | surface can adapt, semantics cannot |
| Matching-card state | matching interaction has dedicated state ownership | do not merge casually with other challenge state |
| Feedback audio | bundled correct/wrong sounds are part of the response loop | haptics can be added on iOS |
| Level-complete UI | celebration plus retry and next actions | stays branded but more native |
| Progress persistence | batch write updates Firestore progress and SRS | highest-risk contract in the app |

### Observed
- This is the single most behaviorally critical feature in the product.
- The Flutter UI is custom and game-like, but its business logic is what must be preserved exactly.
- Challenge completion is the main write path for stars, learned words, streaks, and SRS.

### Proposed
- Preserve challenge order, retry behavior, correctness logic, and progress writes exactly.
- Adapt the surface to iOS-native interaction patterns where needed, especially result feedback and exit confirmation.
- Implement the business logic under unit test before polishing the final gameplay presentation.

### Risks / Unknowns
- Small changes to retry ordering, logical IDs, or SRS writes will silently break long-term progression.
- The repo does not contain live lesson documents, so tolerant decoding should be retained.

## Current Flutter Gameplay Behavior
Observed from `ChallengeScreen` and `ChallengeGameNotifier.startLesson()`:

1. Starting a lesson loads new challenges from the lesson content.
2. If `newChallengeCount == 0` and challenges exist, Flutter treats it as legacy data and uses all lesson challenges.
3. If `srsChallengeCount > 0`, review challenge IDs are fetched from progress.
4. If no due review challenges exist, fallback challenges are pulled randomly from other lessons in the same unit.
5. New and review challenges are concatenated into one game lesson.
6. Timer starts when the combined challenge list is non-empty.

Observed challenge types:

| Challenge Type | Source Shape | Current UI Treatment |
| --- | --- | --- |
| `multiple_choice` | question + options | selectable answer cards |
| `ordering` | `word_bank` + `correct_answers` | word sequence assembly |
| `matching_cards` | `cards` array | matching interaction using provider state |

Observed answer loop:

| Step | Current Behavior |
| --- | --- |
| Submit | Evaluate current answer |
| Correct answer | record success, optionally add learned word |
| Wrong answer | record failure, append current challenge to end of list for retry |
| Feedback | show result panel + audio |
| Continue | advance to next challenge or complete lesson |

### Observed
- The retry mechanic is not “retry in place”; wrong challenges are appended to the end of the lesson queue.
- Learned words are only added for correct multiple-choice challenges with `wordToLearn`.
- The timer is lesson-wide, not per-challenge.

### Proposed
- Preserve the exact sequencing model, including end-of-queue retries.
- Build a native challenge engine that is UI-agnostic and outputs challenge-state transitions for SwiftUI views.
- Keep learned-word addition and timer behavior identical to Flutter.

### Risks / Unknowns
- If retry behavior is simplified during implementation, star scoring and SRS outputs may drift from Flutter expectations.
- Matching-card UX will need careful native adaptation without changing completion semantics.

## Progress, Stars, And SRS Integration
Observed `ChallengeProgressHandler.completeLesson()` and `ProgressRepositoryImpl.batchUpdateProgress()` behavior:

| Concern | Current Logic |
| --- | --- |
| Star calculation | Triggered once at lesson completion |
| Result aggregation | Collect incorrect count per challenge and final correctness |
| SRS update | Applied to every challenge result in one batch |
| Lesson progress | Stores highest stars, attempt count, timestamps |
| Learned words | merged into set |
| Streak | increment/reset based on last activity date |
| Final write | one merged Firestore progress write |

Observed review selection behavior from `reviewChallengeIdsProvider`:

- Due review entries are chosen when `nextReviewDate <= now`.
- If none are due but SRS entries exist, Flutter falls back to all SRS entries.
- Entries are grouped by day, days are sorted, and challenges inside a day are shuffled.

Observed next-lesson behavior:

- `ChallengeGameNotifier.getNextLesson()` resolves the next lesson in the current unit by sorting lessons by `order` and taking the next item.

### Observed
- Progress writes happen at lesson completion, not per answer interaction.
- SRS and lesson progress are inseparable at the moment of finalization.
- Review ordering has specific date-grouping behavior in the provider layer, not only repository sorting.

### Proposed
- Implement a single authoritative native `ChallengeCompletionService` or repository operation that mirrors the current batch semantics.
- Put star calculation, challenge result collapsing, and progress writes under dedicated unit tests.
- Preserve next-lesson lookup as a content-layer helper for the level-complete screen.

### Risks / Unknowns
- If the iOS app writes progress incrementally after each challenge instead of batching, parity and failure semantics will differ.
- The repo does not expose all live edge cases for malformed or legacy SRS data.

## Native iOS UX Translation
Recommended iOS adaptations:

| Current Flutter Pattern | Native Interpretation | Reason |
| --- | --- | --- |
| Custom full-screen stack with draggable result panel | Bottom-aligned feedback tray/sheet with clear primary CTA | More native and more accessible |
| Custom close intercept dialog | Native confirmation dialog or alert | Standard destructive-exit pattern |
| Audio-only correctness emphasis | Combine with haptics and accessible announcements | Better iOS feedback design |
| Highly custom control placement | Maintain one primary bottom CTA and strong content hierarchy | Better ergonomics |

Recommended native screens:

| Native Surface | Responsibility |
| --- | --- |
| `ChallengeView` | gameplay container |
| `ChallengeRenderer` | per-type answer UI |
| `ChallengeFeedbackSheet` | correct/incorrect explanation + continue |
| `LevelCompleteView` | stars, summary, retry/next actions |

### Observed
- The current challenge UI is effective but depends on a very Flutter-specific layering model.
- Exit handling and feedback surfaces are strong candidates for native adaptation without changing business outcomes.

### Proposed
- Keep the app feeling like a native iPhone learning game, not a Flutter screen transplanted into SwiftUI.
- Use haptics for correct/incorrect result feedback and subtle star-award moments.
- Keep animations purposeful and short; gameplay should feel responsive, not ornamental.

### Risks / Unknowns
- Over-customizing the native challenge UI too early can hide parity issues in the game engine.
- Matching-card and ordering interactions may need accessibility-specific alternate interaction support.

## Implementation Checklist
- Build native lesson/challenge DTO decoding that supports current challenge type aliases.
- Implement a challenge engine that supports new + review challenge mixing.
- Implement the end-of-queue retry behavior for incorrect answers.
- Implement lesson timer tracking and star calculation parity.
- Implement learned-word accumulation rules exactly.
- Implement aggregated result collapse into `challengeId`, `incorrectAttempts`, `finalAttemptCorrect`.
- Implement batch progress update to Firestore using the same nested data contract.
- Build native challenge renderers for multiple choice, ordering, and matching cards.
- Build level-complete summary with retry and next-lesson behavior.
- Add unit tests for answer evaluation, retry sequencing, star calculation, and batch progress composition.

### Observed
- The logic is already separable from the widget tree, even though Flutter wires it through providers and widget state.
- Correctness and persistence behavior are more important than reproducing the current exact animations.

### Proposed
- Implement and test the non-UI challenge engine before the final SwiftUI screens are polished.
- Use the same logical ID helpers across challenge engine and progress repository code.

### Risks / Unknowns
- If challenge engine state is split between multiple view models without a clear owner, parity bugs will be difficult to diagnose.
- Audio asset timing on iOS may require minor tuning to avoid delayed playback.

## Acceptance Criteria
- Starting a lesson yields the same challenge mix rules as Flutter, including legacy `newChallengeCount == 0` handling and SRS fallback behavior.
- Multiple choice, ordering, and matching-card challenges all evaluate correctly.
- Incorrect challenges are appended to the end of the queue for retry.
- Learned words are added only under the same conditions Flutter uses today.
- Completing a lesson computes stars, aggregates challenge results, updates SRS, updates lesson progress, updates streaks, and writes one merged progress payload.
- Exiting a lesson before completion confirms loss of in-progress lesson state.
- Level-complete view shows the final result and supports retry and next-lesson continuation.
- The challenge flow remains usable with Dynamic Type, VoiceOver, and dark mode enabled.

### Observed
- The current parity gate is dominated by progression correctness, not visual fidelity.
- This feature is the best candidate for heavy automated unit coverage in the native app.

### Proposed
- Treat this file’s acceptance criteria as a blocking milestone for release readiness.
- Include direct manual comparison against Flutter for at least one lesson containing all challenge types.

### Risks / Unknowns
- Without a shared set of staging lesson fixtures, parity validation may require side-by-side manual runs with the existing Flutter app.
