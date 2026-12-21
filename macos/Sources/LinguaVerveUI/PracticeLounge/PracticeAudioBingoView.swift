import SwiftUI
import Combine
import LinguaVerveCore

// MARK: - Full-Bleed Audio Vocab Bingo Stage (Spec 005 · SC-03)

public struct PracticeAudioBingoView: View {
    @Bindable var store: CurriculumStore
    public let initialBoard: BingoBoard
    public let paceMode: PracticePaceMode
    public var onBuildNewBoard: () -> BingoBoard
    public var onCompleted: (PlayXPAwardBreakdown, String) -> Void
    public var onNextGame: (() -> Void)?
    public var onClose: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let audio = NativeAudioEngine.shared
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    @State private var board: BingoBoard
    @State private var cueIndex: Int = 0
    @State private var stampedIndices: Set<Int> = []
    @State private var wonLines: [[Int]] = []
    @State private var wrongTileIndex: Int? = nil
    @State private var justStampedIndex: Int? = nil
    @State private var showTranscript: Bool = false
    @State private var isFullHouse: Bool = false
    @State private var secondsRemaining: Int = 60
    @State private var awardedFirstLine: Bool = false
    @State private var celebrationToken: Int = 0

    public init(
        store: CurriculumStore,
        board: BingoBoard,
        paceMode: PracticePaceMode,
        onBuildNewBoard: @escaping () -> BingoBoard,
        onCompleted: @escaping (PlayXPAwardBreakdown, String) -> Void,
        onNextGame: (() -> Void)? = nil,
        onClose: @escaping () -> Void
    ) {
        self.store = store
        self.initialBoard = board
        self.paceMode = paceMode
        self.onBuildNewBoard = onBuildNewBoard
        self.onCompleted = onCompleted
        self.onNextGame = onNextGame
        self.onClose = onClose
        self._board = State(initialValue: board)
    }

    private var activeCue: BingoTile? {
        guard cueIndex < board.callerQueueIds.count else { return nil }
        let targetId = board.callerQueueIds[cueIndex]
        return board.tiles.first(where: { $0.id == targetId })
    }

    private var winningCellIndices: Set<Int> {
        Set(wonLines.flatMap { $0 })
    }

    private var shouldRevealTranscript: Bool {
        showTranscript || audio.isMuted || store.isPlayListeningMuted()
    }

    public var body: some View {
        let emerald = LVPalette.emerald(for: colorScheme)
        let gold = LVPalette.flameAmber(for: colorScheme)
        let sapphire = LVPalette.sapphire(for: colorScheme)

        return ZStack {
            GoldenGateEditorialBackdrop()

            VStack(spacing: 0) {
                topBar(emerald: emerald, gold: gold)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 22) {
                        LVGlassCard(cornerRadius: LVRadius.card, contentPadding: 26) {
                            VStack(spacing: 22) {
                                if isFullHouse {
                                    victoryBanner(emerald: emerald)
                                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                                } else if let cue = activeCue {
                                    callerStage(cue: cue, emerald: emerald, sapphire: sapphire, gold: gold)
                                }

                                // 3×3 Tactile Bingo Board
                                LazyVGrid(
                                    columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: board.gridSize),
                                    spacing: 14
                                ) {
                                    ForEach(Array(board.tiles.enumerated()), id: \.element.id) { idx, tile in
                                        bingoTileButton(idx: idx, tile: tile, emerald: emerald, gold: gold)
                                    }
                                }
                                .frame(maxWidth: 520)
                            }
                        }
                        .frame(maxWidth: 920)
                        .padding(.horizontal, 28)
                        .padding(.bottom, 32)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            PracticeCelebrationMotesView(triggerToken: celebrationToken)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            if let cue = activeCue, !audio.isMuted && !store.isPlayListeningMuted() {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    audio.speak(cue.spokenSentence, languageId: board.languageId)
                }
            }
        }
        .onReceive(timer) { _ in
            guard paceMode == .arcadeRush, !isFullHouse, secondsRemaining > 0 else { return }
            secondsRemaining -= 1
        }
        #if os(macOS)
        .onExitCommand { onClose() }
        #endif
        .trackLearningSession(
            store: store,
            activity: .practiceLounge,
            languageId: board.languageId,
            cefrLevel: board.cefrLevel
        )
    }

    private func topBar(emerald: Color, gold: Color) -> some View {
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
                Text(board.title)
                    .scaledFont(size: 20, weight: .bold, design: .serif)
                    .lineLimit(1)
                Text(board.subtitle)
                    .lvFont(13, weight: .regular)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if paceMode == .arcadeRush {
                Text("\(secondsRemaining)s")
                    .scaledFont(size: 13, weight: .bold, design: .monospaced)
                    .monospacedDigit()
                    .foregroundStyle(secondsRemaining <= 10 ? LVPalette.danger(for: colorScheme) : gold)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(gold.opacity(0.14)))
            } else {
                Text("Untimed")
                    .lvFont(12.5, weight: .semibold)
                    .foregroundStyle(emerald)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(emerald.opacity(0.12)))
            }

            Text("Lines \(wonLines.count)")
                .scaledFont(size: 12.5, weight: .semibold, design: .monospaced)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(LVPalette.surfaceSubtle(for: colorScheme)))

            Button {
                startNewCard()
            } label: {
                Label("New Card", systemImage: "shuffle")
                    .lvFont(13, weight: .medium)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(LVPalette.surfaceSubtle(for: colorScheme)))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: 920)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }

    private func callerStage(cue: BingoTile, emerald: Color, sapphire: Color, gold: Color) -> some View {
        HStack(spacing: 16) {
            Button {
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                audio.speak(cue.spokenSentence, languageId: board.languageId, slow: false)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 50, height: 50)
                    .background(
                        Circle()
                            .fill(LinearGradient(colors: [emerald, sapphire], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .shadow(color: emerald.opacity(0.36), radius: 10, y: 4)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Play spoken cue")

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("CUE \(min(stampedIndices.count + 1, board.tiles.count)) OF \(board.tiles.count)")
                        .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                        .foregroundStyle(emerald)
                    if cue.isWeakWord {
                        Circle()
                            .fill(gold)
                            .frame(width: 6, height: 6)
                        Text("Weak word")
                            .lvFont(11.5, weight: .semibold)
                            .foregroundStyle(gold)
                    }
                }
                Text(shouldRevealTranscript ? "“\(cue.spokenSentence)”" : "Meaning: “\(cue.meaning)”")
                    .lvFont(16.5, weight: .semibold)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button {
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                audio.speak(cue.spokenSentence, languageId: board.languageId, slow: true)
            } label: {
                Text("0.75×")
                    .scaledFont(size: 12.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(LVPalette.surfaceElevated(for: colorScheme))
                            .overlay(Capsule().strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                    )
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(reduceMotion ? .none : LVMotion.softBloom) {
                    showTranscript.toggle()
                }
            } label: {
                Text(showTranscript ? "Hide Line" : "Show Line")
                    .lvFont(12.5, weight: .semibold)
                    .foregroundStyle(sapphire)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(sapphire.opacity(0.11))
                            .overlay(Capsule().strokeBorder(sapphire.opacity(0.26), lineWidth: 1))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous)
                .fill(LVPalette.surfaceSubtle(for: colorScheme))
                .overlay(RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
        )
    }

    private func bingoTileButton(idx: Int, tile: BingoTile, emerald: Color, gold: Color) -> some View {
        let isStamped = stampedIndices.contains(idx)
        let isWin = winningCellIndices.contains(idx)
        let isWrong = wrongTileIndex == idx
        let isJustStamped = justStampedIndex == idx

        return Button {
            handleTileTap(index: idx, tile: tile)
        } label: {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 6) {
                    Text(tile.word)
                        .lvFont(16.5, weight: .bold)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.75)

                    Text(isStamped ? tile.meaning : "Stamp")
                        .lvFont(12.5, weight: isStamped ? .semibold : .regular)
                        .foregroundStyle(isStamped ? emerald : .secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 118)
                .background(
                    RoundedRectangle(cornerRadius: LVRadius.domeInner, style: .continuous)
                        .fill(
                            isWin
                                ? LinearGradient(colors: [gold.opacity(0.22), emerald.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                : LinearGradient(colors: [isStamped ? emerald.opacity(0.14) : LVPalette.surfaceElevated(for: colorScheme), isStamped ? emerald.opacity(0.10) : LVPalette.surfaceElevated(for: colorScheme)], startPoint: .top, endPoint: .bottom)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: LVRadius.domeInner, style: .continuous)
                                .strokeBorder(
                                    isWrong ? LVPalette.danger(for: colorScheme) : (isWin ? gold : (isStamped ? emerald : LVPalette.hairline(for: colorScheme))),
                                    lineWidth: (isWin || isStamped || isWrong) ? 1.8 : 1
                                )
                        )
                )

                if tile.isWeakWord {
                    Circle()
                        .fill(gold)
                        .frame(width: 7, height: 7)
                        .padding(12)
                        .accessibilityLabel("Weak word")
                }
            }
            .scaleEffect(isJustStamped && !reduceMotion ? 1.04 : 1.0)
            .offset(x: isWrong && !reduceMotion ? -4 : 0)
            .animation(reduceMotion ? .none : LVMotion.softBloom, value: isJustStamped)
            .animation(reduceMotion ? .none : .easeInOut(duration: 0.14), value: isWrong)
        }
        .buttonStyle(.plain)
    }

    private func victoryBanner(emerald: Color) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Full House Bingo")
                    .scaledFont(size: 19, weight: .bold, design: .serif)
                Text("Every spoken \(LearningLanguage.from(board.languageId).name) cue stamped — including your weak words.")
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

    private func handleTileTap(index: Int, tile: BingoTile) {
        store.recordLearningInteraction()
        guard !isFullHouse, !stampedIndices.contains(index) else { return }
        if paceMode == .arcadeRush && secondsRemaining == 0 { return }
        guard let cue = activeCue else { return }

        if tile.id == cue.id {
            stampedIndices.insert(index)
            justStampedIndex = index
            wrongTileIndex = nil
            showTranscript = false
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)

            let updatedLines = PracticeLoungeEngine.bingoWinningLines(stampedIndices: stampedIndices, gridSize: board.gridSize)
            if !updatedLines.isEmpty && !awardedFirstLine {
                awardedFirstLine = true
                wonLines = updatedLines
                celebrationToken += 1
                let award = store.completePracticeLoungeGame(
                    kind: .audioBingo,
                    puzzleId: board.id,
                    languageId: board.languageId,
                    cefrLevel: board.cefrLevel,
                    overrideBaseXP: 30,
                    arcadeRushBonusXP: (paceMode == .arcadeRush && secondsRemaining >= 15) ? 10 : 0,
                    clearedMistakeIds: board.tiles.compactMap(\.mistakeRecordId)
                )
                onCompleted(award, "Bingo line cleared")
            } else {
                wonLines = updatedLines
            }

            if stampedIndices.count == board.tiles.count {
                isFullHouse = true
                celebrationToken += 1
                PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
                let bonus = store.completePracticeLoungeGame(
                    kind: .audioBingo,
                    puzzleId: "\(board.id)-fullhouse",
                    languageId: board.languageId,
                    cefrLevel: board.cefrLevel,
                    overrideBaseXP: 25,
                    stampToday: false
                )
                onCompleted(bonus, "Full House Bingo")
            } else {
                cueIndex = min(board.callerQueueIds.count - 1, cueIndex + 1)
                if let next = activeCue, !audio.isMuted && !store.isPlayListeningMuted() {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                        audio.speak(next.spokenSentence, languageId: board.languageId)
                    }
                }
            }
        } else {
            justStampedIndex = nil
            wrongTileIndex = index
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                if wrongTileIndex == index { wrongTileIndex = nil }
            }
        }
    }

    private func startNewCard() {
        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
        board = onBuildNewBoard()
        cueIndex = 0
        stampedIndices = []
        wonLines = []
        wrongTileIndex = nil
        justStampedIndex = nil
        showTranscript = false
        isFullHouse = false
        secondsRemaining = 60
        awardedFirstLine = false
    }
}
