import Foundation

public struct ExportedAudioCorpusClip: Codable, Equatable, Sendable {
    public let trackId: String
    public let category: String
    public let text: String
    public let contentHash: String

    public init(trackId: String, category: String, text: String, contentHash: String) {
        self.trackId = trackId
        self.category = category
        self.text = text
        self.contentHash = contentHash
    }
}

public struct ExportedAudioCorpusPayload: Codable, Equatable, Sendable {
    public let languageId: String
    public let clipCount: Int
    public let clips: [ExportedAudioCorpusClip]

    public init(languageId: String, clips: [ExportedAudioCorpusClip]) {
        self.languageId = languageId
        self.clipCount = clips.count
        self.clips = clips
    }
}

/// Deterministically extracts every spoken target-language phrase and word used across
/// Play Path (all CEFR A1–C2 topics, lessons, stories, guidebook, match pairs, boss quest)
/// and Practice Lounge (Funny Readings + tap-words, Audio Bingo, Crosswords, Connections,
/// Mad Libs choices, and Words Bank) so offline Studio Audio Packs achieve ~100% hash match.
public enum PlayAudioCorpusExporter {
    public static func exportCorpus(
        languageId: String,
        courses: [IntensiveCourse],
        levels: [CEFRLevel] = CEFRLevel.allCases,
        includeWordTiles: Bool = false
    ) -> ExportedAudioCorpusPayload {
        let lang = LearningLanguage.normalize(languageId)
        var seenHashes = Set<String>()
        var clips: [ExportedAudioCorpusClip] = []

        func add(trackId: String, category: String, rawText: String?) {
            guard let raw = rawText?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return }
            let spoken = NativeAudioEngine.sanitizeToTargetLanguage(raw, languageId: lang)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !spoken.isEmpty else { return }
            // Skip single punctuation or 1-letter artifacts
            guard spoken.unicodeScalars.contains(where: { CharacterSet.alphanumerics.contains($0) }) else { return }
            if lang != "japanese" && spoken.count < 2 { return }

            let hash = StudioAudioPackManager.contentHash(text: spoken, languageId: lang)
            guard seenHashes.insert(hash).inserted else { return }
            clips.append(ExportedAudioCorpusClip(
                trackId: trackId,
                category: category,
                text: spoken,
                contentHash: hash
            ))
        }

        // 1. Play Path topics across requested CEFR levels (A1–C2)
        for level in levels {
            let levelTopics = PlayCatalogService.topics(for: lang, level: level, courses: courses)
            let course = courses.first(where: {
                LearningLanguage.normalize($0.languageId) == lang && $0.level == level
            })

            for topic in levelTopics {
                // Core topic exercises
                add(trackId: "play:\(topic.id):cloze", category: "unit_listening", rawText: topic.cloze.spokenGerman)
                add(trackId: "play:\(topic.id):builder", category: "unit_listening", rawText: topic.builder.spokenGerman)

                for (pIdx, phrase) in topic.guidebook.phrases.enumerated() {
                    add(trackId: "play:\(topic.id):gb-\(pIdx + 1)", category: "unit_listening", rawText: phrase.german)
                }

                for (mIdx, pair) in topic.matchPairs.enumerated() {
                    add(trackId: "play:\(topic.id):pair-\(mIdx + 1)", category: "key_vocab", rawText: pair.german)
                }

                for (sIdx, step) in topic.story.steps.enumerated() {
                    add(trackId: "play:\(topic.id):story-\(sIdx + 1)", category: "funny_reading", rawText: step.line)
                    for (oIdx, opt) in step.options.enumerated() {
                        add(trackId: "play:\(topic.id):story-\(sIdx + 1)-opt-\(oIdx + 1)", category: "unit_listening", rawText: opt.text)
                    }
                }

                add(trackId: "play:\(topic.id):boss-open", category: "unit_listening", rawText: topic.bossQuest.openingLine)
                for (rIdx, reply) in topic.bossQuest.replies.enumerated() {
                    add(trackId: "play:\(topic.id):boss-rep-\(rIdx + 1)", category: "unit_listening", rawText: reply)
                }

                // Deterministic Lesson Session Decks across kinds & steps 1..3
                let deckKinds: [PlayLessonKind] = [.audioCloze, .sentenceBuilder, .vocabBlitz]
                for kind in deckKinds {
                    for step in 1...3 {
                        let deck = PlayTemplateEngine.buildDeck(
                            topic: topic,
                            kind: kind,
                            subStep: step,
                            levelTopics: levelTopics,
                            course: course
                        )
                        for (cIdx, card) in deck.cards.enumerated() {
                            let prefix = "play:\(topic.id):\(kind.rawValue)-s\(step)-c\(cIdx + 1)"
                            switch card {
                            case .newWordIntro(_, let ex):
                                add(trackId: prefix, category: "unit_listening", rawText: ex.spokenTarget)
                                if includeWordTiles {
                                    for (tIdx, tok) in ex.tokens.enumerated() {
                                        add(trackId: "\(prefix)-t\(tIdx)", category: "key_vocab", rawText: tok.text)
                                    }
                                }
                            case .completeChat(_, let ex):
                                add(trackId: "\(prefix)-in", category: "unit_listening", rawText: ex.incomingLine)
                                if ex.choices.indices.contains(ex.correctIndex) {
                                    add(trackId: "\(prefix)-ans", category: "unit_listening", rawText: ex.choices[ex.correctIndex])
                                }
                            case .tapWhatYouHear(_, let ex):
                                add(trackId: prefix, category: "unit_listening", rawText: ex.spokenTarget)
                            case .fillInTheBlank(_, let ex):
                                if ex.choices.indices.contains(ex.correctIndex) {
                                    let full = [ex.beforeBlank, ex.choices[ex.correctIndex], ex.afterBlank]
                                        .filter { !$0.isEmpty }
                                        .joined(separator: " ")
                                    add(trackId: prefix, category: "unit_listening", rawText: full)
                                }
                            case .spotTheTrap(_, let ex):
                                add(trackId: prefix, category: "unit_listening", rawText: ex.naturalSentence)
                            case .vocabMatch(_, let pairs, _):
                                for (pIdx, pair) in pairs.enumerated() {
                                    add(trackId: "\(prefix)-p\(pIdx)", category: "key_vocab", rawText: pair.german)
                                }
                            case .translateToTarget(_, let ex, _):
                                add(trackId: prefix, category: "unit_listening", rawText: ex.expectedTarget)
                            case .activeTypeIt(_, let ex):
                                add(trackId: prefix, category: "unit_listening", rawText: ex.expectedTarget)
                            case .storyContinuation(_, let ex):
                                for (tIdx, turn) in ex.openingTurns.enumerated() {
                                    add(trackId: "\(prefix)-o\(tIdx)", category: "funny_reading", rawText: turn.targetText)
                                }
                                if ex.choices.indices.contains(ex.correctIndex) {
                                    add(trackId: "\(prefix)-c", category: "unit_listening", rawText: ex.choices[ex.correctIndex])
                                }
                                if let closing = ex.closingTurn {
                                    add(trackId: "\(prefix)-end", category: "funny_reading", rawText: closing.targetText)
                                }
                            case .listenPickMeaning(_, let ex):
                                add(trackId: prefix, category: "unit_listening", rawText: ex.spokenTarget)
                            case .audioCloze(_, let ex):
                                add(trackId: prefix, category: "unit_listening", rawText: ex.spokenGerman)
                            case .sentenceBuilder(_, let ex, _):
                                add(trackId: prefix, category: "unit_listening", rawText: ex.spokenGerman)
                            }
                        }
                    }
                }
            }

            // 2. Practice Lounge Audio Bingo boards for this CEFR level (multiple seeds)
            for seed in [0, 3, 6, 9, 12] {
                let board = PracticeLoungeEngine.buildBingoBoard(
                    languageId: lang,
                    cefrLevel: level,
                    topics: levelTopics,
                    mistakes: [],
                    savedWords: [],
                    stealthEnabled: false,
                    gridSize: 3,
                    seed: seed
                )
                for (tIdx, tile) in board.tiles.enumerated() {
                    add(trackId: "bingo:\(lang)-\(level.rawValue)-s\(seed)-\(tIdx)", category: "unit_listening", rawText: tile.spokenSentence)
                    add(trackId: "bingo-w:\(lang)-\(level.rawValue)-s\(seed)-\(tIdx)", category: "key_vocab", rawText: tile.word)
                }
            }
        }

        // 3. Practice Lounge Curated Catalog (Funny Readings + tap-words, Crosswords, Connections, Mad Libs choices)
        let lounge = PracticeLoungeCatalogService.shared
        for episode in lounge.funnyReadings(for: lang) {
            add(trackId: "story:\(episode.id)", category: "funny_reading", rawText: episode.spokenFullText)
            for (pIdx, para) in episode.paragraphs.enumerated() {
                for (tIdx, tok) in para.enumerated() {
                    add(trackId: "story-w:\(episode.id):\(pIdx)-\(tIdx)", category: "key_vocab", rawText: tok.baseWord)
                }
            }
        }
        for cw in lounge.crosswords(for: lang) {
            for (cIdx, clue) in cw.clues.enumerated() {
                add(trackId: "crossword:\(cw.id):\(cIdx + 1)", category: "crossword_clue", rawText: clue.spokenTarget)
            }
        }
        for conn in lounge.connections(for: lang) {
            for (gIdx, grp) in conn.groups.enumerated() {
                for (wIdx, word) in grp.words.enumerated() {
                    add(trackId: "conn:\(conn.id):\(gIdx + 1)-\(wIdx + 1)", category: "connection_word", rawText: word)
                }
            }
        }
        for ml in lounge.madLibs(for: lang) {
            for (bIdx, slot) in ml.slots.enumerated() {
                for (cIdx, choice) in slot.choices.enumerated() {
                    add(trackId: "madlib:\(ml.id):\(bIdx + 1)-\(cIdx + 1)", category: "key_vocab", rawText: choice.word)
                }
            }
        }

        return ExportedAudioCorpusPayload(languageId: lang, clips: clips)
    }
}
