# Curriculum & Vocabulary Mastery Implementation

This document summarizes the curriculum progression, shared vocabulary catalog, mastery engine, Kamus/Ngobrol integration, validation audit, simulator verification, and remaining limitations built on top of the animated café pilot (`2b95512`).

## 1. Coherent 5-Unit Progression & Character Guides

All 5 bundled units have permanent `canonicalId` keys (`sectionId/unitId`), catalog revisions, explicit communicative goals, named character guides stored by persona ID (decoupled from map landscapes), handoff guests who visit near the end of each unit, and explicit core vocabulary catalogs:

| Unit | Canonical Key | Guide → Handoff | Stops | Core Items | Communicative Goal |
| --- | --- | --- | ---: | ---: | --- |
| 1 · Ketemu Kanca | `offline_sec_1/offline_unit_1_1` | Wulan (`char_wulan`) → Bima (`char_bima`) | 6 (incl. `adibasa_cafe_01`) | 15 | Greet friends, talk about feeling tired/hungry, ask about eating/drinking, and order simply at a warung. |
| 2 · Anggota Kulawarga | `offline_sec_1/offline_unit_1_2` | Bima (`char_bima`) → Cak Rudi (`char_hendra_k`) | 3 | 9 | Introduce family, friends, and home; use *Mas*, *Cak*, and *Ning* appropriately. |
| 3 · Nang Warung Kopi | `offline_sec_2/offline_unit_2_1` | Cak Rudi (`char_hendra_k`) → Sinta (`char_sinta`) | 3 | 9 | Order coffee/food at a warung, describe flavors, and thank politely (*matur nuwun*). |
| 4 · Nang Gunung | `offline_sec_3/offline_unit_3_1` | Sinta (`char_sinta`) → Wulan (`char_wulan`) | 3 | 8 | Talk about taking the train to the mountains, times of day, and heading home. |
| 5 · Dolan nang Pantai | `offline_sec_3/offline_unit_3_2` | Wulan (`char_wulan`) → Bima (`char_bima`) | 3 | 6 | Invite friends to the beach, name seaside sights, and respond to invitations. |

- **Totals**: 5 units, 18 lessons, 114 challenges, 47 core vocabulary senses/phrases + 8 supporting senses.
- **Animated café preserved**: `CafeLesson` (`adibasa_cafe_01`) remains Stop 2 of Unit 1 with Wulan's `wulan_cafe.riv` sipping rig (`CafeSceneView`) and Bima's glass-free reply exercise. Illustrated café scenes are marked `hasRevealingVisualCue = true` (supported practice), while Bima's glass-free reply records unaided production.

## 2. Shared Sense IDs, Mastery Tracking, Migration & Sync

- **Single catalog** ([VocabularyCatalog.swift](../../adibasa/Core/Models/VocabularyCatalog.swift)): Immutable sense/phrase IDs (`ar.*`) shared across Belajar lessons, `kamus_jawa_indo.json` (`sense_id`), Kamus UI, and Ngobrol. Multi-word phrases (*Piye kabare?*, *gak usah legi*, *matur nuwun*) win over component words during chat tap-lookup, and homonyms (*bakal* → `ar.aux.bakal_akan` vs `ar.noun.bakal_pakaian`) remain distinct.
- **Separate evidence dimensions** ([VocabularyMastery.swift](../../adibasa/Core/Models/VocabularyMastery.swift), [UserProgress.swift](../../adibasa/Core/Models/UserProgress.swift)):
  - Exposure (zero-score intro cards), supported attempts (matching, ordering, hinted/lookup/visual-cue responses), unaided comprehension, unaided production, and delayed recall are tracked separately per `senseId`.
  - **Dikuasai** requires first-attempt unassisted comprehension AND first-attempt unassisted production in **different contexts** (`comprehensionContext != productionContext`), with no hints, dictionary lookup, or revealing visual cue.
  - Matching cards track per-pair misses (`missedPairSenseIds`) so troubled pairs are flagged for retry even when the lesson awards stars.
  - Spaced review schedules intervals at `1 → 3 → 7 → 14` days; misses reset interval to `1` day and flag `needsRetry` without ever revoking already-earned unit access.
- **One shared unit access decision** ([LearningCourse.swift](../../adibasa/Core/Models/LearningCourse.swift)): `LearningCourse.accessDecision(forUnitAt:progress:)` drives `UnitSelectionView`, `BelajarTabView` (accessible list), `LessonSelectionView`, `JourneyPassport`, and `currentUnit`.
  - New learners must master 100% of a unit's core catalog to unlock the next unit. Locked units show a preview sheet with remaining items and a direct **"Latih X kata lagi"** focused retry action.
  - Returning learners preserve access through their furthest reached unit (and legacy Unit 1 completions) without fabricating mastery.
  - Remote Firestore courses without a mastery catalog preserve legacy navigation; remote courses with a broken/incomplete catalog are rejected by `CurriculumValidator` so the last complete compatible course stays active.
- **Migration & Sync** ([LocalProgressStore.swift](../../adibasa/Core/Services/LocalProgressStore.swift), [FirestoreService.swift](../../adibasa/Core/Services/FirestoreService.swift)):
  - Legacy `learned_words` migrate unambiguous entries to `.introduced` only (never fabricating mastery) and preserve ambiguous/unknown words in `legacyUnresolvedWords`.
  - `ProgressCalculator.recordEvidence` and `ProgressCalculator.merge` deduplicate events by `event.id`, union comprehension/production contexts without downgrading mastery, and persist `completed_units` by canonical unit key + catalog revision.

## 3. Kamus & Ngobrol Integration

- **Kamus** ([KamusTabView.swift](../../adibasa/Features/Kamus/KamusTabView.swift), [WordDetailSheet.swift](../../adibasa/Features/Kamus/WordDetailSheet.swift)): Defaults to `Dipelajari` with mastery status badges (`Dikuasai`, `Coba pakai sendiri`, `Cek pemahaman`, `Perlu diulang`, `Baru dikenalkan`), a **"Perlu diulang"** spaced-review card above lesson groups, per-sense learning history, preserved café scene replay (ungraded), and `Semua kata` as the secondary dictionary.
- **Guided Ngobrol** ([GuidedPracticeSheet.swift](../../adibasa/Features/Ngobrol/GuidedPracticeSheet.swift)): Runs 100% offline with zero model download required, in a temporary session that preserves the user's free-chat partner, draft, and history. Uses the same deterministic whole-utterance evaluator as Belajar, includes an accessible tap-choice path and unrecognized-answer local reporting, and records real mastery evidence (capable of completing the final mastery check to unlock the next unit).
- **Free Chat** ([ArekanPersona.swift](../../adibasa/Core/Models/ArekanPersona.swift), [AdibasaLMEngine.swift](../../adibasa/Core/AI/AdibasaLMEngine.swift)): Injects `LearnerChatContext` (current unit goal, introduced/known vocabulary so far, weak targets) into the system prompt while strictly excluding unseen future vocabulary and forbidding the model from grading or altering mastery.

## 4. Validation & Local Model Audit (`python3 docs/learning/audit.py`)

- **CurriculumValidator**: `0` errors across all 5 units, 18 lessons, 114 challenges, and 47 core senses.
- **Dictionary coverage**: `47/47` core senses linked by `sense_id` in `kamus_jawa_indo.json`; `0` missing dictionary entries; `0` matching labels without exact dictionary entries.
- **Local corpus evidence** (`AdibasaLM` v3 `train.jsonl`, 2,939 Arekan assistant replies, SHA-256 `bdca3e4ad724b824e3a50d10cbc1700e463cc7e3f066c521296cb2118155bf42`; plus v4.2 `arekan_lexical_grounding`, 1,568 rows):
  - **11 core items explicitly flagged `needsNativeReview`** for local Surabaya/Sidoarjo speaker & teacher review prior to release:
    1. `ar.phrase.gak_usah_legi` (*gak usah legi*) — 0 exact hits in v3/v4.2; verify *gak usah legi* vs *ga usah legi-legi*.
    2. `ar.noun.kanca` (*kanca*) — 8 hits in v3 vs 53 for *konco*; review beginner display spelling.
    3. `ar.noun.adhi` (*adhi*) — 0 hits in v3 (previously misglossed by v3 as *dia*); keep authored offline checks.
    4. `ar.noun.ning` (*ning*) — 0 hits in v3 (2 in v4.2); review *Ning* vs *Mbak* usage context.
    5. `ar.adj.cedhak` (*cedhak*) — 8 hits in v3 vs 200 for *cedek*; review primary display spelling.
    6. `ar.adj.legi` (*legi*) — 7 hits in v3 (missed 3/3 in prior v3 meaning probe); keep deterministic local grading.
    7. `ar.adj.pedhes` (*pedhes*) — 0 hits in v3 vs 66 for *pedes*; both accepted, review primary spelling.
    8. `ar.expr.matur_nuwun` (*matur nuwun*) — 2 hits in v3 vs 21 for *suwun*; verify Krama/Ngoko register guidance.
    9. `ar.noun.esuk` (*esuk*) — 11 hits in v3 vs 190 for *isuk*; both accepted, review primary spelling.
    10. `ar.noun.segara` (*segara*) — 0 hits in v3 (previously misglossed as *pantai*); verify *segara/segoro* vs *laut*.
    11. `ar.noun.wedhi` (*wedhi*) — 1 hit in v3; verify minimal pair guidance against *wedi* (takut).

## 5. Verification & Known Limitations

- **Unit tests**: Full `adibasaTests` suite (63 test cases across 9 suites, including `CurriculumMasteryTests`) built and passed on iPhone 17 Pro Simulator.
- **Simulator walkthrough** (iPhone 17 Pro, iOS 26.2): Verified returning-learner migration on existing simulator state (Unit 1 `0/15 ✓`, Unit 2 `0/9` unlocked, Unit 3 `0/9 🔒` locked with `Pratinjau unit` sheet), Unit 1 `Target unit` catalog (`Pemandu: Wulan → Tamu: Bima`), Lesson 4 (`Wis Mangan?`) exposure → faded-cue comprehension → unaided production (`wis` earned `Dikuasai`, `1/15`), Kamus `Dipelajari` mastery badges + `WordDetailSheet` learning history, and Kamus → `"Latih di Ngobrol"` offline `GuidedPracticeSheet` with Bima earning `Dikuasai` for `mangan` (`2/15 dikuasai`).
- **Known limitations**:
  - **Native-speaker review pending**: The 11 flagged entries and newly added Arekan examples/variants should be reviewed by Surabaya/Sidoarjo speakers and a Javanese teacher before public release.
  - **No live Firestore writes or remote course publish**: Cloud sync serialization/deserialization was verified via unit tests (`crossDeviceMergeAndFirestoreRoundTrip`), without writing to production Firestore.
  - **No generative model evaluation run on the expanded 47 items**: Deterministic offline scoring is used for all mastery checks; if future releases enable generated variations in guided practice, run `audit.py --meaning` and `--probe` on the candidate GGUF first.
  - **Local unrecognized-reply reports**: Flagged valid unrecognized answers are currently stored locally in `UserProgress.unrecognizedReplyReports` (no remote telemetry pipeline wired).
  - **Pilot spaced-review intervals**: The `1 / 3 / 7 / 14`-day timetable and mastery thresholds are pilot defaults pending empirical learner retention studies.
