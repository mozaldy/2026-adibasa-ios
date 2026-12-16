# One learning journey for Belajar, Kamus and Ngobrol

**Start with what a beginner should be able to do.** For the first stop, the learner can greet a friend, answer and ask the question back. Every part of the app should help the learner do that again tomorrow with less help.

The working assumption is an Indonesian-speaking beginner learning everyday Surabaya and Sidoarjo Ngoko Arekan. Treat polite expressions and differences in register explicitly. Have local speakers and a language teacher review the examples, spelling variants and feedback before release.

## Unit progression and characters

**Proposed rule** — Finish a unit by mastering every required word and expression in its catalog. Each unit draws from one shared dictionary. A sense belongs to the learner across lessons, characters and devices. A second character can bring back a familiar sense without making the learner earn it twice.

[Try the last word of Unit 1](unit.html). This self-contained design prototype starts with 14 of 15 targets mastered. Interpret Wulan’s answer, then respond to Bima at the warung. Try the example or look in Kamus during a check to see the recovery path. The demo resets on reload and uses a small set of example replies. It illustrates the proposed flow, with no connection to app progress or the model.

### What earns the next unit

| Evidence for one required sense | Example with *durung* | Effect |
| --- | --- | --- |
| Introduced | See *durung* with its meaning in a lesson | Add to Kamus → Dipelajari |
| Understood | When Wulan replies *Durung* to *Wis mangan?*, identify that she has yet to eat | Save independent comprehension |
| Used independently | In a different exchange Bima asks *Wis ngombe?* Answer *Durung* or a reviewed equivalent from memory | Save independent production. Both checks together earn **Dikuasai** |
| Recalled later | In a later unit respond to a fresh prompt without assistance | Adjust the review schedule. Preserve earned access |

Count the first unassisted response to each distinct authored task. Require different contexts for the two checks, with another activity in between. Prefer to collect this evidence naturally across lessons. A correct response after a hint, target lookup or revealed answer is useful practice. Offer a different prompt after a short intervening activity. Keep evidence already earned. Avoid showing the target in the title, composer or suggestions during recall. A learner who struggles can revisit the worked example and retry just that item immediately within the session.

The final stop fills gaps. If all required senses already have both checks, celebrate and open the next unit without another exam. For a learner at **14 dari 15 dikuasai**, show exactly which item needs work and offer **Latih 1 kata lagi**. Keep the next unit preview visible with a reason for the lock. Never require a waiting period, a perfect streak, a model download or a conversation with AI. Offer equivalent offline checks in Belajar. Bonus words, names, optional explanations and a learner’s own discoveries stay outside the denominator. Every required item needs a workable independent check, including an accessible input path and a way to flag valid unrecognized answers.

### Who accompanies the learner

The [map cast](../../adibasa/Features/Belajar/JourneyCharacter.swift) currently follows the landscape. Give each unit a named guide stored by persona ID. Scenery can change without changing the teacher. Let the next guide visit near the end of the previous unit. Introduce the guest using only material the learner has already met.

| Proposed stop | Guide | Purpose |
| --- | --- | --- |
| 1 · Ketemu Kanca | Wulan · `char_wulan` | Model short everyday exchanges. Bima visits for the last conversation. |
| 2 · Anggota Kulawarga | Bima · `char_bima` | Introduce his family. Reuse greetings and questions about eating before adding new family terms. |
| 3 · Nang Warung Kopi | Cak Rudi · `char_hendra_k` | Build on the first simple order with choices and clarifications at his warung. |

Reuse guides later. Keep the learner’s chosen free-chat persona, draft and history intact. Guided practice opens with the unit partner in its own temporary conversation. Every character shares the same learner vocabulary, even when someone chooses a different conversation partner.

### One decision across all entry points

1. Publish a stable unit ID, revision, guide ID, optional guest ID, ordered required sense IDs, supporting sense IDs and reviewed activities. Use a permanent section and unit key. [Course assembly](../../adibasa/Core/Models/LearningCourse.swift) currently qualifies a unit ID only when duplicates exist, so its display key can change when content is added.
2. Compute remaining items as the required senses missing either independent check. Count each sense once, across all eligible activities. Reject missing, empty and unreachable catalogs at publication. A lesson star is still a lesson reward. Derive the next unit, map, accessible list, passport, deep links and next-lesson navigation from one shared access decision.
3. Save unit completion with its catalog revision. Preserve units already available to returning learners through their furthest reached unit. Merge completed units and evidence by stable IDs across devices. Never fabricate mastery from old lesson completions. Offer added material as review for graduates. During a rollout keep legacy navigation for courses without a complete compatible catalog.
4. Exercise the same cases offline and after sync. Verify that a duplicate event, hinted response, free-chat message or repeated comprehension question cannot open the next unit. Verify that the last independent check opens it from either Belajar or guided Ngobrol, even after a restart. Confirm a later miss or content update cannot close it again.

## Baseline before the café lesson

The original audit covered the **bundled starter** and the working copy of Kamus, including the eight definitions added in the preceding change. The [course loader](../../adibasa/Core/Services/FirestoreService.swift) can replace the starter with Firestore content. The live course was not inspected. Run the same checks on a versioned export before publishing a course.

- [Six lessons](../../adibasa/Core/Models/CurriculumModels.swift) declare 13 challenges and 13 unique targets. Each appears once as an explicit target. All six lessons declare zero review challenges. Words can reappear incidentally.
- In lesson one a greeting leads to a matching task about thanks, eating and drinking, then to arranging a sentence about going home. Each question is answerable on its own. Together they never ask the learner to finish a greeting exchange.
- [ChallengeRunnerView](../../adibasa/Features/Belajar/ChallengeRunnerView.swift) saves one optional string per challenge at completion, including after errors. The first matching set practices four pairs and records only *matur nuwun*. Even a perfect replay adds no evidence about which word was remembered unaided.
- All 13 original targets had dictionary entries. Six other matching labels have no exact match, including *apik* and *ngombe*. Two of the six are slash-separated alternatives. [Kamus](../../adibasa/Core/Models/DictionaryEntry.swift) keys entries by spelling, so two senses of *bakal* share one progress key. [Chat lookup](../../adibasa/Features/Ngobrol/ChatSessionView.swift) tokenizes individual words, so a tap inside *matur nuwun* can lead to a different meaning.
- [Practice](../../adibasa/App/AppState.swift) prepares an editable sentence. [The model](../../adibasa/Core/AI/AdibasaLMEngine.swift) receives the persona, user facts and recent messages. It lacks the lesson goal, approved variants, learner level and the next turn the learner should attempt. A lookup, a bookmark and a correct answer need distinct meanings.

## What the first lesson could feel like

| Step | What the learner sees or does | What the app records |
| --- | --- | --- |
| 1 · Meet Wulan | Wulan says **Piye kabare?** with **Apa kabar?** underneath. Tap the whole phrase for its meaning. | Exposure only. No score. |
| 2 · See the exchange | A friend answers **Apik. Awakmu?** with **Baik. Kamu?** underneath. Show who is talking. | Three useful chunks introduced in context. |
| 3 · Recognize | Wulan asks the question again. Pick a reply that says you are well. Use plausible alternatives from material already introduced, with meanings available as hints. | Recognition for the reply. Keep the first attempt and whether a hint was used. |
| 4 · Recall | Show **Tanyakan kabar Wulan.** Hide the model sentence. Accept reviewed alternatives, allow a hint and give another attempt after a miss. | Independent production or supported practice, recorded separately. |
| 5 · Use it | Wulan greets the learner. Ask them to answer and ask back. **Coba di Ngobrol** opens an optional two-turn practice. The same exchange works offline with authored lines. | A valid reply and a return question are separate achievements. A typed draft earns no credit. |
| 6 · Return | Tomorrow, Bima starts the exchange in a new setting, without the translation. Later the learner initiates it. | Delayed recall and transfer to another speaker. |

**Kamus after lesson one** shows the phrases under the lesson title with Indonesian meanings. A learner can reopen the exchange, reveal help or retry the exact goal. The app can say **Perlu diulang** after a miss and **Bisa tanpa bantuan** after an independent success. Retain **Dipelajari** for the collection. Show a small set due for review above the lesson groups. Keep **Semua kata** available and bookmarks independent.

## Lessons as short scenes

Give the learner a reason to remember the exchange. In the café, the setting suggests the topic, the glass shows what happened and Wulan’s smile conveys warmth. Each cue has a different job. A learner should be able to see a smile alongside either answer.

| Moment | What happens | Learning purpose |
| --- | --- | --- |
| First encounter | Wulan looks at the drink, leans toward the straw, takes a sip, then smiles and answers *Wis.* | Pair an action with “sudah”. Keep *Wis ngombe?* visible. |
| Contrast | A fresh drink arrives. Wulan looks at it and smiles, leaving it untouched. She answers *Durung.* | Keep the speaker, question and mood familiar. Change what has happened and the word that describes it. |
| Independent use | Bima asks *Wis ngombe?* without the glass. Give the learner an intention in Indonesian and an empty answer field. | Check whether the learner can produce the intended answer without copying the scene. |
| Return | A later conversation uses *Wis mangan?* in a different place. | Check transfer to eating. Vary the order, mood and correct answer in later examples. |

**Scoring.** Both illustrated examples are supported practice. Keep them replayable and ungraded for mastery. A visual hint that reveals the answer has the same effect as a translation. A generic location can remain during an independent task. Require a separate comprehension check with no revealing cue. In Kamus, let learners replay the scene from *wis*, *durung* or *ngombe*. In Ngobrol, bring back the situation with a different speaker. The prototype simulates these interactions locally and saves no results.

### Native café lesson

[Di Kafe bersama Wulan](../../adibasa/Core/Models/CafeLesson.swift) appears after the opening lesson of Unit 1. The app includes this local stop when the published route loads and avoids duplicating its stable ID, `adibasa_cafe_01`. No Firestore content update is required. The starter now contains seven lessons and 16 challenges. All 16 explicit targets have dictionary entries. The earlier diagnostic results below reflect the original 13.

- **Belajar** plays two contrasting scenes and then asks for a typed reply to Bima. The first question includes an Indonesian translation. In the second exchange the drink is untouched. Bima asks without a glass. Use the replay button to revisit the same turn. A response outside the small set of recognized replies prompts another try. Guided examples are available. Lesson stars record quiz results, including supported answers. They do not prove independent mastery.
- **Kamus** includes *wis*, *durung* and *ngombe* on lesson completion. Their definitions also work from **Semua kata** before completing the lesson. Replaying a scene from a word detail earns no credit.
- **Ngobrol** offers **Latihan di kafe** from its menu. **Latih di Ngobrol** on a café word opens a guided exchange. These short sessions work without the model and use separate input and local scoring. They leave lesson results and free-chat history untouched.

**Model check.** In [nine local v3 replies](cafe-meaning-results.jsonl), Wulan supplied the intended gloss for each of *wis*, *durung* and *ngombe* across three seeds. One reply changed the question “Wis ngombe?” into “Sudah mau minum?”, adding an intention absent from the authored exchange. This is why the lesson uses reviewed answer forms and local scoring. These samples use the same Mac runtime, verified model hash, settings and wording as the original meaning checks below. No learner conversation was used.

The [native scene](../../adibasa/Features/Belajar/CafeSceneView.swift) layers [SwiftUI artwork](../../adibasa/Features/Belajar/CafeScenery.swift) with a dedicated [Wulan rig](../../adibasa/Resources/Rive/wulan_cafe.riv). The rig exposes `isSipping` in `ChatStateMachine`. It reaches the straw before the liquid falls, then releases before the smile and reply. Reduce Motion and the map pause setting display still frames and the complete transcript. VoiceOver gets the action as a description. The original chat and map rigs remain independent.

#### Simulator walkthrough

The iPhone 17 Pro captures on iOS 26.2 show [Wulan drinking](screenshots/wulan-sip.png), her [reply after the sip](screenshots/wulan-wis.png), and [the untouched drink](screenshots/wulan-durung.png). In [Bima’s reply exercise](screenshots/bima-keyboard.png), his face, question, keyboard dismissal button and submit action stay visible together while typing.

#### Native regression checks

| Path | Expected behavior |
| --- | --- |
| Belajar → Unit 1 | The greeting unlocks the café. Wulan stands by its pin. A returning learner with a completed later lesson keeps the earned stamp and can revisit the café without losing progress. |
| First exchange → replay | Wulan leans to the straw, the drink level falls and she smiles. Replay resets the drink and keeps the current answer selection. |
| Second exchange | Wulan smiles with an untouched drink. The subtitle reads *Durung.* The first exchange’s translation is gone. |
| Bima → focus the reply field | At default text size, the full face, question, input and keyboard dismissal affordance remain visible together. Dismissing the keyboard preserves the draft. |
| Submit an unfamiliar reply | The learner can edit and try again. No wrong-answer sound or advancement. An example remains available. |
| Kamus → Dipelajari → durung → Latih di Ngobrol | Bima opens a single guided exchange. Closing it preserves the selected partner, free-chat draft and history. This path earns no additional stars. |

The [lesson tests](../../adibasaTests/CafeLessonTests.swift) check the bundled rig, dictionary links, scene decoding and reply variants. The [journey tests](../../adibasaTests/CafeJourneyTests.swift) cover the resident positions, unlocking and older progress records. The [scenery tests](../../adibasaTests/CafeSceneryTests.swift) render the artwork next to a taller character and check the straw tip, table and window at different widths. The keyboard and handoff paths also need a simulator or device walkthrough.

For asset work, use the same local AdibasaLM and OpenRive checkouts as the journey rig builder. Run `python3 Scripts/build-cafe-rig.py` to rebuild and `bun Scripts/verify-cafe-rig.ts` to verify. The app ships the compiled rig. The [earlier web study](cafe.template.html) uses the original Wulan rig with manual joint controls and SVG scenery.

To view the offline study, run `python3 docs/learning/build-cafe.py` and open the printed path. The [builder](build-cafe.py) reads the adjacent OpenRive installation by default. Alternatively pass `--runtime` with a local directory containing the `@rive-app/canvas-advanced` package (tested with 2.50.0). No server or model is needed.

**Pilot question.** Do learners remember the meaning beyond the scene? Compare illustrated and text-only introductions with the same dialogue and practice time. Counterbalance which words get the illustrations. The next day, remove the visual clues and ask a new character to use those words in a different setting. Record unassisted comprehension and production separately. Treat a memory benefit as a hypothesis until that test.

## A proposed opening sequence

| Stop | Real task | New material to review with speakers | Bring back |
| --- | --- | --- | --- |
| 1 | Greet and ask back | *Piye kabare?*, *apik*, *awakmu?* | First encounter |
| 2 | Describe how you feel | *aku*, *kesel*, *luwe* | Reply to the greeting with something more specific |
| 3 | Ask if a friend has eaten | *mangan*, *wis*, *durung* | Use *awakmu* and *luwe* |
| 4 | Offer food or a drink | *ngombe*, *banyu*, *gelem* | Respond differently to *wis* and *durung* |
| 5 | Order at a warung | *pesen*, *siji*, *gak usah legi* | Ask for a drink and clarify a preference |
| 6 | Handle a new conversation | No new targets | Greet Bima, respond to a question, order and correct a misunderstanding |

These are proposed chunks, some missing from Kamus today. Review every necessary supporting word. Teach a phrase as a whole before requiring its individual parts. Keep new words out of graded instructions and distractors unless their meaning is visible. Use Indonesian for instructions. Increase one difficulty at a time, such as removing the translation or switching the speaker.

For an initial experiment, introduce two or three chunks per short lesson and start with one or two due items. Retry an error after an intervening activity. Try later retrieval at 1, 3, 7 and 14 days and adjust based on unaided recall. A miss shortens the interval and opens help. Learners can move between lessons in the current unit while weak items return. The next unit opens once all required items meet the two checks. These intervals and quantities are pilot settings.

The [Council of Europe A1 descriptors](https://www.coe.int/en/web/common-European-framework-reference-languages/table-1-cefr-3.3-common-reference-levels-global-scale) inform the focus on simple, supported exchanges. [Kim and Webb’s meta-analysis](https://doi.org/10.1111/lang.12479) supports spacing practice across sessions. [Research on context, retrieval and feedback](https://doi.org/10.1111/lang.12285) motivates testing recall in new contexts. None establishes an optimal timetable for Adibasa.

## How to connect the three features

### 1. Give each meaning a permanent ID

One editorial catalog should produce Kamus entries, lesson targets, chat practice cards, training examples and a separate evaluation set. Give each word sense or complete expression an immutable ID. Keep the spelling, reviewed variants, Indonesian gloss, register, allowed contexts, examples, prerequisites and revision in the record. Distinguish the two senses of *bakal*. Treat *omahku* as a form of *omah* with a possessive meaning. Let *matur nuwun* win over the shorter *matur* in phrase lookup. Ask speakers to adjudicate forms such as *pedhes* and *pedes* before accepting them interchangeably.

Illustrative record for a new phrase, subject to editorial review

```json
{
  "id": "ar.greeting.ask_wellbeing",
  "revision": 1,
  "form": "Piye kabare?",
  "glossIndonesian": "Apa kabar?",
  "register": "ngoko",
  "context": "Greeting a friend",
  "exampleReply": "Apik. Awakmu?",
  "requires": [],
  "practice": {
    "starter": "Piye kabare?",
    "expectedIntents": ["answer_wellbeing", "ask_back"],
    "hint": "Katakan kabarmu, lalu tanyakan kabarnya.",
    "fallback": "Apik!"
  }
}
```

For the first lesson, keep the fallback within the phrases already taught. Never test a bonus phrase before it has been taught.

### 2. Author challenges against those IDs

- Extend the [lesson schema](../../adibasa/Core/Models/CurriculumModels.swift) and the authoring tool together. Assign a goal to each lesson and a list of assessed IDs, supporting IDs and skill to each activity. Give each matching pair its own ID. In a sentence, annotate the assessed span and the acceptable forms. Pull translations, examples and hints from the approved sense.
- Validate both Firestore exports and the bundled course before release. Reject missing senses, unintroduced graded prerequisites, contradictory translations, ambiguous correct choices, missing review opportunities and practice cards with no offline path. A new course version must reference a compatible vocabulary release. Keep the last complete compatible course when an update is incomplete.
- Preserve existing lesson IDs and accept legacy `word_to_learn` during migration. Map an exact unambiguous old word to an introduced item. Retain ambiguous or unmatched history for later resolution. Keep previous stars, streaks, bookmarks and the learned list.

### 3. Remember performance per item

Track exposure, aided success, independent comprehension and independent production separately. Store an event ID, item ID, activity ID, skill, first-attempt outcome, hints, retries, timestamp and content revision. Sync idempotently and derive a next review date. Keep raw private chats out of the learning record and training pipeline.

- Finishing a lesson still adds taught targets to **Dipelajari**. A learner who missed all the questions gets review help. Lesson completion alone cannot prove recall.
- For matching, preserve which pair caused trouble even after a retry earns the star. For ordering, log supported production. Guessing from visible options and producing an answer from memory should schedule different next steps.
- A bookmark or tap for a definition records no mastery. For an open-ended answer outside the reviewed alternatives, offer a guided retry without penalizing the learner. Confirm progress through a subsequent short, checkable task.

### 4. Give Ngobrol a specific role

Pass a structured practice request alongside any editable draft, bound to the character and the selected sense. Offer **Latih percakapan** after a lesson and on an entry in Kamus. Show one small goal, one partner line, a hint and a clear exit to normal chat. Preserve existing drafts. The learner should get the speaking turn.

For each turn, resolve the unit and revision, partner, scenario, target sense, evidence still needed, previously mastered senses and phrases introduced so far. Exclude unseen material in later lessons of the same unit. For a scored turn, render a reviewed prompt, hide the answer, and use the same local evaluator as Belajar. An unexpected reply can be valid. Offer another reviewed check without recording a mistake if uncertain. In free chat, use this vocabulary as a preference for simpler replies and offer explanations for unfamiliar words. Allow topic changes. The model never awards or removes mastery.

Start with a reviewed line. Inject only the current goal, target sense, known phrases, context and allowed next moves into the prompt. Reserve space for these when trimming history. Prefer authored responses for first encounters, definitions, grammar explanations and scored feedback. Use generation for optional variation after a situation passes evaluation. If a response is off-topic, too long, contradictory or cannot be verified, use the approved line. A word-count or spelling check cannot establish semantic correctness. Keep free chat available independently.

### 5. Train and test from the same catalog, with separate examples

The [app model specification](../../adibasa/Core/AI/ModelSpec.swift) selects v3. The adjacent AdibasaLM v4.2 dataset contains 1,568 training rows labeled `arekan_lexical_grounding`. Reuse that work. Its existence alone establishes no level of performance on the phone. Check persona instructions, AI disclosure, emotion tags and template compatibility when changing versions.

- For each target, align training rows to the reviewed sense and communicative goal. Include local variants, realistic beginner errors, negation, clarification and short follow-up turns. Write dedicated examples only where the evidence shows a gap.
- Split by dialogue family and scenario before generating paraphrases. Keep fresh evaluation contexts and speakers outside training. Treat the examples in this folder as development diagnostics once used for tuning. Maintain a separate blind release set.
- For each candidate quantized model, run the exact production prompt, history limits and sampling settings across characters, multiple seeds, empty chat and distracting history. Test recognition without the gloss, production with a goal, response to mistakes and transfer to a new scenario. Include negative controls such as *legi* versus *gak usah legi*. Review meaning, register, teaching load, turn-taking and invented explanations with speakers.
- Publish a support decision per model hash, prompt revision, item and task. A word can be safe for a scripted lesson while open practice needs work. Block generated teaching for any unresolved wrong meaning, false correction or register error. Keep the authored path for untested combinations. Re-run after any model, prompt, dictionary or lesson change.

## Pilot and release decision

1. **Content first.** Create one reviewed six-stop unit, starting with the greeting above. Link every target and supporting phrase, supply offline responses and have a second reviewer complete it as a beginner.
2. **Build a complete path.** Teach a phrase, miss it, recover, find it in Kamus, use it in Ngobrol and retrieve it in the next lesson. Repeat with no model installed. Verify that a wrong first answer never becomes an independent success during sync.
3. **Test learning.** Recruit Indonesian speakers new to Arekan, record prior knowledge, and observe where they need help. Start with five for usability. Ask them to respond to a different speaker one day and one week later without choices. Have a local speaker score meaning, appropriateness and independence. Keep aided attempts and abandoned sessions visible in the results.
4. **Compare with the current path.** Use separate groups or matched item sets to avoid teaching the same answer twice. Primary outcome is the fraction of previously unknown goals completed unaided in a novel exchange after seven days. Also track false corrections, repeated hints and completion. A small usability pilot finds problems. Use a larger comparison to establish a learning benefit before expanding the whole course.

## Local diagnostic results · 16 December 2026

The audit read only the v3 **training** split. It counted the final assistant reply once per row in the three Arekan conversation tasks, excluding system text, repeated history, Indonesian replies and comprehension answers. There were 2,939 such rows. Matching is case-insensitive with whole tokens. Hyphenated forms remain intact. This is narrow surface-form evidence. Absence does not establish inability, and presence does not establish correct usage.

| Starter target | Replies containing this spelling | Starter target | Replies containing this spelling |
| --- | ---: | --- | ---: |
| piye | 88 | matur nuwun | 2 |
| mulih | 49 | esuk | 11 |
| bengi | 215 | adhi | 0 |
| omah | 117 | legi | 7 |
| pedhes | 0 | adem | 104 |
| sepur | 12 | segara | 0 |
| melu | 50 | | |

For example, *pedes* occurs in 66 replies and *isuk* in 190. In the [39 meaning checks](meaning-results.jsonl), Wulan gave *pedhes* as *pedas* on all three seeds despite zero exact training hits. She gave *adhi* as *dia* three times, missed *legi* three times, and labeled *segara* as *pantai* or *tepi pantai* three times. One *segara* response also mentioned *laut*. With *mulih* she gave the right gloss and then invented a word breakdown. A substring score would miss this problem.

In the [78 example requests](practice-results.jsonl), the current draft yielded a median 23 words and the proposed guided draft yielded 12. The latter supplied the definition, an example and an eight-word limit. Only 3 of 39 guided replies both contained the exact target and fit eight words. The current draft had no length instruction. This tests whether a prompt can enforce a proposed beginner constraint. It does not score naturalness or learner benefit.

**Scope.** Wulan, no history, no personal facts, three seeds per prompt (42, 137, 2026), Mac llama-completion build 9870, default app sampling parameters, app Swift prompt formatter, SHA-256 verified v3 IQ4_XS-PLE4 artifact. These are repeated samples of one context per target. They cannot establish reliability across speakers, versions or iPhones. No learner data was used.

**Reproduction.** From the iOS checkout with the adjacent AdibasaLM checkout, run the first command for coverage. The optional second command needs the local GGUF and llama-completion. It writes new files and refuses to overwrite existing results. [The script](audit.py) compiles [the starter exporter](export.swift) and uses the [meaning prompts](meaning-checks.json). Update the copied Kamus draft and sampler settings when the app changes. Outputs can vary across runtimes.

```sh
python3 docs/learning/audit.py
python3 docs/learning/audit.py --meaning /tmp/adibasa-meaning-new.jsonl --probe /tmp/adibasa-practice-new.jsonl
```
