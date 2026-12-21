import Foundation

/// Safe, crash-free loader for the bundled Practice Lounge offline catalog (`practice-lounge-catalog.json`).
/// Resolves via `CoreResourceBundle` and accepts `bundle: Bundle? = nil` (never touches `Bundle.module`).
public final class PracticeLoungeCatalogService: Sendable {
    public static let shared = PracticeLoungeCatalogService()

    public let catalog: PracticeLoungeCatalog

    public init(bundle: Bundle? = nil) {
        if let url = CoreResourceBundle.url(
            forResource: "practice-lounge-catalog",
            withExtension: "json",
            preferredBundle: bundle
        ),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(PracticeLoungeCatalog.self, from: data) {
            self.catalog = decoded
        } else {
            self.catalog = PracticeLoungeCatalog()
        }
    }

    public func crosswords(for languageId: String) -> [CrosswordPuzzle] {
        let norm = LearningLanguage.normalize(languageId)
        return catalog.crosswords.filter { $0.languageId == norm }
    }

    public func connections(for languageId: String) -> [ConnectionsPuzzle] {
        let norm = LearningLanguage.normalize(languageId)
        return catalog.connections.filter { $0.languageId == norm }
    }

    public func funnyReadings(for languageId: String) -> [FunnyReadingEpisode] {
        let norm = LearningLanguage.normalize(languageId)
        return catalog.funnyReadings.filter { $0.languageId == norm }
    }

    public func madLibs(for languageId: String) -> [MadLibTemplate] {
        let norm = LearningLanguage.normalize(languageId)
        return catalog.madLibs.filter { $0.languageId == norm }
    }

    /// Selects the closest-level item not recently completed (deterministic rotation when all seen).
    public func pickCrossword(
        languageId: String,
        level: CEFRLevel,
        excluding completedIds: Set<String> = [],
        rotation: Int = 0
    ) -> CrosswordPuzzle? {
        pickBest(from: crosswords(for: languageId), level: level, excluding: completedIds, rotation: rotation, id: \.id, levelOf: \.cefrLevel)
    }

    public func pickConnections(
        languageId: String,
        level: CEFRLevel,
        excluding completedIds: Set<String> = [],
        rotation: Int = 0
    ) -> ConnectionsPuzzle? {
        pickBest(from: connections(for: languageId), level: level, excluding: completedIds, rotation: rotation, id: \.id, levelOf: \.cefrLevel)
    }

    public func pickFunnyReading(
        languageId: String,
        level: CEFRLevel,
        excluding completedIds: Set<String> = [],
        rotation: Int = 0
    ) -> FunnyReadingEpisode? {
        pickBest(from: funnyReadings(for: languageId), level: level, excluding: completedIds, rotation: rotation, id: \.id, levelOf: \.cefrLevel)
    }

    public func pickMadLib(
        languageId: String,
        level: CEFRLevel,
        rotation: Int = 0
    ) -> MadLibTemplate? {
        pickBest(from: madLibs(for: languageId), level: level, excluding: [], rotation: rotation, id: \.id, levelOf: \.cefrLevel)
    }

    private func pickBest<T>(
        from items: [T],
        level: CEFRLevel,
        excluding completedIds: Set<String>,
        rotation: Int,
        id: (T) -> String,
        levelOf: (T) -> CEFRLevel
    ) -> T? {
        guard !items.isEmpty else { return nil }
        let targetIndex = CEFRLevel.allCases.firstIndex(of: level) ?? 0
        let sorted = items.sorted { lhs, rhs in
            let lUnseen = !completedIds.contains(id(lhs))
            let rUnseen = !completedIds.contains(id(rhs))
            if lUnseen != rUnseen { return lUnseen }
            let lDist = abs((CEFRLevel.allCases.firstIndex(of: levelOf(lhs)) ?? 0) - targetIndex)
            let rDist = abs((CEFRLevel.allCases.firstIndex(of: levelOf(rhs)) ?? 0) - targetIndex)
            if lDist != rDist { return lDist < rDist }
            return id(lhs) < id(rhs)
        }
        return sorted[abs(rotation) % sorted.count]
    }
}
