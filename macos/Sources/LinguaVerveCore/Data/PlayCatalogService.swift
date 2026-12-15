import Foundation

// MARK: - Shared Language-Aware Tokenizer for Play Path & AI Validation

public enum PlayTextTokenizer {
    /// Splits a sentence into playable word/phrase tiles.
    /// - For German/English/French: whitespace-delimited tokens.
    /// - For Japanese: splits into natural particle/clause bunsetsu chunks (4–9 tiles) so unspaced Japanese is playable.
    public static func tokenize(_ text: String, languageId: String) -> [String] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        if LearningLanguage.normalize(languageId) == "japanese" {
            // If already space-separated (e.g. from AI or pedagogical spacing), honor spaces first
            let spaceParts = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init).filter { !$0.isEmpty }
            if spaceParts.count >= 3 && spaceParts.count <= 12 {
                return spaceParts
            }
            return tokenizeJapanese(trimmed)
        }

        return trimmed
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    /// Rejoins tokens into natural spoken text for TTS and answer comparison.
    public static func join(_ tokens: [String], languageId: String) -> String {
        let cleaned = tokens.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        if LearningLanguage.normalize(languageId) == "japanese" {
            return cleaned.joined()
        }
        return cleaned
            .joined(separator: " ")
            .replacingOccurrences(of: " ,", with: ",")
            .replacingOccurrences(of: " .", with: ".")
            .replacingOccurrences(of: " ?", with: "?")
            .replacingOccurrences(of: " !", with: "!")
            .replacingOccurrences(of: " ;", with: ";")
            .replacingOccurrences(of: " :", with: ":")
    }

    private static func tokenizeJapanese(_ sentence: String) -> [String] {
        let breakAfterChars: Set<Character> = ["は", "が", "を", "に", "で", "と", "の", "へ", "も", "、", "。", "？", "！", "?", "!"]
        var rawChunks: [String] = []
        var buffer = ""
        let chars = Array(sentence)

        for (idx, ch) in chars.enumerated() {
            buffer.append(ch)
            let nextChar: Character? = (idx + 1 < chars.count) ? chars[idx + 1] : nil
            let nextIsPunct = nextChar.map { "。、？！?!」』)".contains($0) } ?? false

            if breakAfterChars.contains(ch) && !nextIsPunct && buffer.count >= 2 {
                rawChunks.append(buffer)
                buffer = ""
            } else if buffer.count >= 6 && nextChar != nil && !nextIsPunct {
                rawChunks.append(buffer)
                buffer = ""
            }
        }
        if !buffer.isEmpty {
            if let last = rawChunks.last, buffer.count == 1 {
                rawChunks[rawChunks.count - 1] = last + buffer
            } else {
                rawChunks.append(buffer)
            }
        }

        // Merge down if too many tiny chunks (> 9)
        while rawChunks.count > 9 {
            var shortestIdx = 0
            var shortestLen = Int.max
            for i in 0..<(rawChunks.count - 1) {
                let combined = rawChunks[i].count + rawChunks[i + 1].count
                if combined < shortestLen {
                    shortestLen = combined
                    shortestIdx = i
                }
            }
            rawChunks[shortestIdx] += rawChunks[shortestIdx + 1]
            rawChunks.remove(at: shortestIdx + 1)
        }

        // Split up if a long Japanese sentence yielded < 3 chunks
        if rawChunks.count < 3 && sentence.count >= 6 {
            let chunkSize = max(2, sentence.count / 4)
            var fallback: [String] = []
            var idx = sentence.startIndex
            while idx < sentence.endIndex {
                let next = sentence.index(idx, offsetBy: chunkSize, limitedBy: sentence.endIndex) ?? sentence.endIndex
                fallback.append(String(sentence[idx..<next]))
                idx = next
            }
            if fallback.count >= 3 {
                return fallback
            }
        }

        return rawChunks
    }
}

// MARK: - Unified 4-Language Native Play Path Catalog Service

/// Provides 12 Play Topics per CEFR level (72 Topics / 432 Playable Nodes per language)
/// for all 4 academy languages (`german`, `english`, `french`, `japanese`) with 0ms offline startup.
/// - German preserves 100% of `GermanPlayCatalog` IDs and hand-crafted content.
/// - English, French, and Japanese deterministically synthesize Play Topics from the bundled `IntensiveCourse` modules.
public enum PlayCatalogService {
    private static let accentCycle: [TopicAccentTone] = [.emerald, .teal, .sky, .royal, .gold, .rose]

    public static func topics(
        for languageId: String,
        level: CEFRLevel,
        courses: [IntensiveCourse]
    ) -> [PlayTopicUnit] {
        let normalized = LearningLanguage.normalize(languageId)
        if normalized == "german" {
            return GermanPlayCatalog.topics(for: level)
        }

        guard let course = courses.first(where: {
            LearningLanguage.normalize($0.languageId) == normalized && $0.level == level
        }) else {
            return []
        }

        return synthesizeTopics(from: course, languageId: normalized)
    }

    public static func allTopics(
        for languageId: String,
        courses: [IntensiveCourse]
    ) -> [PlayTopicUnit] {
        CEFRLevel.allCases.flatMap { topics(for: languageId, level: $0, courses: courses) }
    }

    public static func topic(
        byId id: String,
        languageId: String,
        courses: [IntensiveCourse]
    ) -> PlayTopicUnit? {
        allTopics(for: languageId, courses: courses).first { $0.id == id }
    }

    // MARK: - Deterministic Synthesis for EN / FR / JA

    private static func synthesizeTopics(from course: IntensiveCourse, languageId: String) -> [PlayTopicUnit] {
        let lang = LearningLanguage.from(languageId)
        let code: String = {
            switch lang {
            case .german: return "de"
            case .english: return "en"
            case .french: return "fr"
            case .japanese: return "ja"
            }
        }()
        let courseVocabPool: [UnitVocabCard] = course.modules.flatMap { $0.lesson?.vocabCards ?? [] }
        var result: [PlayTopicUnit] = []
        var topicNum = 1

        for (modIdx, module) in course.modules.enumerated() {
            let lesson = module.lesson
            let sections = lesson?.sections ?? []
            let effectiveSections: [UnitLessonSection]
            if sections.count >= 2 {
                effectiveSections = Array(sections.prefix(2))
            } else if let first = sections.first {
                effectiveSections = [first, first]
            } else {
                let fallback = UnitLessonSection(
                    id: "\(module.id)-s1",
                    heading: module.title,
                    explanation: module.summary,
                    formula: module.grammarCheckpoints.first,
                    examples: [
                        UnitLessonExample(
                            target: module.keyVocabulary.first ?? module.title,
                            translation: module.summary
                        )
                    ]
                )
                effectiveSections = [fallback, fallback]
            }

            let vocabCards = lesson?.vocabCards ?? []
            let practiceQs = lesson?.practiceQuestions ?? []

            for (secIdx, section) in effectiveSections.enumerated() {
                let currentNum = topicNum
                topicNum += 1

                let subStage = "\(course.level.rawValue).\(currentNum <= 6 ? 1 : 2)"
                let prefix = "\(code)-\(course.level.rawValue.lowercased())-t\(currentNum)"
                let tone = accentCycle[(currentNum - 1) % accentCycle.count]

                let cleanHeading = section.heading.trimmingCharacters(in: .whitespacesAndNewlines)
                let topicTitle = cleanHeading.isEmpty ? module.title : cleanHeading
                let englishSubtitle = "\(module.weekLabel) · \(module.title)"

                // 1. Essential phrases & vocab pairs
                let sectionPhrases = buildGuidebookPhrases(
                    prefix: prefix,
                    section: section,
                    vocabCards: vocabCards,
                    languageId: languageId
                )
                let matchPairs = buildMatchPairs(
                    prefix: prefix,
                    moduleVocab: vocabCards,
                    courseVocab: courseVocabPool,
                    offset: secIdx * 2 + modIdx
                )

                // 2. Practice question selection for trap & story
                let primaryQ = practiceQs.isEmpty ? nil : practiceQs[(secIdx) % practiceQs.count]
                let secondaryQ = practiceQs.count > 1 ? practiceQs[(secIdx + 1) % practiceQs.count] : primaryQ

                // 3. Guidebook
                let guidebook = buildGuidebook(
                    module: module,
                    section: section,
                    vocabCards: vocabCards,
                    practiceQuestion: primaryQ,
                    phrases: sectionPhrases,
                    language: lang
                )

                // 4. Audio Cloze (first section example)
                let clozeExample = section.examples.first ?? UnitLessonExample(
                    target: vocabCards.first?.example ?? topicTitle,
                    translation: vocabCards.first?.meaning ?? module.summary
                )
                let cloze = buildAudioCloze(
                    example: clozeExample,
                    vocabPool: vocabCards.isEmpty ? courseVocabPool : vocabCards,
                    languageId: languageId
                )

                // 5. Sentence Builder (second example or vocab card example)
                let builderExample: UnitLessonExample = {
                    if section.examples.count > 1 {
                        return section.examples[1]
                    }
                    if let card = vocabCards.dropFirst(secIdx).first, !card.example.isEmpty {
                        return UnitLessonExample(target: card.example, translation: card.meaning)
                    }
                    return clozeExample
                }()
                let builder = buildSentenceBuilder(
                    example: builderExample,
                    section: section,
                    vocabCards: vocabCards.isEmpty ? courseVocabPool : vocabCards,
                    languageId: languageId
                )

                // 6. Story Episode
                let story = buildStoryEpisode(
                    prefix: prefix,
                    topicNumber: currentNum,
                    module: module,
                    section: section,
                    question: secondaryQ,
                    language: lang
                )

                // 7. Boss Quest
                let bossQuest = buildBossQuest(
                    prefix: prefix,
                    module: module,
                    section: section,
                    vocabCards: vocabCards,
                    phrases: sectionPhrases,
                    language: lang
                )

                // 8. 6 Playable Lesson Nodes
                let lessons: [PlayLessonNode] = [
                    PlayLessonNode(id: "\(prefix)-l1", code: "\(currentNum).1", title: "Listen & Catch Key Words", subtitle: "Audio Cloze · \(subStage)", kind: .audioCloze),
                    PlayLessonNode(id: "\(prefix)-l2", code: "\(currentNum).2", title: topicTitle, subtitle: "Word-Bank Sentence Tiles", kind: .sentenceBuilder),
                    PlayLessonNode(id: "\(prefix)-l3", code: "\(currentNum).3", title: story.title, subtitle: "Interactive \(story.locationTag) Story", kind: .storyEpisode),
                    PlayLessonNode(id: "\(prefix)-chest", code: "chest", title: "Topic \(currentNum) Milestone Chest", subtitle: "Unlock +50 XP Bonus", kind: .bonusChest),
                    PlayLessonNode(id: "\(prefix)-l4", code: "\(currentNum).4", title: "60s Vocabulary Blitz", subtitle: "Tap-to-Match Speed Pairs", kind: .vocabBlitz),
                    PlayLessonNode(id: "\(prefix)-l5", code: "\(currentNum).5", title: bossQuest.title, subtitle: "Boss Roleplay Checkpoint", kind: .bossQuest)
                ]

                result.append(
                    PlayTopicUnit(
                        id: prefix,
                        languageId: languageId,
                        level: course.level,
                        subStage: subStage,
                        topicNumber: currentNum,
                        title: topicTitle,
                        englishTitle: englishSubtitle,
                        accentTone: tone,
                        guidebook: guidebook,
                        lessons: lessons,
                        builder: builder,
                        matchPairs: matchPairs,
                        cloze: cloze,
                        story: story,
                        bossQuest: bossQuest
                    )
                )
            }
        }

        return result
    }

    // MARK: - Section Builders

    private static func buildGuidebookPhrases(
        prefix: String,
        section: UnitLessonSection,
        vocabCards: [UnitVocabCard],
        languageId: String
    ) -> [GuidebookPhrase] {
        var phrases: [GuidebookPhrase] = []
        var seen = Set<String>()

        for ex in section.examples {
            let key = ex.target.lowercased()
            guard !ex.target.isEmpty, seen.insert(key).inserted else { continue }
            phrases.append(
                GuidebookPhrase(
                    id: "\(prefix)-p\(phrases.count)",
                    german: ex.target,
                    english: ex.translation,
                    grammarNote: ex.highlight.map { "Key pattern: \($0)" } ?? section.heading
                )
            )
        }

        for card in vocabCards where phrases.count < 5 {
            let target = card.example.isEmpty ? card.term : card.example
            let key = target.lowercased()
            guard !target.isEmpty, seen.insert(key).inserted else { continue }
            let note = [card.pronunciation, card.exampleNote].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            phrases.append(
                GuidebookPhrase(
                    id: "\(prefix)-p\(phrases.count)",
                    german: target,
                    english: card.meaning,
                    grammarNote: note.isEmpty ? "\(card.term) — core vocabulary" : note
                )
            )
        }

        return phrases
    }

    private static func buildMatchPairs(
        prefix: String,
        moduleVocab: [UnitVocabCard],
        courseVocab: [UnitVocabCard],
        offset: Int
    ) -> [MatchBlitzPair] {
        var pairs: [MatchBlitzPair] = []
        var seenTarget = Set<String>()
        var seenEnglish = Set<String>()

        let combined: [UnitVocabCard]
        if !moduleVocab.isEmpty {
            let rotated = Array(moduleVocab.dropFirst(offset % moduleVocab.count)) + Array(moduleVocab.prefix(offset % moduleVocab.count))
            combined = rotated + courseVocab
        } else {
            combined = courseVocab
        }

        for card in combined where pairs.count < 6 {
            let t = card.term.trimmingCharacters(in: .whitespacesAndNewlines)
            let m = card.meaning.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty, !m.isEmpty else { continue }
            let tKey = t.lowercased()
            let mKey = m.lowercased()
            guard seenTarget.insert(tKey).inserted, seenEnglish.insert(mKey).inserted else { continue }
            pairs.append(MatchBlitzPair(id: "\(prefix)-m\(pairs.count)", german: t, english: m))
        }

        return pairs
    }

    private static func buildGuidebook(
        module: CourseModule,
        section: UnitLessonSection,
        vocabCards: [UnitVocabCard],
        practiceQuestion: UnitPracticeQuestion?,
        phrases: [GuidebookPhrase],
        language: LearningLanguage
    ) -> TopicGuidebook {
        let highlights = section.examples.compactMap(\.highlight).filter { !$0.isEmpty }
            + vocabCards.prefix(3).map(\.term)

        // Build clean 2-column pattern table from formula or examples
        var patternRows: [[String]] = []
        if let formula = section.formula, !formula.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let segments = formula.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            for seg in segments.prefix(4) {
                if let colon = seg.firstIndex(of: ":") {
                    let left = String(seg[..<colon]).trimmingCharacters(in: .whitespaces)
                    let right = String(seg[seg.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                    if !left.isEmpty && !right.isEmpty {
                        patternRows.append([left, right])
                        continue
                    }
                }
                patternRows.append(["Rule", seg])
            }
        }
        if patternRows.isEmpty {
            for ex in section.examples.prefix(3) {
                patternRows.append([ex.highlight ?? "Example", ex.target])
            }
        }

        // Extract Watch Out trap from practiceQuestion
        let trapRight: String
        let trapWrong: String
        let trapReason: String
        if let q = practiceQuestion, q.options.indices.contains(q.correctIndex) {
            trapRight = q.options[q.correctIndex]
            let wrongOpt = q.options.enumerated().first(where: { $0.offset != q.correctIndex })?.element
            trapWrong = wrongOpt ?? "Avoid literal word-for-word translation."
            trapReason = q.explanation
        } else {
            trapRight = section.examples.first?.target ?? module.title
            trapWrong = "Literal translation without \(language.name) word order"
            trapReason = section.proTip ?? section.explanation
        }

        let pronSamples = vocabCards.prefix(3).compactMap { card -> String? in
            guard let pron = card.pronunciation, !pron.isEmpty else { return nil }
            return "\(card.term) (\(pron))"
        }
        let pronTip = pronSamples.isEmpty
            ? (section.proTip ?? "Listen at 0.75× slow speed first, then shadow the rhythm aloud at natural pace.")
            : "Focus sounds: \(pronSamples.joined(separator: " · ")). Tap 0.75× on each phrase to lock in cadence."

        return TopicGuidebook(
            conceptHeading: section.heading,
            plainExplanation: section.explanation,
            highlightedTerms: Array(Set(highlights)).prefix(6).map { $0 },
            patternHeaders: ["Focus", "\(language.name) Structure"],
            patternRows: patternRows,
            trapWrong: trapWrong,
            trapRight: trapRight,
            trapReason: trapReason,
            pronunciationTip: pronTip,
            phrases: phrases,
            visual: section.visual
        )
    }

    private static func buildAudioCloze(
        example: UnitLessonExample,
        vocabPool: [UnitVocabCard],
        languageId: String
    ) -> AudioClozeExercise {
        let rawTokens = PlayTextTokenizer.tokenize(example.target, languageId: languageId)
        guard rawTokens.count >= 2 else {
            let fallback = example.target.isEmpty ? "Hello" : example.target
            return AudioClozeExercise(
                spokenGerman: fallback,
                translation: example.translation,
                tokens: [nil],
                answers: [fallback],
                options: [fallback, vocabPool.first?.term ?? "—"]
            )
        }

        // Pick 1 or 2 meaningful non-punctuation token indices to blank
        let candidateIndices = rawTokens.indices.filter { idx in
            let cleaned = rawTokens[idx].trimmingCharacters(in: .punctuationCharacters)
            return cleaned.count >= 2
        }
        var blankIndices: [Int] = []
        if let highlight = example.highlight?.lowercased(), !highlight.isEmpty {
            for idx in candidateIndices where blankIndices.count < 2 {
                let tok = rawTokens[idx].lowercased().trimmingCharacters(in: .punctuationCharacters)
                if !tok.isEmpty && highlight.contains(tok) {
                    blankIndices.append(idx)
                }
            }
        }
        if blankIndices.isEmpty {
            let firstIdx = candidateIndices.first ?? 0
            blankIndices.append(firstIdx)
            if candidateIndices.count >= 4 {
                let secondIdx = candidateIndices[candidateIndices.count - 2]
                if secondIdx != firstIdx { blankIndices.append(secondIdx) }
            }
        }
        blankIndices.sort()

        let blankSet = Set(blankIndices)
        let tokens: [String?] = rawTokens.enumerated().map { idx, tok in
            blankSet.contains(idx) ? nil : tok
        }
        let answers = blankIndices.map { rawTokens[$0] }

        var options = answers
        var seenOpts = Set(answers.map { $0.lowercased() })
        for card in vocabPool where options.count < answers.count + 3 {
            let term = card.term.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !term.isEmpty, seenOpts.insert(term.lowercased()).inserted else { continue }
            options.append(term)
        }
        // Deterministic shuffle so answer isn't always first
        options = deterministicShuffle(options, seed: example.target.count)

        return AudioClozeExercise(
            spokenGerman: example.target,
            translation: example.translation,
            tokens: tokens,
            answers: answers,
            options: options
        )
    }

    private static func buildSentenceBuilder(
        example: UnitLessonExample,
        section: UnitLessonSection,
        vocabCards: [UnitVocabCard],
        languageId: String
    ) -> SentenceBuilderExercise {
        var targetTokens = PlayTextTokenizer.tokenize(example.target, languageId: languageId)
        if targetTokens.count > 10 {
            // Trim to first clause if overly long for word-bank tiles
            targetTokens = Array(targetTokens.prefix(9))
        }
        if targetTokens.isEmpty {
            targetTokens = [example.target]
        }

        let tokenLower = Set(targetTokens.map { $0.lowercased() })
        var distractors: [String] = []
        var seenDist = Set<String>()
        for card in vocabCards where distractors.count < 2 {
            let candidate = PlayTextTokenizer.tokenize(card.term, languageId: languageId).first ?? card.term
            let key = candidate.lowercased()
            guard !candidate.isEmpty, !tokenLower.contains(key), seenDist.insert(key).inserted else { continue }
            distractors.append(candidate)
        }

        var glosses: [String: String] = [:]
        for card in vocabCards {
            glosses[card.term] = card.meaning
            if let first = PlayTextTokenizer.tokenize(card.term, languageId: languageId).first {
                glosses[first] = card.meaning
            }
        }

        let spoken = PlayTextTokenizer.join(targetTokens, languageId: languageId)
        let focusIdx = min(max(0, targetTokens.count / 2), max(0, targetTokens.count - 1))

        return SentenceBuilderExercise(
            promptEnglish: example.translation,
            grammarTip: section.formula ?? section.proTip ?? section.explanation,
            targetTokens: targetTokens,
            distractors: distractors,
            spokenGerman: spoken,
            focusWordIndex: focusIdx,
            wordGlosses: glosses
        )
    }

    private static func buildStoryEpisode(
        prefix: String,
        topicNumber: Int,
        module: CourseModule,
        section: UnitLessonSection,
        question: UnitPracticeQuestion?,
        language: LearningLanguage
    ) -> StoryEpisodeExercise {
        let (speaker, location, opening, openingGloss, closing, closingGloss): (String, String, String, String, String, String)
        switch language {
        case .english:
            let locs = ["London · Café", "New York · Office", "Edinburgh · Station", "Sydney · Harbour"]
            speaker = topicNumber % 2 == 0 ? "Oliver" : "Hannah"
            location = locs[topicNumber % locs.count]
            opening = section.examples.first?.target ?? "Good morning! Could we go over today's topic together?"
            openingGloss = section.examples.first?.translation ?? "Setting the scene for \(section.heading)."
            closing = section.examples.dropFirst().first?.target ?? "Spot on! That sounded completely natural."
            closingGloss = section.examples.dropFirst().first?.translation ?? "Natural follow-up confirming your choice."
        case .french:
            let locs = ["Paris · Bistrot", "Lyon · Gare", "Montréal · Café", "Genève · Bureau"]
            speaker = topicNumber % 2 == 0 ? "Camille" : "Lucas"
            location = locs[topicNumber % locs.count]
            opening = section.examples.first?.target ?? "Bonjour ! On fait un point rapide ensemble ?"
            openingGloss = section.examples.first?.translation ?? "Setting the scene for \(section.heading)."
            closing = section.examples.dropFirst().first?.target ?? "Parfait ! C’est exactement la bonne tournure."
            closingGloss = section.examples.dropFirst().first?.translation ?? "Natural French follow-up confirming your choice."
        case .japanese:
            let locs = ["東京 · カフェ", "京都 · 駅", "大阪 · オフィス", "横浜 · 港"]
            speaker = topicNumber % 2 == 0 ? "ケンジ" : "ユキ"
            location = locs[topicNumber % locs.count]
            opening = section.examples.first?.target ?? "こんにちは！今日の表現を一緒に練習しましょう。"
            openingGloss = section.examples.first?.translation ?? "Setting the scene for \(section.heading)."
            closing = section.examples.dropFirst().first?.target ?? "素晴らしいですね！とても自然な表現です。"
            closingGloss = section.examples.dropFirst().first?.translation ?? "Natural Japanese follow-up confirming your choice."
        case .german:
            speaker = "Lukas"
            location = "Berlin"
            opening = section.examples.first?.target ?? "Hallo!"
            openingGloss = section.examples.first?.translation ?? ""
            closing = "Perfekt!"
            closingGloss = "Perfect!"
        }

        let choiceOptions: [StoryChoiceOption]
        let choicePrompt: String
        if let q = question, q.options.count >= 2, q.options.indices.contains(q.correctIndex) {
            choicePrompt = q.prompt
            choiceOptions = q.options.prefix(3).enumerated().map { idx, opt in
                let isRight = idx == q.correctIndex
                return StoryChoiceOption(
                    id: "\(prefix)-c\(idx)",
                    text: opt,
                    isCorrect: isRight,
                    feedback: isRight ? "Great choice! \(q.explanation)" : "Not quite — \(q.explanation)"
                )
            }
        } else {
            let rightLine = section.examples.first?.target ?? opening
            choicePrompt = "Choose the natural \(language.name) response for \(section.heading):"
            choiceOptions = [
                StoryChoiceOption(id: "\(prefix)-c0", text: rightLine, isCorrect: true, feedback: section.explanation),
                StoryChoiceOption(id: "\(prefix)-c1", text: "\(rightLine) ???", isCorrect: false, feedback: "Review the pattern in the Guidebook: \(section.heading).")
            ]
        }

        return StoryEpisodeExercise(
            title: "\(section.heading)",
            locationTag: location,
            steps: [
                StoryStep(id: "\(prefix)-s1", speaker: speaker, line: opening, gloss: openingGloss),
                StoryStep(id: "\(prefix)-s2", choicePrompt: choicePrompt, options: choiceOptions),
                StoryStep(id: "\(prefix)-s3", speaker: speaker, line: closing, gloss: closingGloss)
            ]
        )
    }

    private static func buildBossQuest(
        prefix: String,
        module: CourseModule,
        section: UnitLessonSection,
        vocabCards: [UnitVocabCard],
        phrases: [GuidebookPhrase],
        language: LearningLanguage
    ) -> BossQuestExercise {
        let opening: String
        let replies: [String]
        switch language {
        case .english:
            opening = "Welcome! Let's put \"\(section.heading)\" into action. \(section.examples.first?.target ?? "How would you handle this situation?")"
            replies = [
                "Great start! Can you expand on that using one of today's key expressions?",
                "Very clear and natural. Let's wrap up with one final detail!",
                "Brilliant work — you nailed the register and structure!"
            ]
        case .french:
            opening = "Bonjour ! Mettons en pratique « \(section.heading) ». \(section.examples.first?.target ?? "Comment répondriez-vous dans cette situation ?")"
            replies = [
                "Très bien ! Pouvez-vous préciser un peu plus avec une expression clé ?",
                "C’est naturel et précis. Encore une petite phrase pour conclure ?",
                "Bravo ! Vous maîtrisez parfaitement ce point !"
            ]
        case .japanese:
            opening = "こんにちは！「\(section.heading)」を会話で使ってみましょう。\(section.examples.first?.target ?? "どう答えますか？")"
            replies = [
                "いいですね！もう一つキーワードを使って説明してみてください。",
                "とても自然です！最後に一言まとめてみましょう。",
                "完璧です！このトピックをしっかりマスターしましたね！"
            ]
        case .german:
            opening = "Hallo! Lass uns das Thema praktisch üben."
            replies = ["Sehr gut!", "Wunderbar!", "Perfekt gelöst!"]
        }

        let objectiveLabels: [String] = {
            var labels = Array(module.objectives.prefix(3))
            while labels.count < 3 {
                labels.append("Use a key \(language.name) expression from \(section.heading)")
            }
            return labels
        }()

        let objectives: [BossQuestObjective] = objectiveLabels.enumerated().map { idx, label in
            var kws: [String] = []
            if idx < vocabCards.count {
                kws.append(vocabCards[idx].term)
            }
            if idx < phrases.count {
                let phraseTokens = PlayTextTokenizer.tokenize(phrases[idx].german, languageId: language.rawValue)
                if let longest = phraseTokens.max(by: { $0.count < $1.count }) {
                    kws.append(longest.trimmingCharacters(in: .punctuationCharacters))
                }
            }
            if kws.isEmpty {
                kws = ["a", "e", "i", "o", "u", "の", "は", "で", "を"]
            }
            return BossQuestObjective(id: "\(prefix)-obj\(idx + 1)", label: label, keywords: kws)
        }

        let tacticChips = Array(phrases.prefix(3).map(\.german))
        return BossQuestExercise(
            title: "Boss Quest · \(section.heading)",
            scenario: module.checkpointPrompt,
            openingLine: opening,
            objectives: objectives,
            tacticChips: tacticChips.isEmpty ? [opening] : tacticChips,
            replies: replies
        )
    }

    private static func deterministicShuffle(_ items: [String], seed: Int) -> [String] {
        guard items.count > 1 else { return items }
        var arr = items
        for i in stride(from: arr.count - 1, through: 1, by: -1) {
            let j = abs(seed * 29 + i * 13) % (i + 1)
            arr.swapAt(i, j)
        }
        return arr
    }
}

// MARK: - Bundled Multi-Variation Pack & Deterministic 288-Topic Synthesizer (Option 1 + 3)

/// Loads high-craft bundled variations from `play-variations.json` (0ms startup, zero hallucinations)
/// and deterministically synthesizes 100% topic-locked variations for any remaining topic across all 288 units.
public final class PlayVariationBank: @unchecked Sendable {
    public static let shared = PlayVariationBank()

    private struct PackRoot: Decodable {
        let version: Int
        let topics: [String: TopicPack]
    }

    private struct TopicPack: Decodable {
        let step2: StepVariation?
        let step3: StepVariation?
    }

    private struct VocabPairSpec: Decodable {
        let target: String
        let english: String
    }

    private struct StepVariation: Decodable {
        let cloze: ClozeSpec?
        let builder: BuilderSpec?
        let trap: TrapSpec?
        let vocabPairs: [VocabPairSpec]?
        let story: StorySpec?
        let bossQuest: BossQuestSpec?
    }

    private struct ClozeSpec: Decodable {
        let spokenText: String
        let translation: String
        let answers: [String]
        let distractors: [String]
    }

    private struct BuilderSpec: Decodable {
        let targetSentence: String
        let englishTranslation: String
        let grammarTip: String
        let distractors: [String]
    }

    private struct TrapSpec: Decodable {
        let naturalSentence: String
        let trapSentence: String
        let explanation: String
    }

    private struct StoryOptionSpec: Decodable {
        let text: String
        let isCorrect: Bool
        let feedback: String
    }

    private struct StoryStepSpec: Decodable {
        let speaker: String?
        let isLearner: Bool?
        let line: String?
        let gloss: String?
        let choicePrompt: String?
        let options: [StoryOptionSpec]?
    }

    private struct StorySpec: Decodable {
        let title: String
        let locationTag: String
        let steps: [StoryStepSpec]
    }

    private struct BossObjectiveSpec: Decodable {
        let label: String
        let keywords: [String]
    }

    private struct BossQuestSpec: Decodable {
        let title: String
        let scenario: String
        let openingLine: String
        let objectives: [BossObjectiveSpec]
        let tacticChips: [String]
        let replies: [String]
    }

    private let topicsById: [String: TopicPack]

    public var bundledTopicIds: Set<String> {
        Set(topicsById.keys)
    }

    public init(bundle: Bundle? = nil) {
        if let url = CoreResourceBundle.url(
            forResource: "play-variations",
            withExtension: "json",
            preferredBundle: bundle
        ),
           let data = try? Data(contentsOf: url),
           let root = try? JSONDecoder().decode(PackRoot.self, from: data) {
            self.topicsById = root.topics
        } else {
            self.topicsById = [:]
        }
    }

    private func pickStepVariation(topicId: String, subStep: Int, variantOffset: Int) -> StepVariation? {
        guard let pack = topicsById[topicId] else { return nil }
        let preferStep3 = (subStep >= 3) != (variantOffset % 2 == 1)
        if preferStep3 {
            return pack.step3 ?? pack.step2
        } else {
            return pack.step2 ?? pack.step3
        }
    }

    /// Returns an instant 0ms curated variation round (from `play-variations.json` when present,
    /// or deterministically synthesized from the topic's verified Guidebook phrases & pairs).
    public func variationRound(
        for topic: PlayTopicUnit,
        kind: PlayLessonKind,
        subStep: Int,
        variantOffset: Int = 0
    ) -> PlayAIRemixRound {
        let clampedStep = min(3, max(2, subStep))
        let tier: PlaySubLessonTier = clampedStep >= 3 ? .masteryChallenge : .guidedPractice
        let packStep = pickStepVariation(topicId: topic.id, subStep: clampedStep, variantOffset: variantOffset)
        let isBundled = packStep != nil
        let sourceLabel = isBundled ? "Curated Pack · Instant" : "Topic Core · Instant"
        let vibeLabel = "\(tier.badgeTitle) · Verified"

        switch kind {
        case .audioCloze:
            let cloze: AudioClozeExercise = {
                if let spec = packStep?.cloze,
                   let built = AIPlayContentService.validateAndRepairAudioCloze(
                       spokenText: spec.spokenText,
                       translation: spec.translation,
                       answers: spec.answers,
                       distractors: spec.distractors,
                       languageId: topic.languageId
                   ) {
                    return built
                }
                return synthesizeCloze(for: topic, offset: clampedStep + variantOffset)
            }()
            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .audioCloze,
                vibe: vibeLabel,
                modelLabel: sourceLabel,
                cloze: cloze
            )

        case .sentenceBuilder:
            let builder: SentenceBuilderExercise = {
                if let spec = packStep?.builder,
                   let built = AIPlayContentService.validateAndRepairSentenceBuilder(
                       targetSentence: spec.targetSentence,
                       promptEnglish: spec.englishTranslation,
                       grammarTip: spec.grammarTip,
                       targetTokens: [],
                       distractors: spec.distractors,
                       fallbackDistractors: topic.builder.distractors + topic.matchPairs.map(\.german),
                       focusWordIndex: 1,
                       wordGlosses: [:],
                       fallbackTip: topic.builder.grammarTip,
                       languageId: topic.languageId
                   ) {
                    return built
                }
                return synthesizeBuilder(for: topic, offset: clampedStep + variantOffset)
            }()
            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .sentenceBuilder,
                vibe: vibeLabel,
                modelLabel: sourceLabel,
                builder: builder
            )

        case .vocabBlitz:
            let pairs: [MatchBlitzPair] = {
                let prefix = "\(topic.id)-cur-\(clampedStep)-\(variantOffset)"
                if let specPairs = packStep?.vocabPairs, specPairs.count >= 5 {
                    return specPairs.prefix(6).enumerated().map { idx, p in
                        MatchBlitzPair(id: "\(prefix)-p\(idx)", german: p.target, english: p.english)
                    }
                }
                // Deterministic fresh pair synthesis: mix topic Guidebook phrases with rotated matchPairs
                // so Step 2 & Step 3 teach distinct vocabulary instead of reshuffling the same 5 words.
                var combined: [MatchBlitzPair] = []
                var seen = Set<String>()
                let phrasePairs = topic.guidebook.phrases.map { ($0.german, $0.english) }
                let existingPairs = topic.matchPairs.map { ($0.german, $0.english) }
                let source = (clampedStep + variantOffset) % 2 == 0
                    ? (phrasePairs + existingPairs)
                    : (Array(existingPairs.reversed()) + phrasePairs)
                for (t, e) in source where combined.count < 5 {
                    let key = t.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !key.isEmpty, seen.insert(key).inserted else { continue }
                    combined.append(MatchBlitzPair(id: "\(prefix)-p\(combined.count)", german: t, english: e))
                }
                return combined.count >= 5
                    ? combined
                    : rotateMatchPairs(topic.matchPairs, offset: clampedStep + variantOffset, prefix: prefix)
            }()
            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .vocabBlitz,
                vibe: vibeLabel,
                modelLabel: sourceLabel,
                matchPairs: pairs
            )

        case .storyEpisode:
            let story: StoryEpisodeExercise = {
                if variantOffset > 0 && variantOffset % 3 == 2 {
                    return synthesizeStory(for: topic, offset: clampedStep + variantOffset)
                }
                if let spec = packStep?.story,
                   let built = buildStory(from: spec, idPrefix: "\(topic.id)-pack-s\(clampedStep)-\(variantOffset)") {
                    return built
                }
                return synthesizeStory(for: topic, offset: clampedStep + variantOffset)
            }()
            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .storyEpisode,
                vibe: vibeLabel,
                modelLabel: sourceLabel,
                story: story
            )

        case .bossQuest:
            let quest: BossQuestExercise = {
                if let spec = packStep?.bossQuest, spec.objectives.count >= 2 {
                    let prefix = "\(topic.id)-pack-b\(clampedStep)-\(variantOffset)"
                    return BossQuestExercise(
                        title: spec.title,
                        scenario: spec.scenario,
                        openingLine: spec.openingLine,
                        objectives: spec.objectives.prefix(3).enumerated().map { idx, o in
                            BossQuestObjective(id: "\(prefix)-obj\(idx + 1)", label: o.label, keywords: o.keywords)
                        },
                        tacticChips: spec.tacticChips.isEmpty ? topic.bossQuest.tacticChips : spec.tacticChips,
                        replies: spec.replies.isEmpty ? topic.bossQuest.replies : spec.replies
                    )
                }
                let persona = PlayNPCPersona.persona(for: topic.languageId, variantIndex: clampedStep + variantOffset)
                let prefix = "\(topic.id)-syn-b\(clampedStep)-\(variantOffset)"
                return BossQuestExercise(
                    title: "\(topic.bossQuest.title) · \(persona.name)",
                    scenario: topic.bossQuest.scenario,
                    openingLine: topic.bossQuest.openingLine,
                    objectives: topic.bossQuest.objectives.enumerated().map { idx, obj in
                        BossQuestObjective(id: "\(prefix)-obj\(idx + 1)", label: obj.label, keywords: obj.keywords)
                    },
                    tacticChips: topic.bossQuest.tacticChips,
                    replies: topic.bossQuest.replies
                )
            }()
            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .bossQuest,
                vibe: vibeLabel,
                modelLabel: sourceLabel,
                bossQuest: quest
            )

        case .bonusChest:
            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .bonusChest,
                vibe: vibeLabel,
                modelLabel: sourceLabel
            )
        }
    }

    /// Returns a 0ms curated 3-card interleaved workout pack (Listen & Catch -> Spot the Trap -> 3-Pair Recall Sprint).
    public func mixWorkoutPack(
        for topic: PlayTopicUnit,
        subStep: Int = 2,
        variantOffset: Int = 0
    ) -> PlayAIMixWorkoutPack {
        let packStep = pickStepVariation(topicId: topic.id, subStep: subStep, variantOffset: variantOffset)
        let cloze: AudioClozeExercise = {
            if let spec = packStep?.cloze,
               let built = AIPlayContentService.validateAndRepairAudioCloze(
                   spokenText: spec.spokenText,
                   translation: spec.translation,
                   answers: spec.answers,
                   distractors: spec.distractors,
                   languageId: topic.languageId
               ) {
                return built
            }
            return synthesizeCloze(for: topic, offset: subStep + variantOffset)
        }()

        let trap: SpotTheTrapExercise = {
            let langName = LearningLanguage.from(topic.languageId).name
            if let spec = packStep?.trap {
                return SpotTheTrapExercise(
                    prompt: "Spot the natural \(langName) phrasing:",
                    naturalSentence: spec.naturalSentence,
                    trapSentence: spec.trapSentence,
                    explanation: spec.explanation
                )
            }
            return SpotTheTrapExercise(
                prompt: "Spot the natural \(langName) phrasing:",
                naturalSentence: topic.guidebook.trapRight,
                trapSentence: topic.guidebook.trapWrong,
                explanation: topic.guidebook.trapReason
            )
        }()

        let rotatedPairs = rotateMatchPairs(topic.matchPairs, offset: variantOffset + 1, prefix: "\(topic.id)-mix-\(variantOffset)")
        let quickPairs = Array(rotatedPairs.prefix(3))

        return PlayAIMixWorkoutPack(
            topicId: topic.id,
            languageId: topic.languageId,
            cefrLevel: topic.level,
            modelLabel: packStep != nil ? "Curated Pack · Instant" : "Topic Core · Instant",
            isAIGenerated: packStep != nil,
            cloze: cloze,
            trap: trap,
            quickPairs: quickPairs
        )
    }

    // MARK: - Deterministic Helpers (Zero-Hallucination Guarantee for All 288 Topics)

    private func buildStory(from spec: StorySpec, idPrefix: String) -> StoryEpisodeExercise? {
        var steps: [StoryStep] = []
        var hasChoice = false
        for (idx, item) in spec.steps.enumerated() {
            if let rawOpts = item.options, rawOpts.count >= 2 {
                let opts = rawOpts.enumerated().map { oIdx, o in
                    StoryChoiceOption(id: "\(idPrefix)-s\(idx)-o\(oIdx)", text: o.text, isCorrect: o.isCorrect, feedback: o.feedback)
                }
                steps.append(StoryStep(id: "\(idPrefix)-s\(idx)", choicePrompt: item.choicePrompt ?? "Choose the most natural reply:", options: opts))
                hasChoice = true
            } else if let line = item.line, !line.isEmpty {
                steps.append(StoryStep(id: "\(idPrefix)-s\(idx)", speaker: item.speaker ?? "Partner", isLearner: item.isLearner ?? false, line: line, gloss: item.gloss))
            }
        }
        guard steps.count >= 2, hasChoice else { return nil }
        return StoryEpisodeExercise(title: spec.title, locationTag: spec.locationTag, steps: steps)
    }

    private func synthesizeCloze(for topic: PlayTopicUnit, offset: Int) -> AudioClozeExercise {
        let candidates = topic.guidebook.phrases
        if !candidates.isEmpty {
            let pick = candidates[abs(offset) % candidates.count]
            let distractorPool = topic.matchPairs.map(\.german) + topic.builder.distractors
            if let built = AIPlayContentService.validateAndRepairAudioCloze(
                spokenText: pick.german,
                translation: pick.english,
                answers: [],
                distractors: distractorPool,
                languageId: topic.languageId
            ) {
                return built
            }
        }
        return topic.cloze
    }

    private func synthesizeBuilder(for topic: PlayTopicUnit, offset: Int) -> SentenceBuilderExercise {
        let candidates = topic.guidebook.phrases
        if !candidates.isEmpty {
            let pick = candidates[abs(offset + 1) % candidates.count]
            let fallbackDistractors = topic.builder.distractors + topic.matchPairs.map(\.german)
            if let built = AIPlayContentService.validateAndRepairSentenceBuilder(
                targetSentence: pick.german,
                promptEnglish: pick.english,
                grammarTip: pick.grammarNote.isEmpty ? topic.builder.grammarTip : pick.grammarNote,
                targetTokens: [],
                distractors: topic.builder.distractors,
                fallbackDistractors: fallbackDistractors,
                focusWordIndex: 1,
                wordGlosses: topic.builder.wordGlosses,
                fallbackTip: topic.builder.grammarTip,
                languageId: topic.languageId
            ) {
                return built
            }
        }
        return topic.builder
    }

    private func synthesizeStory(for topic: PlayTopicUnit, offset: Int) -> StoryEpisodeExercise {
        let persona = PlayNPCPersona.persona(for: topic.languageId, variantIndex: offset)
        let prefix = "\(topic.id)-syn-story-\(offset)"
        let openerPhrase = topic.guidebook.phrases.isEmpty
            ? nil
            : topic.guidebook.phrases[abs(offset) % topic.guidebook.phrases.count]
        let closerPhrase = topic.guidebook.phrases.count > 1
            ? topic.guidebook.phrases[abs(offset + 1) % topic.guidebook.phrases.count]
            : nil

        let line1 = openerPhrase?.german ?? persona.greetingSample
        let gloss1 = openerPhrase?.english ?? "Warm greeting in \(persona.city)."
        let line3 = closerPhrase?.german ?? topic.story.steps.last?.line ?? persona.greetingSample
        let gloss3 = closerPhrase?.english ?? topic.story.steps.last?.gloss ?? "Natural closing reply."

        let steps: [StoryStep] = [
            StoryStep(id: "\(prefix)-s0", speaker: persona.name, isLearner: false, line: line1, gloss: gloss1),
            StoryStep(
                id: "\(prefix)-s1",
                choicePrompt: "Pick the natural phrasing for \"\(topic.guidebook.conceptHeading)\":",
                options: [
                    StoryChoiceOption(id: "\(prefix)-o0", text: topic.guidebook.trapRight, isCorrect: true, feedback: topic.guidebook.trapReason),
                    StoryChoiceOption(id: "\(prefix)-o1", text: topic.guidebook.trapWrong, isCorrect: false, feedback: topic.guidebook.trapReason)
                ]
            ),
            StoryStep(id: "\(prefix)-s2", speaker: persona.name, isLearner: false, line: line3, gloss: gloss3)
        ]

        return StoryEpisodeExercise(
            title: "\(topic.title) · \(persona.city)",
            locationTag: "\(persona.city) · \(topic.englishTitle)",
            steps: steps
        )
    }

    private func rotateMatchPairs(_ pairs: [MatchBlitzPair], offset: Int, prefix: String) -> [MatchBlitzPair] {
        guard !pairs.isEmpty else { return [] }
        let shift = abs(offset) % pairs.count
        let rotated = Array(pairs[shift...]) + Array(pairs[..<shift])
        return rotated.enumerated().map { idx, p in
            MatchBlitzPair(id: "\(prefix)-p\(idx)", german: p.german, english: p.english)
        }
    }
}

// MARK: - 5-Card Multi-Activity Lesson Session Builder

/// Assembles a guaranteed-valid, 5-card multimodal lesson session (`PlayLessonSessionDeck`)
/// weighted to each node's signature skill with progressive `1/3 Learn -> 2/3 Practice -> 3/3 Master` scaffolding.
public enum PlayLessonSessionBuilder {
    public static func buildDeck(
        topic: PlayTopicUnit,
        kind: PlayLessonKind,
        subStep: Int,
        aiRound: PlayAIRemixRound? = nil,
        variantOffset: Int = 0
    ) -> PlayLessonSessionDeck {
        let step = min(3, max(1, subStep))
        let bank = PlayVariationBank.shared
        let idPrefix = "\(topic.id)-\(kind.rawValue)-s\(step)-v\(variantOffset)"
        let showGlosses = (step == 1)
        let audioOnlyMatch = (step >= 2)

        // Gather distinct exercises for this sub-step from Core + PlayVariationBank + optional Cloud AI round
        let primaryCloze: AudioClozeExercise = {
            if let aiCloze = aiRound?.cloze { return aiCloze }
            if step == 1 { return topic.cloze }
            return bank.variationRound(for: topic, kind: .audioCloze, subStep: step, variantOffset: variantOffset).cloze ?? topic.cloze
        }()
        let secondaryCloze: AudioClozeExercise = {
            let altStep = step == 3 ? 2 : 3
            return bank.variationRound(for: topic, kind: .audioCloze, subStep: altStep, variantOffset: variantOffset + 1).cloze ?? topic.cloze
        }()

        let primaryBuilder: SentenceBuilderExercise = {
            if let aiBuilder = aiRound?.builder { return aiBuilder }
            if step == 1 { return topic.builder }
            return bank.variationRound(for: topic, kind: .sentenceBuilder, subStep: step, variantOffset: variantOffset).builder ?? topic.builder
        }()
        let secondaryBuilder: SentenceBuilderExercise = {
            let altStep = step == 3 ? 2 : 3
            return bank.variationRound(for: topic, kind: .sentenceBuilder, subStep: altStep, variantOffset: variantOffset + 1).builder ?? topic.builder
        }()

        let primaryTrap: SpotTheTrapExercise = {
            if let aiTrap = aiRound?.mixPack?.trap { return aiTrap }
            if step == 1 {
                let langName = LearningLanguage.from(topic.languageId).name
                return SpotTheTrapExercise(
                    prompt: "Spot the natural \(langName) phrasing:",
                    naturalSentence: topic.guidebook.trapRight,
                    trapSentence: topic.guidebook.trapWrong,
                    explanation: topic.guidebook.trapReason
                )
            }
            return bank.mixWorkoutPack(for: topic, subStep: step, variantOffset: variantOffset).trap
        }()

        let primaryPairs: [MatchBlitzPair] = {
            if let aiPairs = aiRound?.matchPairs, aiPairs.count >= 4 { return Array(aiPairs.prefix(5)) }
            if step == 1 { return Array(topic.matchPairs.prefix(5)) }
            let round = bank.variationRound(for: topic, kind: .vocabBlitz, subStep: step, variantOffset: variantOffset)
            return Array((round.matchPairs ?? topic.matchPairs).prefix(5))
        }()
        let secondaryPairs: [MatchBlitzPair] = {
            let altStep = step == 3 ? 2 : 3
            let round = bank.variationRound(for: topic, kind: .vocabBlitz, subStep: altStep, variantOffset: variantOffset + 1)
            return Array((round.matchPairs ?? topic.matchPairs).prefix(5))
        }()
        let audioMatchPairs = Array((step == 1 ? primaryPairs : secondaryPairs).prefix(4))

        let listenPick = buildListenPickMeaning(for: topic, step: step, variantOffset: variantOffset)
        let activeType = buildActiveTypeIt(for: topic, builder: primaryBuilder, step: step)

        let cards: [PlayActivityCard]
        switch kind {
        case .audioCloze:
            cards = [
                .listenPickMeaning(id: "\(idPrefix)-c1", exercise: listenPick),
                .audioCloze(id: "\(idPrefix)-c2", exercise: primaryCloze),
                .spotTheTrap(id: "\(idPrefix)-c3", exercise: primaryTrap),
                .vocabMatch(id: "\(idPrefix)-c4", pairs: audioMatchPairs, audioOnlyLeft: audioOnlyMatch),
                step >= 3
                    ? .activeTypeIt(id: "\(idPrefix)-c5", exercise: activeType)
                    : .audioCloze(id: "\(idPrefix)-c5", exercise: secondaryCloze)
            ]

        case .sentenceBuilder:
            cards = [
                .spotTheTrap(id: "\(idPrefix)-c1", exercise: primaryTrap),
                .sentenceBuilder(id: "\(idPrefix)-c2", exercise: primaryBuilder, showGlosses: showGlosses),
                .audioCloze(id: "\(idPrefix)-c3", exercise: primaryCloze),
                .sentenceBuilder(id: "\(idPrefix)-c4", exercise: secondaryBuilder, showGlosses: false),
                step >= 3
                    ? .activeTypeIt(id: "\(idPrefix)-c5", exercise: activeType)
                    : (step == 2
                        ? .vocabMatch(id: "\(idPrefix)-c5", pairs: audioMatchPairs, audioOnlyLeft: true)
                        : .listenPickMeaning(id: "\(idPrefix)-c5", exercise: listenPick))
            ]

        case .vocabBlitz:
            cards = [
                .vocabMatch(id: "\(idPrefix)-c1", pairs: primaryPairs, audioOnlyLeft: false),
                .listenPickMeaning(id: "\(idPrefix)-c2", exercise: listenPick),
                .vocabMatch(id: "\(idPrefix)-c3", pairs: audioMatchPairs, audioOnlyLeft: audioOnlyMatch),
                .spotTheTrap(id: "\(idPrefix)-c4", exercise: primaryTrap),
                step >= 3
                    ? .activeTypeIt(id: "\(idPrefix)-c5", exercise: activeType)
                    : .vocabMatch(id: "\(idPrefix)-c5", pairs: secondaryPairs, audioOnlyLeft: false)
            ]

        default:
            cards = [
                .listenPickMeaning(id: "\(idPrefix)-c1", exercise: listenPick),
                .spotTheTrap(id: "\(idPrefix)-c2", exercise: primaryTrap),
                .sentenceBuilder(id: "\(idPrefix)-c3", exercise: primaryBuilder, showGlosses: showGlosses),
                .vocabMatch(id: "\(idPrefix)-c4", pairs: audioMatchPairs, audioOnlyLeft: audioOnlyMatch),
                .activeTypeIt(id: "\(idPrefix)-c5", exercise: activeType)
            ]
        }

        let sourceLabel: String = {
            if let ai = aiRound, !ai.modelLabel.isEmpty { return ai.modelLabel }
            return step == 1 ? "Curated Learn Session" : "Curated Multi-Activity Pack"
        }()

        return PlayLessonSessionDeck(
            id: idPrefix,
            topicId: topic.id,
            languageId: topic.languageId,
            cefrLevel: topic.level,
            lessonKind: kind,
            subStep: step,
            sourceLabel: sourceLabel,
            cards: cards
        )
    }

    private static func buildListenPickMeaning(
        for topic: PlayTopicUnit,
        step: Int,
        variantOffset: Int
    ) -> ListenPickMeaningExercise {
        let phrases = topic.guidebook.phrases
        let targetSentence: String
        let correctEnglish: String
        let note: String

        if !phrases.isEmpty {
            let pick = phrases[abs(step - 1 + variantOffset) % phrases.count]
            targetSentence = pick.german
            correctEnglish = pick.english
            note = pick.grammarNote
        } else {
            targetSentence = topic.cloze.spokenGerman
            correctEnglish = topic.cloze.translation
            note = topic.guidebook.conceptHeading
        }

        var options: [String] = [correctEnglish]
        var seen: Set<String> = [correctEnglish.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)]

        let distractorPool: [String] =
            phrases.map(\.english)
            + [topic.cloze.translation, topic.builder.promptEnglish]
            + topic.matchPairs.map(\.english)
            + [
                "Excuse me, where is the train station?",
                "I would like to pay separately, please.",
                "We are meeting tomorrow morning at nine."
            ]

        for candidate in distractorPool where options.count < 3 {
            let clean = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            let norm = clean.lowercased()
            guard !clean.isEmpty, seen.insert(norm).inserted else { continue }
            options.append(clean)
        }

        let shuffled = deterministicShuffleStrings(options, seed: targetSentence.count + step * 17 + variantOffset * 7)
        return ListenPickMeaningExercise(
            spokenTarget: targetSentence,
            correctMeaning: correctEnglish,
            options: shuffled,
            grammarNote: note.isEmpty ? topic.guidebook.conceptHeading : note
        )
    }

    private static func buildActiveTypeIt(
        for topic: PlayTopicUnit,
        builder: SentenceBuilderExercise,
        step: Int
    ) -> ActiveTypeItExercise {
        let firstToken = builder.targetTokens.first
        return ActiveTypeItExercise(
            promptEnglish: builder.promptEnglish,
            expectedTarget: builder.spokenGerman,
            hintPrefix: step <= 2 ? firstToken : nil,
            grammarTip: builder.grammarTip.isEmpty ? topic.guidebook.conceptHeading : builder.grammarTip
        )
    }

    private static func deterministicShuffleStrings(_ items: [String], seed: Int) -> [String] {
        guard items.count > 1 else { return items }
        var arr = items
        for i in stride(from: arr.count - 1, through: 1, by: -1) {
            let j = abs(seed * 31 + i * 13) % (i + 1)
            arr.swapAt(i, j)
        }
        return arr
    }
}
