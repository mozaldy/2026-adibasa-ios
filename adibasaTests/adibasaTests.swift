import Foundation
import Testing
@testable import adibasa

struct AdibasaV2Tests {

    // MARK: - 1. AdibasaLM v3 Prompt & Sliding Window Contract

    @Test("Persona system prompt includes anchor details, boundary rule, and user facts")
    func personaSystemPromptContract() {
        let persona = ArekanPersona(
            id: "char_bima",
            split: "train",
            name: "Bima",
            age: 22,
            origin: "Sidoarjo (kuliah di Surabaya)",
            role: "mahasiswa teknik informatika semester akhir di ITS Sukolilo",
            anchorDetails: "warkop langganan Warkop Cak Har dekat gerbang Keputih",
            personality: "santai, ceplas-ceplos ramah",
            interests: "ngopi di warkop, main Mobile Legends"
        )

        let promptWithoutFacts = AdibasaPromptBuilder.buildSystemPrompt(persona: persona, userFacts: [])
        #expect(promptWithoutFacts.contains("Kamu berperan sebagai Bima, 22 tahun, asal Sidoarjo (kuliah di Surabaya)."))
        #expect(promptWithoutFacts.contains("Warkop Cak Har"))
        #expect(promptWithoutFacts.contains("Tetap realistis seperti manusia biasa"))
        #expect(!promptWithoutFacts.contains("Fakta tentang lawan bicara"))

        let promptWithFacts = AdibasaPromptBuilder.buildSystemPrompt(
            persona: persona,
            userFacts: ["nama Aldy", "gak suka kopi", "   "]
        )
        #expect(promptWithFacts.hasSuffix("Fakta tentang lawan bicara yang sudah kamu ketahui: nama Aldy; gak suka kopi."))
    }

    @Test("Sliding window keeps only the last 10 non-empty messages")
    func slidingWindowTrimsToTenMessages() {
        let messages = (1...14).map { idx in
            ChatMessage(role: idx.isMultiple(of: 2) ? .assistant : .user, text: "Pesan \(idx)")
        }
        let windowed = AdibasaPromptBuilder.windowedMessages(messages, maxMessages: 10)
        #expect(windowed.count == 10)
        #expect(windowed.first?.text == "Pesan 5")
        #expect(windowed.last?.text == "Pesan 14")
    }

    @Test("Gemma 4 non-thinking chat template formatting")
    func gemma4CanonicalTemplateFormatting() {
        let formatted = AdibasaPromptBuilder.formatGemma4Prompt(
            systemPrompt: "Halo sistem",
            messages: [
                ChatMessage(role: .user, text: "Piye kabare?"),
                ChatMessage(role: .assistant, text: "Apik rek!"),
                ChatMessage(role: .user, text: "Lagi ngopo?"),
            ]
        )

        let expected =
            "<|turn>system\nHalo sistem<turn|>\n" +
            "<|turn>user\nPiye kabare?<turn|>\n" +
            "<|turn>model\nApik rek!<turn|>\n" +
            "<|turn>user\nLagi ngopo?<turn|>\n" +
            "<|turn>model\n"

        #expect(formatted == expected)
    }

    // MARK: - 2. Bug-Fixed Progress & Streak Calculator (Fixes all 3 v1 bugs)

    @Test("Replay does not farm infinite stars and preserves highest lesson score")
    func progressPreventsStarFarmingAndDowngrade() {
        let calendar = Calendar(identifier: .gregorian)
        let day1 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 10))!

        // First completion: 2 stars
        let first = ProgressCalculator.applyLessonCompletion(
            current: UserProgress(),
            lessonId: "lesson_1",
            earnedStars: 2,
            learnedWords: ["piye", "apik"],
            now: day1,
            calendar: calendar
        )
        #expect(first.starsDelta == 2)
        #expect(first.updatedProgress.totalStars == 2)
        #expect(first.updatedProgress.lessonProgress["lesson_1"]?.stars == 2)
        #expect(first.updatedProgress.currentStreak == 1)

        // Replay same day with LOWER score (1 star): no star delta, preserves 2 stars, streak stays 1
        let lowerReplay = ProgressCalculator.applyLessonCompletion(
            current: first.updatedProgress,
            lessonId: "lesson_1",
            earnedStars: 1,
            learnedWords: ["piye"],
            now: day1.addingTimeInterval(300),
            calendar: calendar
        )
        #expect(lowerReplay.starsDelta == 0)
        #expect(lowerReplay.updatedProgress.totalStars == 2)
        #expect(lowerReplay.updatedProgress.lessonProgress["lesson_1"]?.stars == 2)
        #expect(lowerReplay.updatedProgress.lessonProgress["lesson_1"]?.attemptCount == 2)
        #expect(lowerReplay.updatedProgress.currentStreak == 1)
        #expect(lowerReplay.streakIncremented == false)

        // Replay same day with HIGHER score (3 stars): only adds +1 delta!
        let higherReplay = ProgressCalculator.applyLessonCompletion(
            current: lowerReplay.updatedProgress,
            lessonId: "lesson_1",
            earnedStars: 3,
            learnedWords: ["mulih"],
            now: day1.addingTimeInterval(600),
            calendar: calendar
        )
        #expect(higherReplay.starsDelta == 1)
        #expect(higherReplay.updatedProgress.totalStars == 3)
        #expect(higherReplay.updatedProgress.lessonProgress["lesson_1"]?.stars == 3)
        #expect(higherReplay.updatedProgress.learnedWords == ["piye", "apik", "mulih"])
    }

    @Test("Streak increments once per consecutive calendar day and resets after a gap")
    func streakCalendarDayBehavior() {
        let calendar = Calendar(identifier: .gregorian)
        let day1 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9))!
        let day2 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 21))!
        let day5 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 12))!

        let r1 = ProgressCalculator.applyLessonCompletion(
            current: UserProgress(), lessonId: "l1", earnedStars: 3, learnedWords: [], now: day1, calendar: calendar
        )
        #expect(r1.updatedProgress.currentStreak == 1)

        let r2 = ProgressCalculator.applyLessonCompletion(
            current: r1.updatedProgress, lessonId: "l2", earnedStars: 3, learnedWords: [], now: day2, calendar: calendar
        )
        #expect(r2.updatedProgress.currentStreak == 2)
        #expect(r2.updatedProgress.highestStreak == 2)

        let r3 = ProgressCalculator.applyLessonCompletion(
            current: r2.updatedProgress, lessonId: "l3", earnedStars: 2, learnedWords: [], now: day5, calendar: calendar
        )
        #expect(r3.updatedProgress.currentStreak == 1)
        #expect(r3.updatedProgress.highestStreak == 2)
    }

    // MARK: - 3. Offline Dictionary Search, Stem Lookup & Bookmarks

    @Test("Dictionary lookup resolves inflected Javanese words via candidate lemmas")
    @MainActor
    func dictionaryInflectionLookupAndFilters() {
        let suiteName = "adibasa.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let entries = [
            DictionaryEntry(word: "omah", definition: "rumah", labels: ["kata benda"], exampleSentence: "Omahku gedhe."),
            DictionaryEntry(word: "abrit", definition: "merah", labels: ["kata sifat", "krama"], exampleSentence: "Werni abrit."),
            DictionaryEntry(word: "tandang", definition: "bekerja", labels: ["kata kerja"], exampleSentence: "Bapak tandang."),
        ]
        let store = DictionaryStore(entries: entries, defaults: defaults)

        // Inflected possessive "omahku" -> resolves to "omah"
        let hit = store.lookup(word: "Omahku!")
        #expect(hit.exactMatch?.word == "omah")

        // Krama filter
        let kramaOnly = store.filteredEntries(query: "", filter: .krama)
        #expect(kramaOnly.map(\.word) == ["abrit"])

        // Bookmarks
        store.toggleBookmark(entries[0])
        #expect(store.isBookmarked(entries[0]))
        #expect(store.filteredEntries(query: "", filter: .bookmarked).map(\.word) == ["omah"])
    }

    // MARK: - 4. Firestore Schema Decoding Compatibility

    @Test("Firestore v1 Challenge and AppUser schema decode cleanly")
    func firestoreSchemaCompatibility() throws {
        let rawChallenge: [String: Any] = [
            "order": 1,
            "type": "multiple_options",
            "question": "Piye kabare?",
            "instruction": "Pilih jawaban",
            "word_to_learn": "piye",
            "options": [
                ["text": "Apa kabar?", "correct": true],
                ["text": "Mau makan?", "correct": false],
            ],
        ]
        let decoded = try #require(Challenge.decode(lessonLogicalId: "1/1/1", data: rawChallenge))
        #expect(decoded.type == .multipleChoice)
        #expect(decoded.wordToLearn == "piye")

        let userData: [String: Any] = [
            "email": "arek@suroboyo.id",
            "display_name": "Aldy",
            "persona_character": "King",
            "progress": [
                "current_streak": 4,
                "highest_streak": 9,
                "total_stars": 18,
                "learned_words": ["piye", "rek"],
                "lesson_progress": [:],
            ],
        ]
        let user = try FirestoreService.decodeAppUser(uid: "uid-123", data: userData)
        #expect(user.uid == "uid-123")
        #expect(user.personaCharacter == .king)
        #expect(user.progress.totalStars == 18)
        #expect(user.progress.highestStreak == 9)
    }

    // MARK: - 5. Bundled Data Integrity

    @Test("Bundled personas_arekan.json loads the 4 curated characters and kamus_jawa_indo.json loads entries")
    @MainActor
    func bundledDataResourcesLoad() {
        let suiteName = "adibasa.personaTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Simulate a stale saved persona ID from an older roster to verify graceful fallback
        defaults.set("char_removed_legacy", forKey: "adibasa.v2.selectedPersonaId")

        let personaStore = PersonaStore(defaults: defaults)
        #expect(personaStore.personas.count == 4)
        #expect(personaStore.personas.map(\.id) == ["char_wulan", "char_bima", "char_hendra_k", "char_sinta"])
        #expect(personaStore.personas.map(\.name) == ["Wulan", "Bima", "Cak Rudi", "Sinta"])
        #expect(personaStore.selectedPersona.id == "char_wulan")

        for persona in personaStore.personas {
            #expect(personaStore.starterPrompts(for: persona).count == 3)
        }

        let dictStore = DictionaryStore()
        #expect(dictStore.entries.count > 1000)
        #expect(dictStore.wordOfTheDay() != nil)
    }

    // MARK: - 6. Rive Character Assets, Unified Mascots & Arekan Emotion Detector

    @Test("Unified mascots.riv and 4 Ngobrol persona .riv assets resolve in the app bundle")
    func riveCharacterAssetsAndMappings() throws {
        // Unified dress-up mascot binary (`mascots.riv`)
        #expect(RiveMascotSpec.artboardName == "Mascot")
        #expect(RiveMascotSpec.stateMachineName == "ChatStateMachine")
        let mascotURL = try #require(RiveMascotSpec.bundleURL(in: .main), "Missing bundled mascots.riv")
        let mascotData = try Data(contentsOf: mascotURL)
        #expect(mascotData.count > 50_000)

        #expect(PersonaCharacter.adi.riveCharacterIndex == 0)
        #expect(PersonaCharacter.rasonk.riveCharacterIndex == 1)
        #expect(PersonaCharacter.king.riveCharacterIndex == 2)

        // 4 separate Ngobrol human persona binaries
        #expect(RiveCharacterAsset.allCases.count == 4)
        let expectedArtboards: [RiveCharacterAsset: String] = [
            .wulan: "Wulan",
            .bima: "Bima",
            .cakRudi: "CakRudi",
            .sinta: "Sinta",
        ]
        for (asset, artboard) in expectedArtboards {
            #expect(asset.artboardName == artboard)
            #expect(asset.stateMachineName == "ChatStateMachine")
            let url = try #require(asset.bundleURL(in: .main), "Missing bundled .riv for \(asset.rawValue)")
            let data = try Data(contentsOf: url)
            #expect(data.count > 10_000)
        }

        #expect(RiveCharacterAsset.from(personaId: "char_wulan") == .wulan)
        #expect(RiveCharacterAsset.from(personaId: "char_bima") == .bima)
        #expect(RiveCharacterAsset.from(personaId: "char_hendra_k") == .cakRudi)
        #expect(RiveCharacterAsset.from(personaId: "char_sinta") == .sinta)
    }

    @Test("MascotOutfit decodes legacy Android Firestore strings and encodes Android-compatible fields")
    func mascotOutfitAndroidCompatibility() throws {
        // Legacy Android document without rich v2 style/hex keys
        let legacyAndroidUser: [String: Any] = [
            "display_name": "Budi",
            "persona_character": "Rasonk",
            "persona_baju": "biru",
            "persona_celana": "celana coklat",
            "persona_sepatu": "hitam",
            "progress": [:],
        ]
        let decodedLegacy = try FirestoreService.decodeAppUser(uid: "android-uid", data: legacyAndroidUser)
        #expect(decodedLegacy.personaCharacter == .rasonk)
        #expect(decodedLegacy.mascotOutfit.bajuStyle == .kaosPolos)
        #expect(decodedLegacy.mascotOutfit.bajuColorHex == "#1565C0")
        #expect(decodedLegacy.mascotOutfit.celanaStyle == .celanaSantai)
        #expect(decodedLegacy.mascotOutfit.celanaColorHex == "#5A481B")
        #expect(decodedLegacy.mascotOutfit.sepatuStyle == .sneakers)
        #expect(decodedLegacy.mascotOutfit.sepatuColorHex == "#2B2623")

        // Shorthand style:hex strings ("batik:#2E7D32")
        let shorthandOutfit = MascotOutfit.decode(
            legacyBaju: "batik:#2E7D32",
            legacyCelana: "sarung:#5A481B",
            legacySepatu: "sandal:#D32F2F",
            bajuStyleRaw: nil, bajuColorRaw: nil,
            celanaStyleRaw: nil, celanaColorRaw: nil,
            sepatuStyleRaw: nil, sepatuColorRaw: nil
        )
        #expect(shorthandOutfit.bajuStyle == .kemejaBatik)
        #expect(shorthandOutfit.bajuColorHex == "#2E7D32")
        #expect(shorthandOutfit.celanaStyle == .sarungJawa)
        #expect(shorthandOutfit.sepatuStyle == .sandalKulit)

        // Rich v2 outfit writes BOTH rich keys AND legacy Android keys
        let customOutfit = MascotOutfit(
            bajuStyle: .jerseySuroboyo,
            bajuColorHex: "#1565C0",
            celanaStyle: .sarungJawa,
            celanaColorHex: "#2B2623",
            sepatuStyle: .tanpaSepatu,
            sepatuColorHex: "#FAF5EC"
        )
        let fields = customOutfit.firestoreFields
        #expect(fields["persona_baju"] as? String == "biru")
        #expect(fields["persona_celana"] as? String == "celana hitam")
        #expect(fields["persona_sepatu"] as? String == "tanpa sepatu")
        #expect(fields["persona_baju_style"] as? Int == 3)
        #expect(fields["persona_baju_color"] as? String == "#1565C0")
        #expect(fields["persona_celana_style"] as? Int == 2)
        #expect(fields["persona_sepatu_style"] as? Int == 0)

        // Round-trip through FirestoreService.decodeAppUser
        var roundTripDoc = fields
        roundTripDoc["display_name"] = "Aldy"
        roundTripDoc["persona_character"] = "King"
        roundTripDoc["progress"] = [:]
        let decodedRich = try FirestoreService.decodeAppUser(uid: "ios-uid", data: roundTripDoc)
        #expect(decodedRich.personaCharacter == .king)
        #expect(decodedRich.mascotOutfit == customOutfit)
    }

    @Test("ArekanEmotionDetector maps laugh, surprised, curious, happy, and neutral cues accurately")
    func arekanEmotionDetectorCues() {
        #expect(ArekanEmotionDetector.detect(from: "Wkwk iso ae kowe rek 😂") == .laugh)
        #expect(ArekanEmotionDetector.detect(from: "Hehe lucu banget ceritamu") == .laugh)
        #expect(ArekanEmotionDetector.detect(from: "Wah tenan ta? Seriusan iki!") == .surprised)
        #expect(ArekanEmotionDetector.detect(from: "Waduh lali aku!!") == .surprised)
        #expect(ArekanEmotionDetector.detect(from: "Piye kabare dino iki?") == .curious)
        #expect(ArekanEmotionDetector.detect(from: "Kowe lagi nang ndi rek") == .curious)
        #expect(ArekanEmotionDetector.detect(from: "Sip mantap, suwun yo rek!") == .happy)
        #expect(ArekanEmotionDetector.detect(from: "Aku lagi ngopi nang warkop.") == .neutral)
        // Ensure substring traps like "kopi" don't falsely trigger "opo" / "kok"
        #expect(ArekanEmotionDetector.detect(from: "Kopi ireng nang kene biasa wae.") == .neutral)
    }
}
