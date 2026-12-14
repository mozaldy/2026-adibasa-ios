# Adibasa · iOS design review and repair plan

14 December 2026 · Product design, content and engineering · [Fix order](#delivery-plan) · [Design system](#one-visual-language) · [Release checks](#release-checks)

> This review records the original experience. See the [implementation report and updated screenshots](IMPLEMENTATION.md) for changes, verification and remaining work. Source links below point to the reviewed revision.

**Give beginners a first win before asking them to download 1.38 GB.** My recommendation is to open Belajar for a new learner, with one unmistakable starting lesson. Keep the other three tabs available immediately. Remember the last active tab on return and respect direct links. This is a product hypothesis to test against a clearer Ngobrol introduction.

The characters, the train and the way a dictionary word can become a conversation are Adibasa’s strongest assets. Keep all three. Give the learner a consistent way to tell what to do, what happened and what they can do next. The most urgent defects are a wrong answer that looks correct, unreadable small text, and account controls that leave people guessing about their data.

| A wrong answer | First visit to chat | Larger text |
| --- | --- | --- |
| ![A green check and red outline mark the same wrong answer](evidence/wrong.png) | ![Wulan appears three times alongside a download, four personas and a composer](evidence/ngobrol.png) | ![The setup description truncates while the main button text stays small](evidence/ngobrol-ax.png) |
| The learner gets conflicting feedback. | The learner can try to send before chat is available. | The explanation truncates and the action stays small. |

### Scope and evidence

I reviewed the SwiftUI source through `678cfe5`, checked the bundled dictionary and calculated contrast from the sRGB assets. I used an iPhone 17 Pro simulator running iOS 26.5 at 402 × 874 pt. Ngobrol, setup, notes and the practice handoff were captured on the latest Release build. Kamus, Profil and Belajar captures came from `7cbc1d5`. The intervening changes affected the chat header and Rive views. The simulator already had guest progress, so the new learner recommendation comes from the launch code and the download state.

Screenshots show observed behavior. Findings about scoring logic, sign-in, storage, live replies and recovery come from source inspection unless noted. I inspected accessible labels in the simulator. Full VoiceOver testing remains open. No account changes, live model download, generated conversation or learner study were performed. Physical-device checks are still needed. All images show the original experience or the stated earlier build. Proposed layouts below are sketches.

**How to use this review**

I recommend resolving P0 items before the next release because they affect comprehension, data control or account access. P1 affects a core task. P2 improves speed or polish. These are design priorities. Apple’s account rule is identified separately. H1–H10 refer to [Nielsen’s heuristics](https://www.nngroup.com/articles/ten-usability-heuristics/).

## Delivery plan

| Order | Work and owner | Acceptance gate |
| --- | --- | --- |
| 1 · P0 | **Design + iOS** — Pair colors and scale type. Pilot the new action styles. Start with Kamus filters, the download button and lesson feedback. | Both appearances pass the contrast checks below. At maximum text size the task, answer and action all remain readable and reachable. |
| 2 · P0 | **Learning + iOS** — Correct answer feedback, scoring and missing dictionary senses. | Every score can be explained from the feedback. Searching either meaning of *bakal* finds the word. |
| 3 · P0 | **iOS + backend** — Make deletion discoverable and reliable, expose sync failures and guard bulk deletion. Start this alongside step 1. | A test account can be deleted from Profil. Failed writes and partial deletion never report success. Canceling keeps data intact. |
| 4 · P1 | **Product + Indonesian editor + iOS** — Prototype the first lesson, simplify download and make the Kamus → Ngobrol handoff safe. | A new guest can practice without downloading anything. A returning learner never loses a draft or has a prompt sent unexpectedly. |
| 5 · P1 | **Design + iOS** — Apply the same controls to the railway, passport, chat, dictionary and profile. Finish accessibility and motion work. | A learner can resume, answer, look up a word, save it and find it again in both appearances and with VoiceOver. |
| 6 · P2 | **Design + QA** — Refine animation, remove duplicate information, tune density and test the revised flows with learners. | The release checks pass. Record unresolved issues by task and severity. |

Build one complete path first. Take a guest from **Mulai pelajaran** through a wrong answer to **Lanjut**, then show the next lesson. This exercises type, controls, feedback, navigation and the railway transition before those patterns spread to other tabs.

## One visual language

### 01 · P0 · Contrast fails in both appearances · H4, H5, H8

| [Kamus in Light Mode](evidence/kamus.png) | [Kamus in Dark Mode](evidence/kamus-dark.png) |
| --- | --- |
| ![Low-contrast gold, olive badges and pale bookmarks](evidence/kamus.png) | ![White type on a light olive action and active filter](evidence/kamus-dark.png) |

The [shared primary style](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/DesignSystem/GlassComponents.swift#L24) always uses white on a gradient. The palette makes the fill lighter in Dark Mode. The [Kamus filters](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Kamus/KamusTabView.swift#L34) and [ordering chips](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/ChallengeRunnerView.swift#L457) use that same white on a flat fill. The shared pill uses its tint twice, once for the text and again for its background.

| Current pair | Light | Dark | Fix |
| --- | ---: | ---: | --- |
| White on BrandGreen, selected filter or word | 4.03:1 | 2.49:1 | Pair the fill and label explicitly. Add a selected marker. |
| Gold on its 14% tint over a card, daily word | 1.64:1 | 7.38:1 | Use high-contrast ink for the words. Keep gold in the illustration. |
| Bronze on its 14% tint over a card, guest badge | 3.33:1 | 3.35:1 | Simplify to “Tamu” in secondary ink. |
| BrandBrown at 45% on a card, ordering hint | 2.51:1 | 3.74:1 | Use an opaque secondary text color. |
| DestructiveText on DestructiveBg, wrong answer | 4.23:1 | 7.48:1 | Darken the light error label or use primary ink with an error symbol. |
| BrandBrown on SurfaceCream, reading text | 9.94:1 | 14.47:1 | Keep this pair. |
| White on the fixed railway green | 6.63:1 | 6.63:1 | Use this green as the starting point for the light action color. |

Method — [brand assets](https://github.com/mozaldy/2026-adibasa-ios/tree/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Assets.xcassets/BrandColors), [railway constants](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/JourneyScenery.swift#L3), relative luminance using linearized sRGB, lighter luminance plus 0.05 divided by darker luminance plus 0.05. Tints are estimates composited in sRGB over the named surface. Values for flat fills do not certify gradients, adaptive glass or pressed states. Inspect rendered samples at the weakest point. The [disabled check button](evidence/disabled.png) illustrates the pale-on-pale problem. Disabled controls are a separate usability check. I could not isolate the reported dark-green-on-gray pair with certainty, so include it in the state sweep.

Adopt the [Apple accessibility guidance](https://developer.apple.com/design/human-interface-guidelines/accessibility). Use project gates of **4.5:1 for ordinary text**, **3:1 for qualifying large text and meaningful control graphics**, and a second cue for every state conveyed by color. Check Increase Contrast, Reduce Transparency and glass over both the palest beach and the darkest forest.

### 02 · P1 · Resolve the two button systems · H4, H8

[Apple’s materials guidance](https://developer.apple.com/design/human-interface-guidelines/materials) places Liquid Glass in the floating navigation and control layer. [Apple’s button guidance](https://developer.apple.com/design/human-interface-guidelines/buttons) ties prominence to the likely next action. **Position determines material. Importance determines prominence.** Size alone tells us neither.

| Role | SwiftUI direction | Adibasa example |
| --- | --- | --- |
| Navigation and floating tools | Native toolbar and tab bar. Use regular glass for a custom floating control. Avoid an extra stroke or second pane of glass. | Persona menu, Back, map controls, composer |
| One floating primary action | Use `.buttonStyle(.glassProminent)` with the shared action tint when a standalone button floats over scrolling content. Let iOS handle interaction and label rendering. | Detached lesson action above the safe area |
| Primary action inside content | Use `.borderedProminent` with the shared tint and large control size. Check the rendered label in both modes. | Download within setup, or Start within the lesson ticket |
| Secondary, destructive, choice | Use bordered or plain alternatives, system destructive roles and an explicit selection indicator on answers. | Pause, remove download, answer tiles, filters |

Remove the custom gradient, glow and manual press animation from [GlassComponents](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/DesignSystem/GlassComponents.swift). Replace the independent [ticket button](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/LessonSelectionView.swift#L185) at the same time. Keep feedback color on feedback. **Lanjut** and **Lihat hasil** always advance, even after a mistake. Give them the same action color. For a glass trial, detach **Periksa jawaban** from the content first and compare its legibility over a scrolling answer list.

**Proposed adaptive tokens** · Keep the warm paper, borrow the railway green, and use character and landscape colors for illustration. These color choices are design proposals for testing.

| Role | Light | Dark |
| --- | --- | --- |
| Canvas | `#F2E3C6` | `#1A1510` |
| Reading surface | `#FEF8F4` | `#261F18` |
| Primary ink | `#462F00` | `#F3E4CB` |
| Secondary ink | `#705B4A` | `#CDBEAE` |
| Action | `#1B694A` | `#85D9AD` |
| On-action ink for custom opaque fills | `#FFFFFF` | `#10372B` |

Those opaque action pairs calculate to 6.63:1 and 7.81:1. Secondary ink on the canvas calculates to 5.05:1 and 9.99:1. Keep success and error as separate semantic roles with text and symbols. Test every custom chip, bubble and button against its actual background.

### 03 · P0 · The text people need most stays small · H4, H6, H7

Compare [the normal lesson](evidence/wrong.png) with [maximum text size](evidence/wrong-ax.png). The close icon, radio circles and counter grow dramatically. The question, answers, correction and main action barely change. In [Ngobrol](evidence/ngobrol-ax.png) the setup explanation truncates. [Theme helpers](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/DesignSystem/AdibasaTheme.swift#L32) use fixed sizes. The [unit sign](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/UnitSelectionView.swift#L160) and [ticket](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/LessonSelectionView.swift#L215) cap scaling.

- Adopt [Dynamic Type](https://developer.apple.com/design/human-interface-guidelines/typography). Use New York through a system serif title style for headwords and lesson questions. Use SF Pro body for definitions, answers and chat, headline for actions and subheadline for supporting text. Keep captions for optional context.
- Use 16 pt screen margins, 8 pt between closely related elements and 16–24 pt between groups. Left-align reading material. Center short celebrations and character art. Let long labels wrap. Give every frequent action at least a 44 × 44 pt hit region. Test actual hit regions, since a small glyph can sit inside a larger button.
- At accessibility sizes, stack buttons, wrap chips, move feedback into the scrollable area and offer a vertical list of stops with the same progression as the map. Keep the current lesson action reachable. Remove the size caps once the layout can reflow.
- Prioritize Close, the pencil, bookmarks, Send, Stop, download details and small chip controls. The accessibility snapshots included “Edit” for download settings, repeated “Bookmark” and “Close” in an Indonesian interface. Expose purpose, object and state in Indonesian. Group decorative symbols with their labels. Verify on a device set to Indonesian.

## Belajar

| [Map](evidence/belajar-dark.png) | [Lesson ticket](evidence/ticket-dark.png) | [Exercise](evidence/question-dark.png) |
| --- | --- | --- |
| ![The scenic railway in Dark Mode](evidence/belajar-dark.png) | ![Bright paper ticket with a green replay button](evidence/ticket-dark.png) | ![Dark exercise with a different header, colors and type](evidence/question-dark.png) |

**04 · P0 · Make the answer and the score agree.** H1, H4, H5, H9 · [Selection and feedback](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/ChallengeRunnerView.swift#L130) · [Matching score](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/ChallengeRunnerView.swift#L293) · [Apple feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)

I replayed *Ayo Ndelok Ombak*, made two wrong pairs, then finished matching. The app said [“Bener, Rek!”](evidence/matched.png). Above one mistake the code withholds credit. In the next question, the [wrong option kept a green check](evidence/wrong.png) and the correct answer got only a thin green outline. The progress bar still read 50% after answering question 2 of 2.

1. Before grading, show a radio dot for selection. After grading, mark the wrong choice with an × and **Jawabanmu**, and the right one with a check and **Jawaban benar**. Explain the key word, for example **“Melu” berarti ikut.** Announce the result once. Preserve visible feedback until the learner advances.
2. On a mismatch, identify the attempted pair and say **Belum cocok. Coba lagi.** Keep matched words legible with checks. Count a completed matching set as completed, then show retries separately. If accuracy must affect stars, explain the rule before play and show the deduction. Test zero, one and two misses.
3. Use one source for the score, feedback, stars and summary. Advance progress when the answer is resolved. Announce **Soal 2 dari 2** and reach 100% before leaving the final question. Keep best-star protection on replay.
4. [Completion](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/ChallengeRunnerView.swift#L403) records every target word, including missed answers. Rename that set **Kata yang dilatih**. Offer **Ulangi yang belum tepat** for missed items. Never imply mastery based on exposure alone.

**05 · P1 · Protect unfinished work.** H3, H5, H9 · [Close and progress](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/ChallengeRunnerView.swift#L71) · [Ordering](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/ChallengeRunnerView.swift#L352)

Close immediately discards the attempt. Exit freely before the first interaction. After work begins, save a checkpoint or offer **Lanjut belajar** and **Keluar tanpa menyimpan**. Ordering enables checking after one word. If a fixed number is required, show **2 dari 4 kata** and wait for the expected answer length, including banks with distractors. Explain how to remove a word by tapping it. A learner must be able to correct a selection before grading.

**06 · P1 · Separate the train’s position from saved progress.** H1, H4, H6, H7 · [Map](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/UnitSelectionView.swift#L128) · [Ticket](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/LessonSelectionView.swift#L167) · [Results](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/LevelCompleteView.swift#L84)

Scrolling changes the highlighted station. A learner can mistake browsing for progress. Keep the moving train, mark the actual next stop with a persistent **Lanjut di sini**, and keep a direct jump to it. A finished course needs **Semua unit selesai** and **Pilih pelajaran untuk diulang**. A locked stop should point directly to the first unmet prerequisite.

The result action always promises a return to the map. [Dismissal](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/LessonSelectionView.swift#L221) can instead select the next lesson or stay in the unit. Use **Pelajaran berikutnya**, **Kembali ke unit** or **Kembali ke peta** according to the destination. Test first completion, unit completion and replay.

**07 · P1 · Keep the scenery and unify the controls.** H4, H8 · [Map header](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/BelajarTabView.swift#L50) · [Passport](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/JourneyPassport.swift#L13)

Let the railway own the landscape. Give its navigation, title, ticket, passport and exercise the same adaptive type and actions as the rest of Adibasa. Darken the illustrated environment for Dark Mode, with the same terrain landmarks. Replace the fixed white passport tiles with adaptive surfaces. Retain the train, station names and stamp shapes. Put the book icon in context with **Paspor** because the same symbol leads to Kamus in the tab bar. Preserve animation pause and the current reduced-motion handling. Extend it to [Rive autoplay](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/Rive/RiveCharacterView.swift#L93), [mascots](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/Rive/RiveMascotView.swift#L29) and [confetti](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Belajar/LevelCompleteView.swift#L89). Use a static pose and earned stars under [Reduce Motion](https://developer.apple.com/design/human-interface-guidelines/motion).

## Ngobrol

**08 · P1 · Offer a useful action before the download.** H1, H2, H5, H8 · [Launch state](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/App/AppState.swift#L16) · [Setup card](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Ngobrol/ModelSetupCard.swift#L22) · [Composer guard](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Ngobrol/ChatSessionView.swift#L394)

On the [opening screen](evidence/ngobrol.png), Wulan’s name appears three times, the file size twice and the first suggested prompt is below the fold. Download, settings, four personas and an editable composer all compete. The first tap can lead straight into setup. Give the learner a choice that does something immediately.

```text
Belajar · new guest                   Ngobrol · before download
Basa Jawa Arekan           Paspor     Wulan                     Ganti
                                      [Wulan waves]
[Railway and first station]           “Piye kabare, Rek?”
                                      Apa kabar, teman?
Unit 1  ·  Sapaan & Kabar
3 tantangan                           Unduh sekali untuk ngobrol
                                      tanpa internet.
[ Mulai pelajaran ]                   [ Unduh untuk ngobrol · 1,38 GB ]
                                      Coba pelajaran dulu
```

Use a clearly labeled, bundled example for the greeting. Keep Ngobrol one tap away. If chat remains the launch tab, use the right-hand layout as the first screen. After installation, replace setup with two short starters and a working composer. Keep only the title picker for changing friends. Move age, biography and interests into it. Never start the large download automatically.

**Be candid about the characters.** The [persona prompt](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/Models/ArekanPersona.swift#L96) explicitly instructs named characters never to acknowledge being AI. The app already mentions AI in setup. Keep that context available in the picker and chat after setup, for example **Wulan · Teman latihan AI**. Remove the denial instruction and let Wulan answer a direct identity question truthfully in her own voice. Check that all four characters respond consistently to **Kamu orang asli atau AI?**

**09 · P1 · Give download states one owner.** H1, H3, H9, H10 · [Manager UI](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Profil/ModelManagerView.swift#L16) · [Download logic](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/AI/ModelManager.swift#L110) · [Size and storage](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/AI/ModelSpec.swift#L4)

Share one state presentation across chat and settings. Today opening details refreshes status and can clear a failure. A generic retry cannot fix low storage. Pause can return to the uninstalled state when resume data is unavailable. The [current settings screen](evidence/setup.png) devotes a full section to diagnostics.

| State | What the learner sees and can do |
| --- | --- |
| Not installed | Explain the benefit and localized size once. Suggest Wi-Fi. Offer a lesson without downloading. |
| In progress or paused | Show progress and **Jeda** or **Lanjutkan**. Separate **Batalkan unduhan**. Confirm before discarding substantial progress. Report if restarting is necessary. |
| Checking | **Menyiapkan obrolan…** Show real progress when available. No second download action. |
| Insufficient storage | **Kosongkan {selisih} lagi agar unduhan bisa dimulai.** Offer **Periksa lagi**. Calculate the shortfall from required free space, including headroom, minus available space. |
| Connection lost | **Unduhan terhenti. Periksa koneksi internet.** Offer **Lanjutkan** only if resumable, otherwise **Unduh ulang**. Preserve state on navigation. |
| Ready or removed | Show the composer when ready. Put **Hapus unduhan** in settings with the space recovered and an explanation that chat will need another download. Verify removal before claiming success. |

**10 · P1 · Protect drafts and reading position.** H3, H5, H7, H9 · [Draft handoff](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Ngobrol/ChatSessionView.swift#L163) · [Streaming](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Ngobrol/ChatSessionView.swift#L146)

- I tapped **Latih di Ngobrol** without a download. The [keyboard opened with Send enabled](evidence/practice.png). Sending would invoke an error banner and a setup sheet. Present setup once, keep the word visible, offer an example from Kamus and restore the draft after setup.
- Starters send immediately while word practice fills a draft. Make both create an editable draft. Keep drafts per persona. When a draft exists, offer **Sisipkan kata**, **Ganti draf** or **Batal**. Never silently replace it.
- The latest [188 pt character stage](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Ngobrol/ChatSessionView.swift#L81) stays above the transcript. Collapse it when the keyboard opens, text is large or the learner scrolls back. Follow streaming text only when already near the bottom. Otherwise offer **Ke pesan terbaru**. If a reply fails, show **Coba lagi** beside that turn without duplicating the learner’s message.

**11 · P1 · Explain word lookup at the first opportunity.** H6, H10 · [Chat links](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Ngobrol/ChatSessionView.swift#L585) · [Quick lookup](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Ngobrol/WordLookupSheet.swift#L18)

Each normalized reply word becomes a link. Only likely matches get a faint dotted line. Make known words visibly actionable, show **Ketuk kata bergaris untuk melihat artinya** once and offer **Lihat kosakata** on each reply for a readable list of large targets. Let VoiceOver read the sentence before offering word actions. Label a guessed root **Kemungkinan kata dasar** and preserve the tapped spelling. An unsuccessful lookup should offer related words or a direct Kamus search.

## Kamus

**12 · P0 · Preserve different meanings of the same word.** H2, H6, H9 · [Bundled data](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Resources/Data/kamus_jawa_indo.json) · [Index](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/Services/DictionaryStore.swift#L50) · [Word identity](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/Models/DictionaryEntry.swift#L4)

The file contains **1,888 entries and 1,863 distinct lowercased words**. The index keeps only the first entry per word. Across 24 headwords this drops 25 distinct definitions. *Bakal* keeps “akan” and loses “bahan pakaian”. *Curiga* keeps “keris” and loses “curiga, skeptis”. A learner may find the spelling and still get the wrong meaning for the sentence.

Group senses under one headword. Keep each sense’s register, part of speech and example together. Search across all definitions. Preserve existing word bookmarks and let practice use the selected meaning. Test direct search, Indonesian search, quick lookup and saved words against *bakal*, *curiga* and the three senses of *bong*. Require a lossless round trip across all 1,888 entries. Have a language editor review the current assumption that every unmarked register is Ngoko.

**13 · P1 · Make finding and saving words faster.** H4, H6, H7, H9 · [Filters and empty states](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Kamus/KamusTabView.swift#L29) · [Row actions](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Kamus/KamusTabView.swift#L168) · [Search guidance](https://developer.apple.com/design/human-interface-guidelines/search-fields)

The seventh filter, **Tersimpan**, starts out of view. Every entry has a card and a badge, and a bookmark button is nested inside the detail button. Use a visible **Semua / Tersimpan** choice, a **Filter** menu for register and part of speech, and a removable label for any applied filter. Keep native search. Compress the daily word to a headword, meaning and optional example. Move the loud chat action to details. Use a compact list with sibling detail and bookmark buttons.

Test “Simpan kata mangan” and “Hapus mangan dari simpanan” as distinct actions. The icon must change without opening details. For a filtered miss, say **Tidak ada hasil untuk “mangan” di Tersimpan** and offer **Cari di semua kata**. Reserve **Belum ada kata tersimpan** for an actually empty collection. Distinguish a dictionary load failure from zero matches.

## Profil, notes and account

**14 · P0 · Give people control of their account.** H3, H5, H9 · [Profil](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Profil/ProfilTabView.swift#L269) · [Deletion code](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/App/AppState.swift#L171) · [Apple HIG](https://developer.apple.com/design/human-interface-guidelines/managing-accounts) · [App Review 5.1.1(v)](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion)

The app offers registration. Signed-in users can sync and sign out, but I found no interface to initiate deletion. Apple requires an in-app way to start account deletion for apps like this one. Treat this as a release risk. The existing helper ignores a failed cloud document deletion and attempts to remove the login anyway. It can also remove the document before a required reauthentication fails.

Provide **Profil → Akun → Hapus akun**. Explain what goes away, what stays on this iPhone and when deletion finishes. Keep **Keluar** separate. Verify identity before irreversible work. Coordinate cloud cleanup, Sign in with Apple token revocation when applicable and account deletion with recoverable steps. Test cancellation, expired credentials, partial failure, retry and completion. Never connect the existing helper directly to a new button without fixing its failure handling.

**15 · P0 · Make backup state truthful.** H1, H5, H9 · [Sync](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/App/AppState.swift#L143) · [Account sheet](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Profil/AccountAuthSheet.swift#L148) · [Guest data](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/Services/LocalProgressStore.swift#L69)

Profil promises automatic backup. Sync errors are stored but never shown there, and some write errors are discarded. Track pending and failed changes. Show **Tersimpan di iPhone**, **Menyinkronkan…**, **Terakhir disinkronkan {waktu}** or **Belum tersinkron. Coba lagi** from confirmed outcomes. Distinguish signing in from finishing a backup. Test interrupted sync, sign-out failure and switching accounts on a shared phone. The current guest flow retains progress and later merges it with a signed-in account. Explain that choice before importing progress into a different account.

**16 · P0 · Guard deletion of personal notes.** H2, H3, H5 · [Notes](evidence/notes.png) · [Clear all](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Ngobrol/UserMemorySheet.swift#L104) · [Chat history](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Ngobrol/NgobrolTabView.swift#L85)

Clearing every fact takes one tap. Resetting one chat gets a warning but starts under **Mulai Obrolan Baru**. Use **Hapus semua catatan?** with an item count and cancel. Offer Undo for one removal, allow edits and say when a note is already saved. Name the history action **Hapus riwayat dengan Wulan** and explain that shared notes remain. Test that clearing either collection leaves the other intact.

**17 · P1 · Make the profile easier to edit.** H3, H4, H8 · [Profile capture](evidence/profil-dark.png) · [Mascot shortcuts](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Profil/ProfilTabView.swift#L146) · [Wardrobe](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Profil/MascotDressUpSheet.swift#L64)

The avatar, **Ganti Baju** and **Ganti Karakter & Baju** all open the studio. The nearby mascot row commits immediately, while the studio requires saving. Use one visible **Ubah karakter** entry with the avatar as an equivalent shortcut. Move selection into the studio. Put **Batal** and **Simpan** in the toolbar, **Acak** near the preview, and offer Undo for randomization. Announce selected character, item and color by name. Collapse four large counters into a progress summary linked to Paspor. Put account, chat downloads and lesson sound in a grouped settings list.

**18 · P1 · Give sign-in and preferences predictable behavior.** H1, H4, H9, H10 · [Credentials](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Features/Profil/AccountAuthSheet.swift#L65) · [Sound](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/Core/Services/SoundManager.swift#L8)

Show persistent field labels and registration requirements before entry. The current form silently disables submission when the password has fewer than six characters and hides **Lupa sandi?** until an email is entered. Keep recovery visible, explain what to enter and translate service failures into specific next steps. Treat a canceled Apple sheet as cancellation. Persist the lesson sound setting, which currently defaults back to on when the service is recreated.

## Voice and copy

**Proposed audience** — Indonesian-speaking beginners learning Ngoko Arekan. Use clear Indonesian for controls, errors, privacy and instructions. Let the characters, examples and encouragement speak Arekan. Pair unfamiliar phrases with an Indonesian meaning when the learner needs it to proceed. Validate the voice with beginners and a Surabaya or Sidoarjo speaker. Follow [Apple’s writing guidance](https://developer.apple.com/design/human-interface-guidelines/writing).

| Current wording | Proposed treatment |
| --- | --- |
| Memori Lokal ing Perangkat | **Tentang kamu** · “Semua teman ngobrol bisa menggunakan catatan ini. Catatan tersimpan di iPhone ini.” |
| Tambah Fakta Anyar | **Tambah catatan** · “Aku suka rawon.” |
| Memori Perangkat, Kesiapan Perangkat, Bebaskan RAM | Remove from the learner interface. The app already [unloads automatically](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasa/App/AppState.swift#L181). Mention a delay only when one occurs. |
| 100% privat | **Obrolan diproses di iPhone ini.** Describe optional progress backup separately. |
| Asisten AI Offline, Terpasang Lokal | **Ngobrol tanpa internet** · “Siap digunakan.” Disclose that partners are AI characters in the introduction. |
| Reset Default, Ingatan Percakapan | **Kembalikan pengaturan awal**. Keep reply length as **Singkat / Sedang / Panjang**. Hide context-window controls unless a learner need is established. |
| Pilih arti sing paling trep ing basa Indonesia | **Pilih arti yang paling tepat.** Keep the actual question in Arekan. |
| Bener, Rek! / Kurang pas | Keep **Bener, Rek!** for credited answers. Use **Belum tepat** with a specific correction. |
| Streak Harian, Mode Tamu (Lokal) | **Hari belajar berturut-turut**, **Tamu**. Explain where progress is saved in the account row. |
| Gagal memindahkan file model… | **Unduhan belum tersimpan. Periksa ruang kosong lalu coba lagi.** Use this only for storage failures. |

## Heuristic coverage

Each row applies one of [Jakob Nielsen’s ten heuristics](https://www.nngroup.com/articles/ten-usability-heuristics/) to a testable Adibasa task. Numbers point to the findings above.

| Principle | Check |
| --- | --- |
| H1 · Visibility of system status | Can someone distinguish an answered question, a pending download and a confirmed backup? 04, 09, 15 |
| H2 · Match with the real world | Can a beginner understand notes, word meanings and setup without knowing device terminology? 08, 12, 16 |
| H3 · User control and freedom | Can they back out, undo a removal, preserve a draft and leave the service? 05, 10, 14, 16, 17 |
| H4 · Consistency and standards | Does the same action retain its meaning across map, exercise, sheet and profile? 01–04, 07, 17 |
| H5 · Error prevention | Can they avoid accidental submission, loss of work and unintended data changes? 04, 05, 10, 14–16 |
| H6 · Recognition over recall | Can they see the next stop, the saved collection and how to look up a word? 06, 11, 13 |
| H7 · Flexibility and efficiency | Can they resume, jump to progress and save a word in one tap? 03, 06, 10, 13 |
| H8 · Aesthetic and minimalist design | Can they identify one useful next action without scanning repeated cards? 02, 07, 08, 17 |
| H9 · Error recognition and recovery | Does each failure explain the problem, preserve work and offer a viable next step? 04, 09, 10, 13–15, 18 |
| H10 · Help and documentation | Is brief help available exactly when needed for downloads, lookups and passwords? 09, 11, 18 |

## Release checks

- [ ] **Visual QA** — Capture the four tabs, both lesson maps, all question types, feedback, completion, account, notes and download states on a compact iPhone and a large iPhone. Repeat critical flows in both appearances, at default and maximum Dynamic Type, with Bold Text, Increase Contrast and Reduce Transparency. Inspect normal, selected, pressed, disabled, loading and error states.
- [ ] **Assistive technology** — Use Accessibility Inspector and real VoiceOver traversal. Check control names, focus after sheets, selected states, answer announcements, progress and word lookup. Verify minimum hit regions and spacing. Repeat muted, without color cues and with Reduce Motion. Confirm a visible, usable path with the keyboard open.
- [ ] **Regression tests** — Extend the [launch-only UI tests](https://github.com/mozaldy/2026-adibasa-ios/blob/678cfe5d7c4f409e0a3dbab37590bd71a8f920a2/adibasaUITests/adibasaUITests.swift) with deterministic guest, downloaded, paused, failed and signed-in fixtures. Add unit tests for scoring, multiple senses, draft preservation, paused downloads and failed sync. Use isolated test accounts for deletion and reauthentication.
- [ ] **Learning study** — Start with five Indonesian-speaking beginners. Compare the two launch proposals with order balanced across participants. Ask them to start without downloading, explain a wrong answer, find both meanings of *bakal*, save a word, return to it, and explain what deleting a download does. Observe first taps, hesitation, unassisted completion and whether their explanation matches the actual outcome.
- [ ] **Decision rule** — Treat any lost draft, false success, destructive surprise or inaccessible primary path as a blocker. Aim for at least four of five participants completing each core task unaided. This proposed target is for the first usability study. Choose the launch default using observed task success and how readily people discover Ngobrol.
