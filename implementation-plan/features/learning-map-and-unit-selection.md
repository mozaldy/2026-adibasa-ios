# Feature Plan: Learning Map And Unit Selection

## Scope And Inputs
This feature covers the Learn tab before challenge gameplay: section browsing, unit unlock visualization, lesson-path selection, and lesson start entry.

| Concern | Current Contract | Notes |
| --- | --- | --- |
| Learn root screen | learn tab combines section browsing, unit browse, and lesson entry | currently a two-state browse flow |
| Sections fetch | sections load from Firestore content | ordering matters |
| Units and lessons fetch | units and lessons load from Firestore content | `reviewLessonId` normalization is required |
| Unit map UI | branded map-like unit progression surface | visual metaphor should stay, navigation mechanics can adapt |
| Lesson path UI | unit-specific lesson path with stars and lock states | ordered progression |
| Lesson start surface | unlocked lesson starts from a lightweight confirmation surface | should become a native bottom sheet |
| Progress header | learn flow shows current section/unit context | context should stay visible |
| Progress dependency | unlock and star display come from progress data | content and progress are tightly linked |

### Observed
- The Learn tab is the most custom visual flow in the app and combines content browse, progress state, and persona presence.
- Sections, units, and lessons are content-driven from Firestore, not hardcoded locally.
- The current visual metaphor is branded and game-like, but its interaction model is not fully native to iOS.

### Proposed
- Preserve the sense of map-based progression and branded art direction.
- Adapt navigation mechanics to iOS: clear titles, push/back semantics, bottom sheet for lesson start, no Flutter popovers.
- Keep the content/data model exactly tied to Firestore and progress state.

### Risks / Unknowns
- This feature is visually distinctive, so there may be pressure to clone the Flutter presentation too literally.
- Firestore content shape is inferred from code and not validated against live sample documents in this repo.

## Current Flutter Behavior
Observed runtime model:

| Level | Current Behavior |
| --- | --- |
| Section | Horizontal browsing across sections/maps |
| Unit | Shown as nodes on an S-curve/grid-like map, with previous/next map placeholders |
| Lesson | Shown on a mountain path once a unit is selected |
| Start lesson | Unlocked lesson tap opens a popover, then starts the challenge |

Observed `LearningSelectionScreen` behavior:

1. Base layer always shows `UnitSelectionView`.
2. Selecting a unit stores selected unit/section/lessons in local widget state.
3. A slide-up animation reveals `LessonSelectionView`.
4. Back behavior is intercepted with `PopScope`; back returns from lesson view to map view before leaving the tab.

### Observed
- The screen currently behaves more like an internal two-state mini navigator than a simple static tab root.
- The selected unit lesson overlay is implemented as animation inside one screen rather than a true route push.

### Proposed
- In iOS, model the Learn tab as a proper navigation hierarchy:
  - Learn root: section and unit browse
  - Unit detail: lesson path
  - Lesson start: bottom sheet
- Preserve the user outcome and progression context while making navigation state more explicit.

### Risks / Unknowns
- Replacing the internal slide-up overlay with a push may slightly change animation feel, but it improves native navigation clarity.
- If product insists on the overlay mechanic, it should still be expressed through a native-feeling transition and standard back affordance.

## Unlock Rules And Data Dependencies
Observed from `unit_provider.dart`, `lesson_selection_view.dart`, and progress entities:

| Rule | Current Logic |
| --- | --- |
| First lesson in a unit | Always unlocked |
| Later lessons in same unit | Unlocked only if previous lesson has stars > 0 |
| Lesson stars | Derived from `progress.getLessonStars(lesson.logicalId)` |
| Review lesson mapping | `reviewLessonId` may be normalized from Firestore doc ID to logical ID by matching lessons |
| Current lesson marker | Persona is rendered near the first unlocked incomplete lesson or last completed unlocked lesson |

Observed unit-finish dependency:

- `UnitGridView` checks `progressData.isUnitFinished(sectionLogicalId, unitLogicalId, reviewLessonId)` to determine advanced state.
- Unit lock-state calculation is owned higher in the Learn feature; the native app must preserve equivalent dependency ordering even if the code structure changes.

### Observed
- Progress-based unlock logic depends on logical lesson IDs, not Firestore document IDs.
- `reviewLessonId` normalization is a subtle compatibility behavior that protects against inconsistent content data.

### Proposed
- Define native helper types for `SectionContent`, `UnitContent`, and `LessonProgressState` so unlock decisions are deterministic and testable.
- Move unlock logic into a dedicated native domain helper or repository layer rather than scattering it across views.
- Preserve normalization for `reviewLessonId` in case live content still mixes identifier forms.

### Risks / Unknowns
- Missing or inconsistent `review_lesson_id` data in Firestore could block unit completion if normalization is skipped.
- If lesson sorting by `order` is not preserved exactly, unlock behavior will drift.

## Native iOS UX Translation
Recommended structure:

| Native Surface | Responsibility |
| --- | --- |
| Learn tab root | Section selector + visible unit progress map |
| Unit detail screen | Lesson path and completion states |
| Lesson start sheet | Shows lesson title, progress summary, and start CTA |

Recommended adaptations:

| Current Flutter Pattern | Native Interpretation | Why |
| --- | --- | --- |
| Internal overlay from map to lessons | Push to unit detail or clearly nested in-tab detail | Better back navigation and state restoration |
| Popover lesson start card | Bottom sheet | Matches iOS task-start affordance |
| Hidden/animated custom navigation controls | Use navigation title + back button + optional inline section controls | Improves hierarchy clarity |
| Complex hand-drawn map chrome everywhere | Preserve as illustration/background, keep interactive controls simpler | Balances brand and usability |

### Observed
- The current view hierarchy works, but it relies on custom animation and stateful widget-local flow management.
- The lesson start popover is especially Flutter/Material-specific.

### Proposed
- Keep the map/path metaphors, but route all transitions through explicit native navigation states.
- Use the bottom sheet as the single point where lesson metadata and start/review context are confirmed before challenge entry.

### Risks / Unknowns
- If the art assets only look correct in the current Flutter compositions, some layout experimentation will be needed in the future iOS repo.
- Very literal map interactions may become harder to make accessible with VoiceOver and large text.

## Implementation Checklist
- Implement Firestore repositories for sections, units, and lessons with ordering by `order`.
- Normalize `reviewLessonId` in the native content layer, matching `unit_provider.dart`.
- Build a Learn root view model that loads sections, selected section, units, and progress snapshot.
- Build a unit-progress presentation model that exposes lock/completion/current states.
- Create a unit detail lesson-path screen with lesson order, star state, and lock state.
- Create a bottom sheet for lesson start that replaces the Flutter popover behavior.
- Place persona rendering in a reusable component that can be shown in Learn without owning business logic.
- Add unit tests for lesson unlock ordering and `reviewLessonId` normalization.

### Observed
- This feature depends on stable lesson/progress repositories before the UI can be fully trustworthy.
- The visual layer should not own unlock calculations.

### Proposed
- Implement content decoding and progress-driven unlock rules before polishing the map visuals.
- Verify state correctness with textual or simplified UI representations before reintroducing heavy branded visuals.

### Risks / Unknowns
- Building the custom map visuals too early will hide data-parity issues behind UI complexity.
- If live content includes more sections/units than current art layouts expect, the native layout must remain resilient.

## Acceptance Criteria
- Learn tab loads sections, units, and lessons from Firestore in the same order the Flutter app expects.
- Selecting a unit reveals its lessons with correct lock/unlock states derived from progress.
- The first lesson in a unit is always unlocked; later lessons unlock only after the previous lesson is completed.
- `reviewLessonId` normalization is preserved so unit completion logic works even when Firestore data is inconsistent.
- Starting a lesson happens from a native bottom sheet or equivalent iOS-native confirmation surface.
- Back navigation within the Learn tab is standard iOS behavior and does not trap the user in a custom overlay state.
- Persona placement or current-position indication remains visible without obscuring lesson selection.

### Observed
- Current parity depends more on ordering and unlock rules than on any one animation.
- This feature is the entry point to the highest-risk challenge/progress subsystem.

### Proposed
- Use the acceptance criteria above as the phase gate before challenge implementation proceeds deeply.
- Include manual QA that compares a known progress account between Flutter and iOS for unit/lesson availability.

### Risks / Unknowns
- Without staging data snapshots, some unit-completion edge cases may not surface until integration testing.
