import Foundation

public enum GenderAnchor: String, Codable, Equatable, Hashable, Sendable {
    case masculine
    case feminine
    case neuter
    case none

    public func badge(languageId: String) -> String {
        if languageId == "french" {
            switch self {
            case .masculine: return "LE (Masc)"
            case .feminine: return "LA (Fem)"
            case .neuter, .none: return "Anchor"
            }
        }
        switch self {
        case .masculine: return "DER (Masc)"
        case .feminine: return "DIE (Fem)"
        case .neuter: return "DAS (Neut)"
        case .none: return "Anchor"
        }
    }
}

public struct MemoryPalaceStation: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: Int { index }
    public let index: Int
    public let xPercent: Double
    public let yPercent: Double
    public let iconName: String
    public let defaultLocus: String
    public var customLocus: String?
    public let term: String
    public let translation: String
    public let pronunciation: String?
    public let trapNote: String?
    public let genderAnchor: GenderAnchor
    public let acousticKeyword: String
    public let mnemonicScene: String
    public var strength: Int

    public var displayLocus: String {
        if let custom = customLocus?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        return defaultLocus
    }
}

public struct MemoryPalaceDeck: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let languageId: String
    public var stations: [MemoryPalaceStation]
}

public enum MemoryPalaceService {
    private struct SlotBlueprint {
        let index: Int
        let x: Double
        let y: Double
        let icon: String
        let locus: String
    }

    private static let clockwiseSlots: [SlotBlueprint] = [
        SlotBlueprint(index: 1, x: 0.18, y: 0.72, icon: "door.left.hand.open", locus: "1. Front Doorway"),
        SlotBlueprint(index: 2, x: 0.18, y: 0.27, icon: "hanger", locus: "2. Coat Rack"),
        SlotBlueprint(index: 3, x: 0.50, y: 0.24, icon: "sink.fill", locus: "3. Kitchen Counter"),
        SlotBlueprint(index: 4, x: 0.82, y: 0.27, icon: "window.vertical.open", locus: "4. Tall Window"),
        SlotBlueprint(index: 5, x: 0.82, y: 0.70, icon: "lamp.floor.fill", locus: "5. Corner Lamp"),
        SlotBlueprint(index: 6, x: 0.50, y: 0.75, icon: "books.vertical.fill", locus: "6. Bookshelf"),
    ]

    public static func detectGenderAnchor(term: String, languageId: String) -> GenderAnchor {
        let lower = term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if languageId == "german" {
            if lower.hasPrefix("der ") { return .masculine }
            if lower.hasPrefix("die ") { return .feminine }
            if lower.hasPrefix("das ") { return .neuter }
        } else if languageId == "french" {
            if lower.hasPrefix("le ") || lower.hasPrefix("un ") { return .masculine }
            if lower.hasPrefix("la ") || lower.hasPrefix("une ") { return .feminine }
        }
        return .none
    }

    public static func buildUnitPalace(
        unitId: String,
        unitTitle: String,
        languageId: String,
        vocabCards: [UnitVocabCard]
    ) -> MemoryPalaceDeck {
        let slice = Array(vocabCards.prefix(clockwiseSlots.count))
        let stations = slice.enumerated().map { idx, card -> MemoryPalaceStation in
            let slot = clockwiseSlots[idx]
            let gender = detectGenderAnchor(term: card.term, languageId: languageId)
            let genderCue: String = {
                switch gender {
                case .masculine: return "glowing blue steel shield"
                case .feminine: return "giant glowing rose"
                case .neuter: return "floating emerald crystal"
                case .none: return "vivid spotlight"
                }
            }()
            let spotName = slot.locus.components(separatedBy: ". ").last ?? slot.locus
            return MemoryPalaceStation(
                index: slot.index,
                xPercent: slot.x,
                yPercent: slot.y,
                iconName: slot.icon,
                defaultLocus: slot.locus,
                customLocus: nil,
                term: card.term,
                translation: card.meaning,
                pronunciation: card.pronunciation,
                trapNote: nil,
                genderAnchor: gender,
                acousticKeyword: card.pronunciation ?? card.term,
                mnemonicScene: "At \(spotName), picture \"\(card.meaning)\" paired with a \(genderCue). Say aloud: \"\(card.example)\"",
                strength: 0
            )
        }
        return MemoryPalaceDeck(
            id: "palace-unit-\(unitId)",
            title: "\(unitTitle) — Memory Room",
            languageId: languageId,
            stations: stations
        )
    }

    public static func buildFalseFriendsPalace(items: [FalseFriendItem]) -> MemoryPalaceDeck {
        let slice = Array(items.prefix(clockwiseSlots.count))
        let stations = slice.enumerated().map { idx, item -> MemoryPalaceStation in
            let slot = clockwiseSlots[idx]
            let gender = detectGenderAnchor(term: item.word, languageId: item.languageId)
            let spotName = slot.locus.components(separatedBy: ". ").last ?? slot.locus
            return MemoryPalaceStation(
                index: slot.index,
                xPercent: slot.x,
                yPercent: slot.y,
                iconName: slot.icon,
                defaultLocus: slot.locus,
                customLocus: nil,
                term: item.word,
                translation: item.actualMeaning,
                pronunciation: nil,
                trapNote: "NOT \(item.confusedWith)",
                genderAnchor: gender,
                acousticKeyword: item.confusedWith,
                mnemonicScene: "At \(spotName): \(item.memoryHack)",
                strength: 0
            )
        }
        return MemoryPalaceDeck(
            id: "palace-hall-of-traps",
            title: "Hall of Traps — False Friends Memory Palace",
            languageId: slice.first?.languageId ?? "german",
            stations: stations
        )
    }
}
