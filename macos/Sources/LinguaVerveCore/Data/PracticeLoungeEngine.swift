import Foundation

// MARK: - Character Normalization & Diacritic-Tolerant Matching

public enum CrosswordCharacterMatcher {
    /// Folds Latin diacritics and sharp-s for forgiving keyboard input while preserving Kana verbatim.
    public static func fold(_ raw: String, isKana: Bool = false) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if isKana {
            return trimmed
        }
        let expanded = trimmed
            .replacingOccurrences(of: "ß", with: "SS")
            .replacingOccurrences(of: "ẞ", with: "SS")
            .replacingOccurrences(of: "œ", with: "OE")
            .replacingOccurrences(of: "Œ", with: "OE")
            .replacingOccurrences(of: "æ", with: "AE")
            .replacingOccurrences(of: "Æ", with: "AE")
        let folded = expanded.folding(
            options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )
        return folded.uppercased()
    }

    public static func matches(input: String, expected: String, isKana: Bool) -> Bool {
        let lhs = fold(input, isKana: isKana)
        let rhs = fold(expected, isKana: isKana)
        guard !lhs.isEmpty && !rhs.isEmpty else { return false }
        return lhs == rhs
    }

    public static func isKanaCharacter(_ ch: Character) -> Bool {
        guard let scalar = ch.unicodeScalars.first else { return false }
        let v = scalar.value
        // Hiragana (3040–309F), Katakana (30A0–30FF), prolonged sound mark (30FC)
        return (0x3040...0x309F).contains(v) || (0x30A0...0x30FF).contains(v)
    }

    public static func sanitizeAnswer(_ raw: String, isKana: Bool) -> String {
        if isKana {
            return String(raw.filter { isKanaCharacter($0) })
        }
        let folded = fold(raw, isKana: false)
        return String(folded.filter { $0.isLetter && $0.isASCII })
    }
}

// MARK: - Pure 0ms Practice Lounge Game Engine

public enum PracticeLoungeEngine {

    // MARK: 1. Crossword Validation & Dynamic Synthesis

    /// Returns invariant violations for a crossword puzzle (empty array = 100% valid).
    public static func validateCrossword(_ puzzle: CrosswordPuzzle) -> [String] {
        var issues: [String] = []
        guard puzzle.rows > 0, puzzle.cols > 0 else {
            return ["Grid dimensions must be positive."]
        }
        guard puzzle.grid.count == puzzle.rows else {
            issues.append("Grid row count \(puzzle.grid.count) != declared \(puzzle.rows).")
            return issues
        }
        for (r, row) in puzzle.grid.enumerated() where row.count != puzzle.cols {
            issues.append("Row \(r) has \(row.count) columns != declared \(puzzle.cols).")
            return issues
        }

        var covered = Set<CrosswordCoord>()
        var declaredAcross = Set<String>()
        var declaredDown = Set<String>()

        for clue in puzzle.clues {
            let chars = Array(clue.answer)
            let dr = clue.direction == .across ? 0 : 1
            let dc = clue.direction == .across ? 1 : 0

            let key = "\(clue.row):\(clue.col):\(chars.count)"
            if clue.direction == .across { declaredAcross.insert(key) } else { declaredDown.insert(key) }

            for (i, ch) in chars.enumerated() {
                let r = clue.row + dr * i
                let c = clue.col + dc * i
                guard r >= 0, r < puzzle.rows, c >= 0, c < puzzle.cols else {
                    issues.append("Clue \(clue.id) (\(clue.answer)) goes out of bounds at (\(r),\(c)).")
                    continue
                }
                guard let cell = puzzle.grid[r][c] else {
                    issues.append("Clue \(clue.id) expected '\(ch)' at blocked cell (\(r),\(c)).")
                    continue
                }
                if !CrosswordCharacterMatcher.matches(input: cell, expected: String(ch), isKana: puzzle.isKanaBoard) {
                    issues.append("Mismatch at (\(r),\(c)): grid='\(cell)' clue='\(ch)' (\(clue.id)).")
                }
                covered.insert(CrosswordCoord(row: r, col: c))
            }

            let br = clue.row - dr, bc = clue.col - dc
            if br >= 0, br < puzzle.rows, bc >= 0, bc < puzzle.cols, puzzle.grid[br][bc] != nil {
                issues.append("Clue \(clue.id) lacks blocked cell before start at (\(br),\(bc)).")
            }
            let er = clue.row + dr * chars.count, ec = clue.col + dc * chars.count
            if er >= 0, er < puzzle.rows, ec >= 0, ec < puzzle.cols, puzzle.grid[er][ec] != nil {
                issues.append("Clue \(clue.id) lacks blocked cell after end at (\(er),\(ec)).")
            }
        }

        // Verify no uncovered non-nil cell
        for r in 0..<puzzle.rows {
            for c in 0..<puzzle.cols where puzzle.grid[r][c] != nil {
                if !covered.contains(CrosswordCoord(row: r, col: c)) {
                    issues.append("Uncovered cell at (\(r),\(c)).")
                }
            }
        }

        // Verify every maximal horizontal/vertical run >= 2 is a declared clue
        for r in 0..<puzzle.rows {
            var c = 0
            while c < puzzle.cols {
                if puzzle.grid[r][c] != nil {
                    let start = c
                    while c < puzzle.cols, puzzle.grid[r][c] != nil { c += 1 }
                    if c - start >= 2 && !declaredAcross.contains("\(r):\(start):\(c - start)") {
                        issues.append("Accidental across run at (\(r),\(start)) len \(c - start).")
                    }
                } else {
                    c += 1
                }
            }
        }
        for c in 0..<puzzle.cols {
            var r = 0
            while r < puzzle.rows {
                if puzzle.grid[r][c] != nil {
                    let start = r
                    while r < puzzle.rows, puzzle.grid[r][c] != nil { r += 1 }
                    if r - start >= 2 && !declaredDown.contains("\(start):\(c):\(r - start)") {
                        issues.append("Accidental down run at (\(start),\(c)) len \(r - start).")
                    }
                } else {
                    r += 1
                }
            }
        }

        return issues
    }

    public struct CrosswordWordCandidate: Sendable, Equatable {
        public let displayWord: String
        public let clue: String
        public let isWeakWord: Bool
        public let mistakeRecordId: String?

        public init(
            displayWord: String,
            clue: String,
            isWeakWord: Bool = false,
            mistakeRecordId: String? = nil
        ) {
            self.displayWord = displayWord
            self.clue = clue
            self.isWeakWord = isWeakWord
            self.mistakeRecordId = mistakeRecordId
        }
    }

    /// Synthesizes a compact intersecting crossword (up to 7×7) from curriculum or custom filtered words.
    /// Returns `nil` when fewer than 4 words intersect cleanly so the caller can fall back to the curated catalog.
    public static func buildDynamicCrossword(
        id: String = "dyn-cw",
        languageId: String,
        cefrLevel: CEFRLevel,
        candidates: [CrosswordWordCandidate],
        title: String,
        subtitle: String,
        targetWordCount: Int = 5,
        gridSize: Int = 7
    ) -> CrosswordPuzzle? {
        let normLang = LearningLanguage.normalize(languageId)
        let isKana = normLang == "japanese"
        let maxSide = max(5, min(8, gridSize))

        struct PreparedWord {
            let answer: String
            let chars: [Character]
            let displayWord: String
            let clue: String
            let isWeakWord: Bool
            let mistakeRecordId: String?
        }

        var seenAnswers = Set<String>()
        var pool: [PreparedWord] = []
        for cand in candidates {
            let cleaned = stripLeadingArticle(cand.displayWord, languageId: normLang)
            let answer = CrosswordCharacterMatcher.sanitizeAnswer(cleaned, isKana: isKana)
            guard answer.count >= 3 && answer.count <= maxSide else { continue }
            guard !cand.clue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            guard seenAnswers.insert(answer).inserted else { continue }
            pool.append(PreparedWord(
                answer: answer,
                chars: Array(answer),
                displayWord: cleaned,
                clue: cand.clue,
                isWeakWord: cand.isWeakWord,
                mistakeRecordId: cand.mistakeRecordId
            ))
        }

        guard pool.count >= 4 else { return nil }
        // Weak words first, then longer words (more intersection anchors)
        pool.sort { lhs, rhs in
            if lhs.isWeakWord != rhs.isWeakWord { return lhs.isWeakWord }
            if lhs.chars.count != rhs.chars.count { return lhs.chars.count > rhs.chars.count }
            return lhs.answer < rhs.answer
        }
        let limitedPool = Array(pool.prefix(18))

        struct Placement {
            let word: PreparedWord
            let row: Int
            let col: Int
            let direction: CrosswordDirection
        }

        var board = Array(repeating: Array<Character?>(repeating: nil, count: maxSide), count: maxSide)
        var placements: [Placement] = []

        func canPlace(_ word: PreparedWord, row: Int, col: Int, dir: CrosswordDirection) -> Int {
            let dr = dir == .across ? 0 : 1
            let dc = dir == .across ? 1 : 0
            let len = word.chars.count
            let endR = row + dr * (len - 1)
            let endC = col + dc * (len - 1)
            guard row >= 0, col >= 0, endR < maxSide, endC < maxSide else { return -1 }

            // Blocked before start & after end
            let br = row - dr, bc = col - dc
            if br >= 0, br < maxSide, bc >= 0, bc < maxSide, board[br][bc] != nil { return -1 }
            let er = endR + dr, ec = endC + dc
            if er >= 0, er < maxSide, ec >= 0, ec < maxSide, board[er][ec] != nil { return -1 }

            var intersections = 0
            for i in 0..<len {
                let r = row + dr * i
                let c = col + dc * i
                let ch = word.chars[i]
                if let existing = board[r][c] {
                    guard existing == ch else { return -1 }
                    intersections += 1
                } else {
                    // Perpendicular neighbors must be empty to prevent accidental runs
                    let nr1 = r + (dir == .across ? -1 : 0)
                    let nc1 = c + (dir == .across ? 0 : -1)
                    let nr2 = r + (dir == .across ? 1 : 0)
                    let nc2 = c + (dir == .across ? 0 : 1)
                    if nr1 >= 0, nr1 < maxSide, nc1 >= 0, nc1 < maxSide, board[nr1][nc1] != nil { return -1 }
                    if nr2 >= 0, nr2 < maxSide, nc2 >= 0, nc2 < maxSide, board[nr2][nc2] != nil { return -1 }
                }
            }
            return intersections
        }

        func writeWord(_ word: PreparedWord, row: Int, col: Int, dir: CrosswordDirection) {
            let dr = dir == .across ? 0 : 1
            let dc = dir == .across ? 1 : 0
            for i in 0..<word.chars.count {
                board[row + dr * i][col + dc * i] = word.chars[i]
            }
            placements.append(Placement(word: word, row: row, col: col, direction: dir))
        }

        // Seed first word horizontally near center
        let first = limitedPool[0]
        let startCol = max(0, (maxSide - first.chars.count) / 2)
        let startRow = max(0, maxSide / 2 - 1)
        writeWord(first, row: startRow, col: startCol, dir: .across)

        // Greedy intersection-maximizing placement
        var remaining = Array(limitedPool.dropFirst())
        while placements.count < targetWordCount && !remaining.isEmpty {
            var bestCandidate: (index: Int, row: Int, col: Int, dir: CrosswordDirection, score: Int)? = nil
            for (idx, word) in remaining.enumerated() {
                for dir in [CrosswordDirection.down, CrosswordDirection.across] {
                    for r in 0..<maxSide {
                        for c in 0..<maxSide {
                            let cross = canPlace(word, row: r, col: c, dir: dir)
                            guard cross >= 1 else { continue }
                            let score = cross * 10 + (word.isWeakWord ? 4 : 0) + min(word.chars.count, 5)
                            if bestCandidate == nil || score > bestCandidate!.score {
                                bestCandidate = (idx, r, c, dir, score)
                            }
                        }
                    }
                }
            }
            guard let best = bestCandidate else { break }
            let chosen = remaining.remove(at: best.index)
            writeWord(chosen, row: best.row, col: best.col, dir: best.dir)
        }

        guard placements.count >= 4 else { return nil }

        // Trim empty outer margins
        var minR = maxSide, maxR = 0, minC = maxSide, maxC = 0
        for r in 0..<maxSide {
            for c in 0..<maxSide where board[r][c] != nil {
                minR = min(minR, r); maxR = max(maxR, r)
                minC = min(minC, c); maxC = max(maxC, c)
            }
        }
        let rows = maxR - minR + 1
        let cols = maxC - minC + 1
        var trimmedGrid: [[String?]] = []
        for r in minR...maxR {
            trimmedGrid.append((minC...maxC).map { board[r][$0].map(String.init) })
        }

        // Assign standard crossword clue numbers (reading order top-left -> bottom-right)
        let sortedStarts = placements
            .map { CrosswordCoord(row: $0.row - minR, col: $0.col - minC) }
            .sorted { $0.row != $1.row ? $0.row < $1.row : $0.col < $1.col }
        var coordToNum: [CrosswordCoord: Int] = [:]
        var nextNum = 1
        for coord in sortedStarts where coordToNum[coord] == nil {
            coordToNum[coord] = nextNum
            nextNum += 1
        }

        let clues = placements.map { p -> CrosswordClue in
            let coord = CrosswordCoord(row: p.row - minR, col: p.col - minC)
            return CrosswordClue(
                number: coordToNum[coord] ?? 1,
                direction: p.direction,
                row: coord.row,
                col: coord.col,
                answer: p.word.answer,
                displayWord: p.word.displayWord,
                clue: p.word.clue,
                spokenTarget: p.word.displayWord,
                isWeakWord: p.word.isWeakWord,
                mistakeRecordId: p.word.mistakeRecordId
            )
        }.sorted { lhs, rhs in
            if lhs.direction != rhs.direction { return lhs.direction == .across }
            return lhs.number < rhs.number
        }

        let kanaBank: [String] = isKana ? buildKanaBank(for: trimmedGrid) : []
        let puzzle = CrosswordPuzzle(
            id: id,
            languageId: normLang,
            cefrLevel: cefrLevel,
            title: title,
            subtitle: subtitle,
            rows: rows,
            cols: cols,
            grid: trimmedGrid,
            clues: clues,
            isKanaBoard: isKana,
            kanaBank: kanaBank,
            source: .curriculumSynthesized
        )
        return validateCrossword(puzzle).isEmpty ? puzzle : nil
    }

    public static func buildKanaBank(for grid: [[String?]]) -> [String] {
        var unique: [String] = []
        var seen = Set<String>()
        for row in grid {
            for cell in row.compactMap({ $0 }) where seen.insert(cell).inserted {
                unique.append(cell)
            }
        }
        let distractors = ["あ", "い", "う", "え", "お", "か", "き", "さ", "た", "な", "は", "ま", "ら"]
        for d in distractors where unique.count < min(18, seen.count + 4) && seen.insert(d).inserted {
            unique.append(d)
        }
        return unique
    }

    private static func stripLeadingArticle(_ raw: String, languageId: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard languageId != "japanese" else { return trimmed }
        let prefixes = ["der ", "die ", "das ", "ein ", "eine ", "le ", "la ", "les ", "un ", "une ", "the ", "a ", "an "]
        let lower = trimmed.lowercased()
        for prefix in prefixes where lower.hasPrefix(prefix) {
            let stripped = String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            if stripped.count >= 3 { return stripped }
        }
        return trimmed
    }

    // MARK: 2. Audio Vocab Bingo Builder & Line Detection

    public static func buildBingoBoard(
        languageId: String,
        cefrLevel: CEFRLevel,
        topics: [PlayTopicUnit],
        mistakes: [PlayMistakeRecord],
        savedWords: [SavedLoungeWord] = [],
        stealthEnabled: Bool = true,
        gridSize: Int = 3,
        seed: Int = 0
    ) -> BingoBoard {
        let normLang = LearningLanguage.normalize(languageId)
        let needed = gridSize * gridSize
        var tiles: [BingoTile] = []
        var seenWords = Set<String>()

        func tryAppend(
            word: String,
            spoken: String,
            meaning: String,
            isWeak: Bool,
            mistakeId: String? = nil
        ) {
            let cleanWord = word.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanMeaning = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanWord.isEmpty, cleanWord.count <= 28, !cleanMeaning.isEmpty else { return }
            let key = cleanWord.lowercased()
            guard seenWords.insert(key).inserted else { return }
            let spokenClean = spoken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? cleanWord : spoken
            tiles.append(BingoTile(
                id: "bingo-\(normLang)-\(tiles.count)-\(key.hashValue & 0xFFFF)",
                word: cleanWord,
                spokenSentence: spokenClean,
                meaning: cleanMeaning,
                isWeakWord: isWeak,
                mistakeRecordId: mistakeId
            ))
        }

        // 1. Stealth Weak Words (up to 3)
        if stealthEnabled {
            for record in mistakes where record.languageId == normLang && tiles.count < min(3, needed) {
                tryAppend(
                    word: record.solution,
                    spoken: record.solution,
                    meaning: record.meaning,
                    isWeak: true,
                    mistakeId: record.id
                )
            }
        }

        // 2. Saved Lounge Words (up to 2 more if space)
        for saved in savedWords where saved.languageId == normLang && tiles.count < needed {
            tryAppend(
                word: saved.word,
                spoken: saved.word,
                meaning: saved.meaning,
                isWeak: false
            )
        }

        // 3. Active CEFR PlayTopicUnit match pairs (rotated by seed)
        let allPairs = topics.flatMap { topic in
            topic.matchPairs.map { (pair: $0, sample: topic.cloze.spokenGerman) }
        }
        if !allPairs.isEmpty {
            let offset = abs(seed) % allPairs.count
            for i in 0..<allPairs.count where tiles.count < needed {
                let entry = allPairs[(offset + i) % allPairs.count]
                let sentence = entry.sample.localizedCaseInsensitiveContains(entry.pair.german)
                    ? entry.sample
                    : entry.pair.german
                tryAppend(
                    word: entry.pair.german,
                    spoken: sentence,
                    meaning: entry.pair.english,
                    isWeak: false
                )
            }
        }

        // 4. Deterministic built-in safety pool so board is ALWAYS full (never empty/broken)
        for fallback in fallbackBingoItems(for: normLang) where tiles.count < needed {
            tryAppend(
                word: fallback.word,
                spoken: fallback.spoken,
                meaning: fallback.meaning,
                isWeak: false
            )
        }

        let finalTiles = Array(tiles.prefix(needed))
        let shuffledBoard = deterministicShuffle(finalTiles, seed: seed &+ 17)
        let queueIds = deterministicShuffle(shuffledBoard.map(\.id), seed: seed &+ 53)
        let weakCount = shuffledBoard.filter(\.isWeakWord).count
        let subtitle = weakCount > 0
            ? "Listen carefully and stamp each tile · \(weakCount) weak word\(weakCount == 1 ? "" : "s") woven in"
            : "Listen to natural spoken cues and light up winning lines."

        return BingoBoard(
            id: "bingo-\(normLang)-\(cefrLevel.rawValue)-\(seed)",
            languageId: normLang,
            cefrLevel: cefrLevel,
            title: "\(LearningLanguage.from(normLang).name) Audio Bingo",
            subtitle: subtitle,
            gridSize: gridSize,
            tiles: shuffledBoard,
            callerQueueIds: queueIds,
            source: .curriculumSynthesized
        )
    }

    public static func bingoWinningLines(stampedIndices: Set<Int>, gridSize: Int = 3) -> [[Int]] {
        guard gridSize >= 2 else { return [] }
        var lines: [[Int]] = []
        // Rows
        for r in 0..<gridSize {
            let line = (0..<gridSize).map { r * gridSize + $0 }
            if line.allSatisfy({ stampedIndices.contains($0) }) { lines.append(line) }
        }
        // Columns
        for c in 0..<gridSize {
            let line = (0..<gridSize).map { $0 * gridSize + c }
            if line.allSatisfy({ stampedIndices.contains($0) }) { lines.append(line) }
        }
        // Diagonals
        let diagA = (0..<gridSize).map { $0 * gridSize + $0 }
        let diagB = (0..<gridSize).map { $0 * gridSize + (gridSize - 1 - $0) }
        if diagA.allSatisfy({ stampedIndices.contains($0) }) { lines.append(diagA) }
        if diagB.allSatisfy({ stampedIndices.contains($0) }) { lines.append(diagB) }
        return lines
    }

    private static func fallbackBingoItems(for languageId: String) -> [(word: String, spoken: String, meaning: String)] {
        switch languageId {
        case "german":
            return [
                ("gemütlich", "Das Café ist sehr gemütlich.", "cozy, comfortable"),
                ("Brötchen", "Ich nehme zwei frische Brötchen.", "bread roll"),
                ("Rechnung", "Die Rechnung, bitte!", "bill / check"),
                ("Bahnhof", "Der Zug fährt am Bahnhof ab.", "train station"),
                ("Kuchen", "Der Apfelkuchen schmeckt wunderbar.", "cake"),
                ("überrascht", "Ich war total überrascht!", "surprised"),
                ("Regenschirm", "Vergiss deinen Regenschirm nicht.", "umbrella"),
                ("Lächeln", "Sie hat ein freundliches Lächeln.", "smile"),
                ("Wochenende", "Schönes Wochenende!", "weekend")
            ]
        case "french":
            return [
                ("flâner", "J’adore flâner le long de la Seine.", "to stroll leisurely"),
                ("croissant", "Un croissant chaud, s’il vous plaît.", "croissant"),
                ("addition", "Excusez-moi, l’addition s’il vous plaît.", "the bill"),
                ("chaleureux", "Ce petit café est très chaleureux.", "warm & welcoming"),
                ("parapluie", "Prends ton parapluie aujourd’hui.", "umbrella"),
                ("sourire", "Merci pour votre grand sourire.", "smile"),
                ("librairie", "Je vais à la librairie du coin.", "bookshop"),
                ("fromage", "Ce fromage est délicieux.", "cheese"),
                ("boulevard", "Le café est sur le grand boulevard.", "boulevard")
            ]
        case "japanese":
            return [
                ("ありがとう", "本当にありがとう！", "thank you (arigatou)"),
                ("おちゃ", "あたたかいおちゃをください。", "green tea (ocha)"),
                ("こころ", "やさしいこころですね。", "heart / mind (kokoro)"),
                ("おちつく", "このきっさてんはおちつくね。", "calm & cozy (ochitsuku)"),
                ("さくら", "はるにさくらがさきます。", "cherry blossom (sakura)"),
                ("ねこ", "まどのそとにねこがいます。", "cat (neko)"),
                ("らーめん", "おいしいらーめんをたべました。", "ramen"),
                ("でんしゃ", "でんしゃできょうとへいきます。", "train (densha)"),
                ("おはよう", "おはよう！いい天気ですね。", "good morning")
            ]
        default:
            return [
                ("serendipity", "Finding that bookshop was pure serendipity.", "happy lucky find"),
                ("queue", "Let’s join the polite queue for tea.", "waiting line"),
                ("chuffed", "She was chuffed with her score!", "very pleased"),
                ("drizzle", "There is only a light drizzle outside.", "gentle light rain"),
                ("brolly", "Don’t forget your brolly today.", "umbrella (UK)"),
                ("kettle", "Put the kettle on for tea.", "water boiler"),
                ("scone", "Would you like jam on your scone?", "tea pastry"),
                ("natter", "We had a lovely natter over coffee.", "friendly chat"),
                ("brilliant", "What a brilliant idea!", "wonderful / clever")
            ]
        }
    }

    // MARK: 3. Word Connections Evaluator & Validator

    public static func validateConnections(_ puzzle: ConnectionsPuzzle) -> [String] {
        var issues: [String] = []
        guard puzzle.groups.count == 4 else {
            issues.append("Expected 4 groups, got \(puzzle.groups.count).")
            return issues
        }
        var seenWords = Set<String>()
        var seenTiers = Set<Int>()
        for g in puzzle.groups {
            if g.words.count != 4 {
                issues.append("Group '\(g.title)' has \(g.words.count) words (expected 4).")
            }
            if !seenTiers.insert(g.tier).inserted {
                issues.append("Duplicate tier \(g.tier) in '\(puzzle.id)'.")
            }
            for w in g.words {
                let key = w.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if key.isEmpty || !seenWords.insert(key).inserted {
                    issues.append("Duplicate or empty word '\(w)' in '\(puzzle.id)'.")
                }
            }
        }
        if seenWords.count != 16 {
            issues.append("Expected 16 unique words, got \(seenWords.count).")
        }
        return issues
    }

    public static func evaluateConnectionsSelection(
        _ selectedWords: [String],
        puzzle: ConnectionsPuzzle,
        solvedGroupIds: Set<String>
    ) -> ConnectionsEvalResult {
        guard selectedWords.count == 4 else { return .miss }
        let selectedSet = Set(selectedWords.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        guard selectedSet.count == 4 else { return .miss }

        let unsolved = puzzle.groups.filter { !solvedGroupIds.contains($0.id) }
        for group in unsolved {
            let groupSet = Set(group.words.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
            if groupSet == selectedSet {
                return .matched(group)
            }
        }
        for group in unsolved {
            let groupSet = Set(group.words.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
            if groupSet.intersection(selectedSet).count == 3 {
                return .oneAway
            }
        }
        return .miss
    }

    // MARK: 4. Mad Libs Renderer

    public static func renderMadLib(
        template: MadLibTemplate,
        picks: [String: MadLibChoice]
    ) -> RenderedMadLibStory {
        var target = template.targetTemplate
        var english = template.englishTemplate
        for slot in template.slots {
            let placeholder = "{{\(slot.slotKey)}}"
            if let choice = picks[slot.slotKey] {
                target = target.replacingOccurrences(of: placeholder, with: choice.word)
                english = english.replacingOccurrences(of: placeholder, with: choice.meaning)
            }
        }
        return RenderedMadLibStory(targetText: target, englishText: english)
    }

    // MARK: - Deterministic Shuffle Helper

    public static func deterministicShuffle<T>(_ items: [T], seed: Int) -> [T] {
        guard items.count > 1 else { return items }
        var state = UInt64(bitPattern: Int64(seed &+ 0x9E37_79B9))
        if state == 0 { state = 0x5EED_CAFE }
        func nextRand() -> UInt64 {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return state
        }
        var copy = items
        for i in stride(from: copy.count - 1, through: 1, by: -1) {
            let j = Int(nextRand() % UInt64(i + 1))
            copy.swapAt(i, j)
        }
        return copy
    }
}
