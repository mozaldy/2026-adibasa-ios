# Adibasa iOS · First design pass

14 December 2026 · [Original audit, HIG references and ten usability heuristics](README.md)

A learner can now start a lesson without downloading chat, see exactly which answer was wrong, and choose the meaning of a word to practice. The railway, characters and warm palette stay. Controls use the same type and color rules across the four tabs.

## Two decisions to review

**Where to start.** Ngobrol still opens first. The invitation to learn without downloading sits below the download card. Compare this with opening Belajar first in the [beginner study](README.md#release-checks). Measure whether people start a lesson unaided and discover chat later.

**How to score retries.** Completing a matching set earns credit. The result explains how many retries it took. This treats the exercise as guided practice. If the course needs a first-attempt accuracy measure, record it separately.

## What learners see

| Ngobrol in Light Mode | Ngobrol in Dark Mode | A word from Kamus |
| --- | --- | --- |
| ![A greeting, translation and a way to learn without downloading](updated/welcome-light.png) | ![Dark text on the mint download button](updated/welcome.png) | ![A practice draft waiting for chat setup](updated/practice.png) |

**Ngobrol** identifies the AI character, shows the download size and explains where chat runs. A practice suggestion becomes a draft. If another draft exists, the learner can cancel, append or replace. Drafts belong to each character and live in memory during the session. Closing the app can lose them. The pre-download screen explains when editing becomes available.

| Original feedback | Revised in Light Mode | Revised in Dark Mode |
| --- | --- | --- |
| ![The incorrect choice has a checkmark](evidence/wrong.png) | ![Jawabanmu has a cross and Jawaban benar has a checkmark](updated/result.png) | ![Both graded choices stay legible after submission](updated/result-dark.png) |

**Belajar** distinguishes selection from correctness through symbols, text and color. It blocks incomplete word orders, confirms exits from unfinished work, and keeps feedback visible until the learner continues. The railway uses readable signs over the artwork. At accessibility text sizes a list gives each unit room to wrap.

| Belajar | Largest text size | Kamus | Profil |
| --- | --- | --- | --- |
| ![Railway with progress on station signs](updated/railway.png) | ![Unit list with large headings and completion counts](updated/large-text.png) | ![Dictionary with saved filter and separate bookmarks](updated/dictionary.png) | ![Profile with character editing and grouped settings](updated/profil.png) |

**Kamus** retains all 1,888 definitions across 1,863 headwords, restoring 25 previously lost meanings. Searching for *bahan pakaian* brings that meaning of *bakal* to the top. Practice uses the selected meaning. A bookmark saves the whole word.

**Profil and settings** use one character editor and remember the lesson sound preference. Chat settings describe reply preferences without RAM controls. **Tentang kamu** explains who uses the notes. Clearing them requires confirmation and leaves chat history intact.

## Design rules and verification

- Use [native prominent glass](../../adibasa/Core/DesignSystem/GlassComponents.swift) for floating lesson actions and filled buttons inside cards. Placement determines the material. Both use the same adaptive action colors. See Apple’s [Materials](https://developer.apple.com/design/human-interface-guidelines/materials) and [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons).
- White on deep green measures 6.63∶1 in Light Mode. Dark green on mint measures 7.81∶1 in Dark Mode. The [regression tests](../../adibasaTests/DesignReviewTests.swift) check 11 opaque pairs in each appearance against 4.5∶1. Check glass, overlays and pressed states on the rendered screen because the backdrop affects contrast.
- The Release simulator build succeeded. All 27 tests in four unit suites passed. New cases cover adaptive colors, dictionary indexing and filters, shared bookmarks and matching retries.
- Simulator checks used an iPhone 17 Pro on iOS 26.5. They covered all four tabs, both appearances, the large-text unit list, an incorrect answer, matching with retries, partial word ordering, the exit confirmation and a dictionary draft before download. Canceling a second practice request preserved the first draft. The link to learn without downloading opened Belajar. These are selected checks. The [full release checklist](README.md#release-checks) remains open.

## Next work in priority order

1. **Account and progress safety** · Coordinate reauthentication and account deletion with the backend. Verify partial failure, retry and guest progress merging using test accounts. Showing an available sync error only covers part of this work.
2. **Accessibility and live flows** · Check real VoiceOver navigation, compact devices, larger text throughout, Increase Contrast, Reduce Transparency, and Reduce Motion for animated characters. Exercise interrupted downloads, live generation and sign-in on hardware.
3. **Learner validation** · Run the launch comparison, test whether beginners understand the scoring and draft behavior, and review Indonesian instructions and Arekan examples with local speakers.
