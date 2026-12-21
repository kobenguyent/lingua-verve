import SwiftUI
import LinguaVerveCore

// MARK: - Full-Bleed Mini Crossword Stage (Spec 005 · SC-02)

public struct PracticeCrosswordView: View {
    @Bindable var store: CurriculumStore
    public let puzzle: CrosswordPuzzle
    public var onCompleted: (PlayXPAwardBreakdown, String) -> Void
    public var onNextGame: (() -> Void)?
    public var onClose: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let audio = NativeAudioEngine.shared

    @State private var inputs: [String: String] = [:]
    @State private var selectedRow: Int = 0
    @State private var selectedCol: Int = 0
    @State private var selectedDirection: CrosswordDirection = .across
    @State private var isSolved: Bool = false
    @State private var hintsUsed: Int = 0
    @State private var lastFilledKey: String? = nil
    @State private var celebrationToken: Int = 0
    @State private var touchInputBuffer: String = ""
    @FocusState private var isBoardFocused: Bool
    @FocusState private var isTouchFieldFocused: Bool

    public init(
        store: CurriculumStore,
        puzzle: CrosswordPuzzle,
        onCompleted: @escaping (PlayXPAwardBreakdown, String) -> Void,
        onNextGame: (() -> Void)? = nil,
        onClose: @escaping () -> Void
    ) {
        self.store = store
        self.puzzle = puzzle
        self.onCompleted = onCompleted
        self.onNextGame = onNextGame
        self.onClose = onClose
    }

    private func cellKey(_ r: Int, _ c: Int) -> String { "\(r),\(c)" }

    private var activeClue: CrosswordClue {
        let matches = puzzle.clues.filter { clue in
            if clue.direction == .across {
                return clue.row == selectedRow && selectedCol >= clue.col && selectedCol < clue.col + clue.answer.count
            } else {
                return clue.col == selectedCol && selectedRow >= clue.row && selectedRow < clue.row + clue.answer.count
            }
        }
        return matches.first(where: { $0.direction == selectedDirection })
            ?? matches.first
            ?? puzzle.clues[0]
    }

    private var activeClueCoords: Set<CrosswordCoord> {
        Set(activeClue.cells)
    }

    private var clueNumbers: [String: Int] {
        var map: [String: Int] = [:]
        for clue in puzzle.clues {
            let key = cellKey(clue.row, clue.col)
            if map[key] == nil || clue.number < map[key]! {
                map[key] = clue.number
            }
        }
        return map
    }

    private func isClueCorrect(_ clue: CrosswordClue) -> Bool {
        let chars = Array(clue.answer)
        for (idx, coord) in clue.cells.enumerated() where idx < chars.count {
            let entered = inputs[cellKey(coord.row, coord.col)] ?? ""
            if !CrosswordCharacterMatcher.matches(input: entered, expected: String(chars[idx]), isKana: puzzle.isKanaBoard) {
                return false
            }
        }
        return true
    }

    public var body: some View {
        let sapphire = LVPalette.sapphire(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)
        let gold = LVPalette.flameAmber(for: colorScheme)

        return ZStack {
            GoldenGateEditorialBackdrop()

            VStack(spacing: 0) {
                topBar(sapphire: sapphire, gold: gold)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 22) {
                        LVGlassCard(cornerRadius: LVRadius.card, contentPadding: 26) {
                            VStack(alignment: .leading, spacing: 22) {
                                // Active Clue Banner
                                activeClueBanner(sapphire: sapphire)

                                if isSolved {
                                    completionBanner(emerald: emerald)
                                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                                }

                                // Grid + Clue Lists (Adaptive for macOS/iPad vs iPhone)
                                ViewThatFits(in: .horizontal) {
                                    HStack(alignment: .top, spacing: 28) {
                                        gridAndTray(sapphire: sapphire, emerald: emerald)
                                            .frame(minWidth: 320, maxWidth: 460)
                                        clueListsColumn(sapphire: sapphire, emerald: emerald)
                                            .frame(minWidth: 280, maxWidth: .infinity, alignment: .leading)
                                    }
                                    VStack(spacing: 22) {
                                        gridAndTray(sapphire: sapphire, emerald: emerald)
                                        clueListsColumn(sapphire: sapphire, emerald: emerald)
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: 1040)
                        .padding(.horizontal, 28)
                        .padding(.bottom, 32)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            PracticeCelebrationMotesView(triggerToken: celebrationToken)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .focusable()
        .focusEffectDisabled()
        .focused($isBoardFocused)
        .onKeyPress { press in
            store.recordLearningInteraction()
            return handleKeyPress(press)
        }
        .onAppear {
            if let first = puzzle.clues.first {
                selectedRow = first.row
                selectedCol = first.col
                selectedDirection = first.direction
            }
            isBoardFocused = true
        }
        #if os(macOS)
        .onExitCommand { onClose() }
        #endif
        .trackLearningSession(
            store: store,
            activity: .practiceLounge,
            languageId: puzzle.languageId,
            cefrLevel: puzzle.cefrLevel
        )
    }

    // MARK: - Top Bar

    private func topBar(sapphire: Color, gold: Color) -> some View {
        HStack(spacing: 14) {
            Button(action: onClose) {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Lounge")
                        .lvFont(14, weight: .semibold)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(LVPalette.surfaceSubtle(for: colorScheme))
                        .overlay(Capsule(style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(puzzle.title)
                    .scaledFont(size: 20, weight: .bold, design: .serif)
                    .lineLimit(1)
                Text(puzzle.subtitle)
                    .lvFont(13, weight: .regular)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                peekLetter()
            } label: {
                Text("Peek Letter")
                    .lvFont(13, weight: .semibold)
                    .foregroundStyle(gold)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 7.5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(gold.opacity(0.13))
                            .overlay(Capsule(style: .continuous).strokeBorder(gold.opacity(0.30), lineWidth: 1))
                    )
            }
            .buttonStyle(.plain)
            .disabled(isSolved)
            .opacity(isSolved ? 0.45 : 1)

            Button {
                resetPuzzle()
            } label: {
                Label("Reset", systemImage: "arrow.counterclockwise")
                    .lvFont(13, weight: .medium)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7.5)
                    .background(Capsule(style: .continuous).fill(LVPalette.surfaceSubtle(for: colorScheme)))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: 1040)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }

    // MARK: - Active Clue Banner

    private func activeClueBanner(sapphire: Color) -> some View {
        let clue = activeClue
        let unitLabel = puzzle.isKanaBoard ? "kana" : "letters"
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("\(clue.number) \(clue.direction.rawValue.uppercased()) · \(clue.answer.count) \(unitLabel)")
                        .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                        .foregroundStyle(sapphire)
                    if clue.isWeakWord {
                        Circle()
                            .fill(LVPalette.flameAmber(for: colorScheme))
                            .frame(width: 6, height: 6)
                            .help("Weak word review")
                    }
                }
                Text(clue.clue)
                    .lvFont(16.5, weight: .semibold)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button {
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                audio.speak(clue.spokenTarget, languageId: puzzle.languageId, slow: true)
            } label: {
                Label("Hear Clue", systemImage: "speaker.wave.2")
                    .lvFont(13, weight: .semibold)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(
                        Capsule(style: .continuous)
                            .fill(LVPalette.surfaceElevated(for: colorScheme))
                            .overlay(Capsule(style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous)
                .fill(sapphire.opacity(0.09))
                .overlay(RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous).strokeBorder(sapphire.opacity(0.24), lineWidth: 1))
        )
    }

    // MARK: - Grid & Input Tray

    private func gridAndTray(sapphire: Color, emerald: Color) -> some View {
        let cellSize: CGFloat = puzzle.cols >= 6 ? 50 : 56
        return VStack(spacing: 16) {
            VStack(spacing: 6) {
                ForEach(0..<puzzle.rows, id: \.self) { r in
                    HStack(spacing: 6) {
                        ForEach(0..<puzzle.cols, id: \.self) { c in
                            crosswordCell(row: r, col: c, size: cellSize, sapphire: sapphire, emerald: emerald)
                        }
                    }
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: LVRadius.panel, style: .continuous)
                    .fill(LVPalette.surfaceSubtle(for: colorScheme))
                    .overlay(RoundedRectangle(cornerRadius: LVRadius.panel, style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
            )

            if puzzle.isKanaBoard {
                VStack(spacing: 10) {
                    Text("Tap a Kana tile to fill the selected square")
                        .lvFont(12.5, weight: .medium)
                        .foregroundStyle(.secondary)
                    FlowLayout(spacing: 8, lineSpacing: 8, alignment: .center) {
                        ForEach(puzzle.kanaBank, id: \.self) { kana in
                            Button {
                                enterCharacter(kana)
                            } label: {
                                Text(kana)
                                    .scaledFont(size: 16, weight: .bold)
                                    .foregroundStyle(.primary)
                                    .frame(minWidth: 40, minHeight: 40)
                                    .background(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(LVPalette.surfaceElevated(for: colorScheme))
                                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                        Button {
                            backspace()
                        } label: {
                            Text("Del")
                                .lvFont(13, weight: .semibold)
                                .foregroundStyle(LVPalette.danger(for: colorScheme))
                                .frame(minWidth: 48, minHeight: 40)
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(LVPalette.danger(for: colorScheme).opacity(0.11))
                                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(LVPalette.danger(for: colorScheme).opacity(0.28), lineWidth: 1))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                // Hidden-feel clean single-letter touch input bridge (works seamlessly on iOS/iPadOS + macOS)
                HStack(spacing: 10) {
                    #if os(iOS)
                    TextField("Type letter", text: $touchInputBuffer)
                        .textFieldStyle(.plain)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .focused($isTouchFieldFocused)
                        .lvFont(14, weight: .semibold)
                        .frame(maxWidth: 130)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(LVPalette.surfaceSubtle(for: colorScheme)))
                        .onChange(of: touchInputBuffer) { _, newVal in
                            if let last = newVal.last {
                                enterCharacter(String(last))
                                touchInputBuffer = ""
                            }
                        }
                    #endif
                    Text("Type directly · Tap a square twice to switch Across / Down")
                        .lvFont(12.5, weight: .regular)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    @ViewBuilder
    private func crosswordCell(row: Int, col: Int, size: CGFloat, sapphire: Color, emerald: Color) -> some View {
        let solution = puzzle.grid[row][col]
        if let solution {
            let key = cellKey(row, col)
            let entered = inputs[key] ?? ""
            let isSelected = row == selectedRow && col == selectedCol
            let inActiveWord = activeClueCoords.contains(CrosswordCoord(row: row, col: col))
            let isSolvedCell = isSolved || (
                !entered.isEmpty &&
                CrosswordCharacterMatcher.matches(input: entered, expected: solution, isKana: puzzle.isKanaBoard) &&
                puzzle.clues.contains { clue in
                    clue.cells.contains(CrosswordCoord(row: row, col: col)) && isClueCorrect(clue)
                }
            )
            let isJustFilled = lastFilledKey == key

            Button {
                selectCell(row: row, col: col)
            } label: {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            isSolvedCell
                                ? emerald.opacity(0.16)
                                : (isSelected ? sapphire.opacity(0.18) : (inActiveWord ? sapphire.opacity(0.085) : LVPalette.surfaceElevated(for: colorScheme)))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(
                                    isSolvedCell ? emerald : (isSelected ? sapphire : (inActiveWord ? sapphire.opacity(0.32) : LVPalette.hairline(for: colorScheme))),
                                    lineWidth: isSelected ? 2 : 1.2
                                )
                        )
                        .shadow(color: isSelected ? sapphire.opacity(0.20) : .clear, radius: 6)

                    if let number = clueNumbers[key] {
                        Text("\(number)")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                            .padding(.leading, 5)
                    }

                    Text(isSolvedCell ? solution : entered)
                        .scaledFont(size: 20, weight: .bold, design: .rounded)
                        .foregroundStyle(isSolvedCell ? emerald : .primary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .scaleEffect(isJustFilled && !reduceMotion ? 1.08 : 1.0)
                        .animation(reduceMotion ? .none : LVMotion.softBloom, value: isJustFilled)
                }
                .frame(width: size, height: size)
                .scaleEffect(isSelected && !reduceMotion ? 1.03 : 1.0)
                .animation(reduceMotion ? .none : LVMotion.softBloom, value: isSelected)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Row \(row + 1), Column \(col + 1), \(entered.isEmpty ? "empty" : entered)")
        } else {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.05))
                .frame(width: size, height: size)
        }
    }

    // MARK: - Clue Lists

    private func clueListsColumn(sapphire: Color, emerald: Color) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            clueSection(title: "ACROSS", direction: .across, sapphire: sapphire, emerald: emerald)
            clueSection(title: "DOWN", direction: .down, sapphire: sapphire, emerald: emerald)
        }
    }

    private func clueSection(title: String, direction: CrosswordDirection, sapphire: Color, emerald: Color) -> some View {
        let filtered = puzzle.clues.filter { $0.direction == direction }
        return VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .scaledFont(size: 11, weight: .bold, design: .monospaced)
                .foregroundStyle(.secondary)
            ForEach(filtered) { clue in
                let isActive = clue.id == activeClue.id
                let done = isClueCorrect(clue)
                Button {
                    PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                    selectedRow = clue.row
                    selectedCol = clue.col
                    selectedDirection = clue.direction
                    isBoardFocused = true
                    #if os(iOS)
                    if !puzzle.isKanaBoard { isTouchFieldFocused = true }
                    #endif
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(clue.number).")
                            .scaledFont(size: 13, weight: .bold, design: .monospaced)
                            .foregroundStyle(isActive ? sapphire : (done ? emerald : .secondary))
                        Text(clue.clue)
                            .lvFont(14, weight: isActive ? .semibold : .regular)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if done {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(emerald)
                        } else {
                            Text("\(clue.answer.count)")
                                .scaledFont(size: 12, weight: .medium, design: .monospaced)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                            .fill(isActive ? sapphire.opacity(0.10) : (done ? emerald.opacity(0.09) : LVPalette.surfaceSubtle(for: colorScheme)))
                            .overlay(
                                RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                    .strokeBorder(isActive ? sapphire.opacity(0.32) : (done ? emerald.opacity(0.26) : Color.clear), lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func completionBanner(emerald: Color) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Crossword Complete")
                    .scaledFont(size: 19, weight: .bold, design: .serif)
                    .foregroundStyle(.primary)
                Text(hintsUsed == 0 ? "Solved cleanly with zero hints." : "Solved with \(hintsUsed) gentle letter peek\(hintsUsed == 1 ? "" : "s").")
                    .lvFont(13.5, weight: .medium)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let onNextGame {
                Button(action: onNextGame) {
                    Label("Next Game", systemImage: "arrow.right")
                        .lvFont(13.5, weight: .semibold)
                }
                .buttonStyle(LVPrimaryPillButtonStyle(isGold: false))
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous)
                .fill(emerald.opacity(0.13))
                .overlay(RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous).strokeBorder(emerald.opacity(0.34), lineWidth: 1))
        )
    }

    // MARK: - Interaction Handlers

    private func selectCell(row: Int, col: Int) {
        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
        lastFilledKey = nil
        if row == selectedRow && col == selectedCol {
            let alternate: CrosswordDirection = selectedDirection == .across ? .down : .across
            if hasClue(covering: row, col: col, direction: alternate) {
                selectedDirection = alternate
            }
        } else {
            selectedRow = row
            selectedCol = col
            if !hasClue(covering: row, col: col, direction: selectedDirection) {
                selectedDirection = selectedDirection == .across ? .down : .across
            }
        }
        isBoardFocused = true
        #if os(iOS)
        if !puzzle.isKanaBoard { isTouchFieldFocused = true }
        #endif
    }

    private func hasClue(covering row: Int, col: Int, direction: CrosswordDirection) -> Bool {
        puzzle.clues.contains { clue in
            clue.direction == direction && clue.cells.contains(CrosswordCoord(row: row, col: col))
        }
    }

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .escape {
            onClose()
            return .handled
        }
        if press.key == .tab || press.key == .space {
            let alternate: CrosswordDirection = selectedDirection == .across ? .down : .across
            if hasClue(covering: selectedRow, col: selectedCol, direction: alternate) {
                selectedDirection = alternate
            }
            return .handled
        }
        if press.key == .delete {
            backspace()
            return .handled
        }
        if press.key == .leftArrow { moveSelection(dr: 0, dc: -1); return .handled }
        if press.key == .rightArrow { moveSelection(dr: 0, dc: 1); return .handled }
        if press.key == .upArrow { moveSelection(dr: -1, dc: 0); return .handled }
        if press.key == .downArrow { moveSelection(dr: 1, dc: 0); return .handled }

        let chars = press.characters
        if chars.count == 1, let ch = chars.first, ch.isLetter {
            enterCharacter(String(ch))
            return .handled
        }
        return .ignored
    }

    private func moveSelection(dr: Int, dc: Int) {
        let nr = selectedRow + dr
        let nc = selectedCol + dc
        guard nr >= 0, nr < puzzle.rows, nc >= 0, nc < puzzle.cols, puzzle.grid[nr][nc] != nil else { return }
        selectedRow = nr
        selectedCol = nc
    }

    private func enterCharacter(_ raw: String) {
        guard !isSolved else { return }
        guard puzzle.grid[selectedRow][selectedCol] != nil else { return }
        let normalized = puzzle.isKanaBoard ? raw : raw.uppercased()
        let key = cellKey(selectedRow, selectedCol)
        inputs[key] = normalized
        lastFilledKey = key
        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)

        let clue = activeClue
        if isClueCorrect(clue) {
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
        }

        // Auto-advance within active clue
        let coords = clue.cells
        if let idx = coords.firstIndex(of: CrosswordCoord(row: selectedRow, col: selectedCol)), idx + 1 < coords.count {
            selectedRow = coords[idx + 1].row
            selectedCol = coords[idx + 1].col
        }

        checkWin()
    }

    private func backspace() {
        guard !isSolved else { return }
        lastFilledKey = nil
        let key = cellKey(selectedRow, selectedCol)
        if inputs[key] != nil {
            inputs.removeValue(forKey: key)
        } else {
            let coords = activeClue.cells
            if let idx = coords.firstIndex(of: CrosswordCoord(row: selectedRow, col: selectedCol)), idx > 0 {
                selectedRow = coords[idx - 1].row
                selectedCol = coords[idx - 1].col
                inputs.removeValue(forKey: cellKey(selectedRow, selectedCol))
            }
        }
        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
    }

    private func peekLetter() {
        guard !isSolved, let expected = puzzle.grid[selectedRow][selectedCol] else { return }
        hintsUsed += 1
        enterCharacter(expected)
    }

    private func resetPuzzle() {
        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
        inputs = [:]
        isSolved = false
        hintsUsed = 0
        lastFilledKey = nil
        if let first = puzzle.clues.first {
            selectedRow = first.row
            selectedCol = first.col
            selectedDirection = first.direction
        }
    }

    private func checkWin() {
        guard !isSolved else { return }
        for r in 0..<puzzle.rows {
            for c in 0..<puzzle.cols {
                guard let expected = puzzle.grid[r][c] else { continue }
                let entered = inputs[cellKey(r, c)] ?? ""
                if !CrosswordCharacterMatcher.matches(input: entered, expected: expected, isKana: puzzle.isKanaBoard) {
                    return
                }
            }
        }

        isSolved = true
        celebrationToken += 1
        PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
        let weakIds = puzzle.clues.compactMap(\.mistakeRecordId)
        let award = store.completePracticeLoungeGame(
            kind: .crossword,
            puzzleId: puzzle.id,
            languageId: puzzle.languageId,
            cefrLevel: puzzle.cefrLevel,
            clearedMistakeIds: weakIds
        )
        onCompleted(award, "\(puzzle.title) solved")
    }
}
