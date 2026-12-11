import Foundation

public struct FormulaToken: Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let text: String
    public let role: String
    public let tone: VisualTone
    public let connector: String?

    public init(id: String = UUID().uuidString, text: String, role: String, tone: VisualTone, connector: String? = nil) {
        self.id = id
        self.text = text
        self.role = role
        self.tone = tone
        self.connector = connector
    }
}

public struct FormulaBranch: Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let tokens: [FormulaToken]

    public init(id: String = UUID().uuidString, tokens: [FormulaToken]) {
        self.id = id
        self.tokens = tokens
    }
}

public enum DiffSegmentKind: String, Equatable, Hashable, Sendable {
    case equal
    case removed
    case added
}

public struct DiffSegment: Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let kind: DiffSegmentKind
    public let text: String

    public init(id: String = UUID().uuidString, kind: DiffSegmentKind, text: String) {
        self.id = id
        self.kind = kind
        self.text = text
    }
}

public enum ExplanationVisualParser {
    private static let japaneseParticles: Set<String> = [
        "は", "が", "を", "に", "で", "の", "か", "へ", "と", "から", "まで", "も"
    ]

    public static func classifyFormulaToken(_ raw: String) -> (role: String, tone: VisualTone) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        if lower.contains("nicht") || lower.contains("kein") || lower.contains("negat")
            || matchesWord(lower, ["ne", "pas", "not"])
            || trimmed.contains("じゃありません") || trimmed.contains("ない")
        {
            return ("Negation", .rose)
        }

        if lower.contains("partizip") || lower.contains("infinitiv") || lower.contains("infinitive")
            || lower.contains("v-end") || lower.contains("end-verb") || lower.contains("past participle")
        {
            return ("End Verb", .emerald)
        }

        if matchesWord(lower, ["verb", "v2", "aux", "modal", "copula", "sein", "haben", "werden", "être", "avoir", "do", "does", "did", "will", "would"])
            || trimmed.contains("です") || trimmed.contains("ます") || trimmed.contains("ている")
        {
            return ("Verb", .amber)
        }

        if matchesWord(lower, ["akkusativ", "akk", "dativ", "dat", "genitiv", "gen", "nominativ", "nom", "tekamolo", "time", "manner", "place", "prep"]) {
            return ("Case / Mod", .indigo)
        }

        if japaneseParticles.contains(trimmed)
            || matchesWord(lower, ["particle", "marker", "zu", "que", "qui", "weil", "dass", "obwohl", "wenn"])
        {
            return ("Particle", .teal)
        }

        if (trimmed.hasPrefix("[") && trimmed.hasSuffix("]"))
            || matchesWord(lower, ["subject", "topic", "noun", "pronoun", "object", "person", "clause"])
        {
            return ("Slot", .sky)
        }

        return ("Element", .neutral)
    }

    private static func matchesWord(_ lower: String, _ words: [String]) -> Bool {
        let components = lower.components(separatedBy: CharacterSet.alphanumerics.inverted)
        for word in words where components.contains(word) {
            return true
        }
        return false
    }

    public static func parseFormulaBranches(_ formula: String) -> [FormulaBranch] {
        let trimmed = formula.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let rawBranches = trimmed
            .components(separatedBy: "|")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return rawBranches.enumerated().map { bIdx, branch in
            let parts = splitBranchWithConnectors(branch)
            var tokens: [FormulaToken] = []

            if parts.count == 1, let single = parts.first?.text {
                let words = single.split(whereSeparator: \.isWhitespace).map(String.init)
                let hasJapaneseParticle = words.contains { japaneseParticles.contains($0) }
                if hasJapaneseParticle && words.count > 1 {
                    for (wIdx, word) in words.enumerated() {
                        let (role, tone) = classifyFormulaToken(word)
                        tokens.append(
                            FormulaToken(
                                id: "b\(bIdx)-t\(wIdx)",
                                text: word,
                                role: role,
                                tone: tone,
                                connector: wIdx < words.count - 1 ? "+" : nil
                            )
                        )
                    }
                    return FormulaBranch(id: "branch-\(bIdx)", tokens: tokens)
                }
            }

            for (tIdx, part) in parts.enumerated() {
                let (role, tone) = classifyFormulaToken(part.text)
                tokens.append(
                    FormulaToken(
                        id: "b\(bIdx)-t\(tIdx)",
                        text: part.text,
                        role: role,
                        tone: tone,
                        connector: part.connector
                    )
                )
            }

            return FormulaBranch(id: "branch-\(bIdx)", tokens: tokens)
        }
    }

    private static func splitBranchWithConnectors(_ branch: String) -> [(text: String, connector: String?)] {
        let normalized = branch
            .replacingOccurrences(of: " -> ", with: " → ")
            .replacingOccurrences(of: "->", with: " → ")

        var results: [(text: String, connector: String?)] = []
        var current = ""

        for ch in normalized {
            if ch == "+" || ch == "→" {
                let piece = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !piece.isEmpty {
                    results.append((piece, String(ch)))
                }
                current = ""
            } else {
                current.append(ch)
            }
        }
        let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty {
            results.append((tail, nil))
        }
        return results
    }

    private static func isMostlyCJK(_ text: String) -> Bool {
        let nonSpace = text.filter { !$0.isWhitespace }
        guard !nonSpace.isEmpty else { return false }
        let cjkCount = nonSpace.unicodeScalars.filter { scalar in
            (0x3040...0x30FF).contains(scalar.value) || (0x3400...0x9FFF).contains(scalar.value)
        }.count
        return Double(cjkCount) >= Double(nonSpace.count) * 0.4
    }

    private static func tokenizeForDiff(_ text: String) -> [String] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        if isMostlyCJK(trimmed) && !trimmed.contains(" ") {
            return trimmed.map { String($0) }
        }
        return trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    public static func computeWordDiff(original: String, corrected: String) -> [DiffSegment] {
        let a = tokenizeForDiff(original)
        let b = tokenizeForDiff(corrected)
        let joiner = (isMostlyCJK(original + corrected) && !original.contains(" ") && !corrected.contains(" ")) ? "" : " "

        let m = a.count
        let n = b.count
        if m == 0 && n == 0 { return [] }
        if m == 0 { return [DiffSegment(id: "d0", kind: .added, text: b.joined(separator: joiner))] }
        if n == 0 { return [DiffSegment(id: "d0", kind: .removed, text: a.joined(separator: joiner))] }

        if m * n > 2500 {
            return [
                DiffSegment(id: "d0", kind: .removed, text: original.trimmingCharacters(in: .whitespacesAndNewlines)),
                DiffSegment(id: "d1", kind: .added, text: corrected.trimmingCharacters(in: .whitespacesAndNewlines)),
            ]
        }

        var dp = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        for i in stride(from: m - 1, through: 0, by: -1) {
            for j in stride(from: n - 1, through: 0, by: -1) {
                if a[i].lowercased() == b[j].lowercased() {
                    dp[i][j] = 1 + dp[i + 1][j + 1]
                } else {
                    dp[i][j] = max(dp[i + 1][j], dp[i][j + 1])
                }
            }
        }

        var raw: [(DiffSegmentKind, String)] = []
        var i = 0
        var j = 0
        while i < m && j < n {
            if a[i].lowercased() == b[j].lowercased() {
                raw.append((.equal, b[j]))
                i += 1
                j += 1
            } else if dp[i + 1][j] >= dp[i][j + 1] {
                raw.append((.removed, a[i]))
                i += 1
            } else {
                raw.append((.added, b[j]))
                j += 1
            }
        }
        while i < m {
            raw.append((.removed, a[i]))
            i += 1
        }
        while j < n {
            raw.append((.added, b[j]))
            j += 1
        }

        var merged: [DiffSegment] = []
        for (idx, item) in raw.enumerated() {
            if let last = merged.last, last.kind == item.0 {
                merged[merged.count - 1] = DiffSegment(
                    id: last.id,
                    kind: last.kind,
                    text: "\(last.text)\(joiner)\(item.1)"
                )
            } else {
                merged.append(DiffSegment(id: "seg-\(idx)", kind: item.0, text: item.1))
            }
        }
        return merged
    }

    /// Validates an untrusted ExplanationVisual decoded from AI Coach `[VISUAL]` JSON.
    public static func decodeValidatedVisual(from jsonString: String) -> ExplanationVisual? {
        guard let data = jsonString.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(ExplanationVisual.self, from: data)
        else {
            return nil
        }

        let title = decoded.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 140 else { return nil }
        guard !decoded.items.isEmpty, decoded.items.count <= 8 else { return nil }
        for item in decoded.items {
            let label = item.label.trimmingCharacters(in: .whitespacesAndNewlines)
            if label.isEmpty || label.count > 100 { return nil }
        }

        let validArcs = decoded.arcs?.prefix(4).filter {
            $0.from >= 0 && $0.to >= 0 && $0.from < decoded.items.count && $0.to < decoded.items.count
                && $0.from != $0.to && !$0.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        return ExplanationVisual(
            kind: decoded.kind,
            title: title,
            subtitle: decoded.subtitle?.trimmingCharacters(in: .whitespacesAndNewlines),
            items: decoded.items,
            arcs: validArcs.flatMap { $0.isEmpty ? nil : Array($0) },
            caption: decoded.caption?.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}
