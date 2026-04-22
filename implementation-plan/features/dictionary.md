# Feature Plan: Dictionary

## Scope And Inputs
This feature covers the local dictionary dataset, search, learned-word filtering, and browse behavior.

| Concern | Current Contract | Notes |
| --- | --- | --- |
| Dictionary screen | searchable dictionary with all/learned segmentation | browse plus search |
| Local data load | bundled local JSON corpus | no network dependency for the corpus |
| Feature state | selected tab, search query, filtered results, loading/error | simple view-model-driven state |
| Word model | `word`, `definition`, `labels`, `example_sentence` | preserve payload shape |
| Progress dependency | learned words drive learned-tab contents | progress is the only external dependency |

### Observed
- Dictionary is local-first and does not depend on network APIs for the corpus.
- Learned-word filtering depends on progress state from Firestore.
- The current UI mixes search-first behavior with an alphabet sidebar when not searching.

### Proposed
- Preserve the local bundled corpus and learned/all segmentation.
- Make search the primary iOS affordance and alphabet jumping a secondary enhancement.
- Keep filtering behavior tied to progress-driven learned words.

### Risks / Unknowns
- Sorting/indexing behavior for Javanese/Indonesian content may need validation once implemented with native collation tools.
- Very long definitions or examples may need adaptive disclosure treatment in a native list.

## Current Flutter Behavior
Observed from `DictionaryScreen`:

| Behavior | Current Implementation |
| --- | --- |
| Initial load | `loadWords()` on first frame |
| Tabs | `All` and `Learned` via `TabController` |
| Search | Updates provider on every text change |
| Learned refresh | Listens to `progressProvider` changes and refreshes when learned word set changes |
| List item | Expand/collapse one item at a time |
| Empty states | Different copy for empty learned tab vs no search results |
| Alphabet sidebar | Visible only when not loading, list non-empty, and search query empty |

### Observed
- Dictionary state is simple but responsive to external progress changes.
- The screen supports one expanded row at a time, which maps well to disclosure-style behavior.
- Learned words are not stored separately inside the dictionary feature.

### Proposed
- Preserve one-source-of-truth behavior: local corpus + progress-derived learned filter.
- Use a native searchable list with expandable or push-detail presentation depending on readability.
- Refresh learned filtering whenever progress store changes.

### Risks / Unknowns
- If expansion in-place becomes awkward under Dynamic Type, a push detail screen may be preferable while still preserving the same information.
- The repo does not define explicit locale/collation rules for alphabet grouping.

## Native iOS Translation
Recommended native structure:

| Native Surface | Responsibility |
| --- | --- |
| Dictionary root | Searchable list with segmented control or picker for `All` / `Learned` |
| Dictionary row | Summary word row |
| Dictionary detail / expansion | Definition, labels, example sentence |

Recommended adaptations:

| Current Flutter Pattern | Native Interpretation | Why |
| --- | --- | --- |
| Custom alphabet sidebar | Prefer `searchable` plus optional indexed list support | More native and simpler |
| One expanded card in a long list | Use inline disclosure or push detail depending on readability | Better with Dynamic Type |
| Manual tab bar styling | Use segmented control or native section switching | Matches iOS content filtering patterns |

### Observed
- Search is the primary utility of the feature.
- The custom alphabet sidebar is helpful but not the only way to browse the dataset.

### Proposed
- Implement search first, then add indexed browsing only if it still materially improves the experience after native search is in place.
- Preserve the empty-state distinction between “no learned words yet” and “no search results.”

### Risks / Unknowns
- Native indexed list support may not be worth the complexity if search already covers the main user need.
- Some words may need normalization for case/diacritics if native search behavior differs from Flutter.

## Implementation Checklist
- Bundle `data/kamus_jawa_indo.json` into the native project resources.
- Build a local dictionary repository that decodes the JSON into native models.
- Build a dictionary view model supporting `all`, `learned`, and `searchQuery`.
- Connect learned-word filtering to `ProgressStore.learnedWords`.
- Decide between inline expansion or push detail, and document the final choice in the parity matrix.
- Provide loading, empty, and error states that match the current functional outcomes.
- Add unit tests for JSON decode, search filtering, and learned-word filtering.

### Observed
- This feature is largely deterministic and well suited to early unit testing.
- It has minimal backend risk compared to lessons or auth.

### Proposed
- Implement this feature after `ProgressStore` exists, since learned filtering depends on it.
- Use it as an early proof point for native searchable-list ergonomics and dark mode styling.

### Risks / Unknowns
- Large list performance should still be validated on older supported devices, even though the dataset is local.
- If the native project later adds localization, search normalization rules may need revisiting.

## Acceptance Criteria
- The native app loads the bundled dictionary corpus and displays entries correctly.
- Users can switch between all words and learned words.
- Search filters the currently selected dataset.
- Learned words update when lesson progress changes.
- Empty states distinguish between “no learned words yet” and “no results found.”
- The feature remains usable with Dynamic Type, VoiceOver, and dark mode.

### Observed
- The current feature contract is narrow and stable.
- Existing Flutter tests already cover part of this data/domain area.

### Proposed
- Carry forward the data-domain test discipline here and expand it in the native codebase.
- Keep UX adaptations modest because the current product behavior is already simple and sound.

### Risks / Unknowns
- Exact row-expansion behavior may evolve during native implementation, but information parity must remain intact.
