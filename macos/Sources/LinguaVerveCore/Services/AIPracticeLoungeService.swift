import Foundation

/// Optional AI generator for fresh Practice Lounge Funny Graded Readings and Word Connections.
/// Enforces MEM-002 (skips on-device Apple Intelligence 3B for long-form JSON generation) and
/// guarantees strict schema validation + calm offline fallback.
public enum PracticeAIGenerationResult<T: Sendable>: Sendable {
    case generated(T)
    case fallbackToOffline(reason: String)
}

public struct AIPracticeLoungeService: Sendable {
    private let aiClient: AIClientService

    public init(aiClient: AIClientService = AIClientService()) {
        self.aiClient = aiClient
    }

    public static func canGenerateLongForm(with config: AIProviderConfig) -> Bool {
        guard config.isReady else { return false }
        // MEM-002: reserve Apple Intelligence 3B for fast Boss Quest replies & micro-corrections.
        if config.provider.isOnDeviceApple { return false }
        return true
    }

    public func generateFunnyReading(
        languageId: String,
        cefrLevel: CEFRLevel,
        weakWords: [String] = [],
        config: AIProviderConfig
    ) async -> PracticeAIGenerationResult<FunnyReadingEpisode> {
        let normLang = LearningLanguage.normalize(languageId)
        if !config.isReady {
            return .fallbackToOffline(reason: "Connect a Local or Cloud AI provider to generate fresh stories. Showing curated story instead.")
        }
        if config.provider.isOnDeviceApple {
            return .fallbackToOffline(reason: "Apple Intelligence 3B is reserved for fast live replies; showing a curated offline story.")
        }

        let langName = LearningLanguage.from(normLang).name
        let weakClause = weakWords.isEmpty
            ? "No specific weak words required."
            : "Naturally weave in these vocabulary words: \(weakWords.prefix(3).joined(separator: ", "))."

        let system = """
        You are a warm, witty language-learning story writer. Output ONLY raw valid JSON matching the requested schema. No markdown fences or prose outside JSON.
        """
        let user = """
        Write a short, charming, genuinely funny cultural micro-story in \(langName) at CEFR \(cefrLevel.rawValue).
        \(weakClause)
        Schema:
        {
          "title": "Story title in \(langName)",
          "englishTitle": "English title",
          "summary": "1-sentence teaser in English",
          "paragraphs": [
            [
              { "text": "word", "gloss": "short English meaning", "baseWord": "dictionary form" }
            ]
          ],
          "questions": [
            {
              "question": "Light comprehension question in English",
              "options": ["Option A", "Option B", "Option C"],
              "correctIndex": 0,
              "culturalNote": "1-sentence friendly cultural or grammar takeaway"
            }
          ]
        }
        Rules: 2 to 3 short paragraphs (8-16 tokens each). Exactly 2 questions with 3 options each.
        """

        guard let raw = try? await aiClient.chat(
            config: config,
            messages: [
                AIChatMessage(role: "system", content: system),
                AIChatMessage(role: "user", content: user)
            ]
        ),
              let decoded: RawFunnyReading = AIExamGeneratorService.decodeJSONObject(from: raw),
              let episode = Self.validateFunnyReading(decoded, languageId: normLang, cefrLevel: cefrLevel, weakWords: weakWords)
        else {
            return .fallbackToOffline(reason: "Couldn't generate a fresh AI story right now — showing a curated offline story instead.")
        }

        return .generated(episode)
    }

    public func generateConnections(
        languageId: String,
        cefrLevel: CEFRLevel,
        config: AIProviderConfig
    ) async -> PracticeAIGenerationResult<ConnectionsPuzzle> {
        let normLang = LearningLanguage.normalize(languageId)
        if !config.isReady {
            return .fallbackToOffline(reason: "Connect a Local or Cloud AI provider to generate fresh Connections. Showing curated board instead.")
        }
        if config.provider.isOnDeviceApple {
            return .fallbackToOffline(reason: "Apple Intelligence 3B is reserved for fast live replies; showing a curated offline puzzle.")
        }

        let langName = LearningLanguage.from(normLang).name
        let system = "You are a clever linguistic puzzle designer. Output ONLY raw valid JSON with no markdown fences."
        let user = """
        Create a 16-word Connections puzzle in \(langName) at CEFR \(cefrLevel.rawValue).
        Schema:
        {
          "title": "Short evocative puzzle title",
          "subtitle": "1-line teaser",
          "groups": [
            { "tier": 0, "title": "Category name", "explanation": "Short English note", "words": ["w1","w2","w3","w4"] }
          ]
        }
        Rules: EXACTLY 4 groups with tiers 0, 1, 2, 3. Each group has EXACTLY 4 words. All 16 words MUST be unique.
        """

        guard let raw = try? await aiClient.chat(
            config: config,
            messages: [
                AIChatMessage(role: "system", content: system),
                AIChatMessage(role: "user", content: user)
            ]
        ),
              let decoded: RawConnections = AIExamGeneratorService.decodeJSONObject(from: raw),
              let puzzle = Self.validateConnections(decoded, languageId: normLang, cefrLevel: cefrLevel)
        else {
            return .fallbackToOffline(reason: "Couldn't validate a fresh AI Connections board — showing a curated offline board instead.")
        }

        return .generated(puzzle)
    }

    // MARK: - Strict Schema Validation

    private struct RawToken: Decodable {
        let text: String?
        let gloss: String?
        let baseWord: String?
    }

    private struct RawQuestion: Decodable {
        let question: String?
        let options: [String]?
        let correctIndex: Int?
        let culturalNote: String?
    }

    private struct RawFunnyReading: Decodable {
        let title: String?
        let englishTitle: String?
        let summary: String?
        let paragraphs: [[RawToken]]?
        let questions: [RawQuestion]?
    }

    private struct RawConnGroup: Decodable {
        let tier: Int?
        let title: String?
        let explanation: String?
        let words: [String]?
    }

    private struct RawConnections: Decodable {
        let title: String?
        let subtitle: String?
        let groups: [RawConnGroup]?
    }

    private static func validateFunnyReading(
        _ raw: RawFunnyReading,
        languageId: String,
        cefrLevel: CEFRLevel,
        weakWords: [String]
    ) -> FunnyReadingEpisode? {
        guard let title = raw.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
              let englishTitle = raw.englishTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !englishTitle.isEmpty,
              let rawParas = raw.paragraphs, rawParas.count >= 2,
              let rawQs = raw.questions, rawQs.count >= 2
        else { return nil }

        let weakSet = Set(weakWords.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        var paragraphs: [[StoryGlossToken]] = []
        for para in rawParas {
            let tokens = para.compactMap { t -> StoryGlossToken? in
                guard let text = t.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty,
                      let gloss = t.gloss?.trimmingCharacters(in: .whitespacesAndNewlines), !gloss.isEmpty else {
                    return nil
                }
                let base = t.baseWord?.trimmingCharacters(in: .whitespacesAndNewlines)
                let isWeak = weakSet.contains(text.lowercased()) || (base.map { weakSet.contains($0.lowercased()) } ?? false)
                return StoryGlossToken(text: text, gloss: gloss, baseWord: base, isWeakWord: isWeak)
            }
            if tokens.count >= 5 { paragraphs.append(tokens) }
        }
        guard paragraphs.count >= 2 else { return nil }

        var questions: [StoryCheckQuestion] = []
        for q in rawQs.prefix(3) {
            guard let prompt = q.question?.trimmingCharacters(in: .whitespacesAndNewlines), !prompt.isEmpty,
                  let options = q.options?.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }).filter({ !$0.isEmpty }),
                  options.count >= 2,
                  let idx = q.correctIndex, options.indices.contains(idx) else {
                continue
            }
            questions.append(StoryCheckQuestion(
                question: prompt,
                options: options,
                correctIndex: idx,
                culturalNote: q.culturalNote?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            ))
        }
        guard questions.count >= 2 else { return nil }

        return FunnyReadingEpisode(
            id: "ai-story-\(languageId)-\(UUID().uuidString.prefix(8))",
            languageId: languageId,
            cefrLevel: cefrLevel,
            title: title,
            englishTitle: englishTitle,
            badge: "\(cefrLevel.rawValue) AI Story · 2 min read",
            summary: raw.summary?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Freshly drafted cozy story.",
            paragraphs: paragraphs,
            questions: questions,
            source: .aiGenerated
        )
    }

    private static func validateConnections(
        _ raw: RawConnections,
        languageId: String,
        cefrLevel: CEFRLevel
    ) -> ConnectionsPuzzle? {
        guard let title = raw.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
              let rawGroups = raw.groups, rawGroups.count == 4 else { return nil }

        var groups: [ConnectionsGroup] = []
        for (idx, g) in rawGroups.enumerated() {
            guard let gTitle = g.title?.trimmingCharacters(in: .whitespacesAndNewlines), !gTitle.isEmpty,
                  let words = g.words?.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }).filter({ !$0.isEmpty }),
                  words.count == 4 else {
                return nil
            }
            groups.append(ConnectionsGroup(
                tier: g.tier ?? idx,
                title: gTitle,
                explanation: g.explanation?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                words: words
            ))
        }

        let puzzle = ConnectionsPuzzle(
            id: "ai-conn-\(languageId)-\(UUID().uuidString.prefix(8))",
            languageId: languageId,
            cefrLevel: cefrLevel,
            title: title,
            subtitle: raw.subtitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Fresh AI-crafted linguistic connections",
            groups: groups,
            source: .aiGenerated
        )
        return PracticeLoungeEngine.validateConnections(puzzle).isEmpty ? puzzle : nil
    }
}
