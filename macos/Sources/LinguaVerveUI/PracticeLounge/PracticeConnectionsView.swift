import SwiftUI
import LinguaVerveCore

// MARK: - Full-Bleed Word Connections Stage (Spec 005 · SC-04)

public struct PracticeConnectionsView: View {
    @Bindable var store: CurriculumStore
    public let initialPuzzle: ConnectionsPuzzle
    public var onCompleted: (PlayXPAwardBreakdown, String) -> Void
    public var onNextGame: (() -> Void)?
    public var onClose: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let audio = NativeAudioEngine.shared

    @State private var puzzle: ConnectionsPuzzle
    @State private var remainingWords: [String] = []
    @State private var selectedWords: Set<String> = []
    @State private var solvedGroups: [ConnectionsGroup] = []
    @State private var statusMessage: String? = nil
    @State private var statusIsPositive: Bool = true
    @State private var nudgeToken: Bool = false
    @State private var justSolvedId: String? = nil
    @State private var isGeneratingAI: Bool = false
    @State private var celebrationToken: Int = 0

    public init(
        store: CurriculumStore,
        puzzle: ConnectionsPuzzle,
        onCompleted: @escaping (PlayXPAwardBreakdown, String) -> Void,
        onNextGame: (() -> Void)? = nil,
        onClose: @escaping () -> Void
    ) {
        self.store = store
        self.initialPuzzle = puzzle
        self.onCompleted = onCompleted
        self.onNextGame = onNextGame
        self.onClose = onClose
        self._puzzle = State(initialValue: puzzle)
    }

    private var allSolved: Bool {
        solvedGroups.count == puzzle.groups.count
    }

    private func tierColor(_ tier: Int) -> Color {
        switch tier {
        case 0: return LVPalette.flameAmber(for: colorScheme)
        case 1: return LVPalette.emerald(for: colorScheme)
        case 2: return LVPalette.sapphire(for: colorScheme)
        default: return LVPalette.plum(for: colorScheme)
        }
    }

    public var body: some View {
        let gold = LVPalette.flameAmber(for: colorScheme)
        let sapphire = LVPalette.sapphire(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)

        return ZStack {
            GoldenGateEditorialBackdrop()

            VStack(spacing: 0) {
                topBar(gold: gold)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 22) {
                        LVGlassCard(cornerRadius: LVRadius.card, contentPadding: 26) {
                            VStack(spacing: 18) {
                                if let statusMessage {
                                    Text(statusMessage)
                                        .lvFont(14, weight: .medium)
                                        .foregroundStyle(statusIsPositive ? sapphire : gold)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 10)
                                        .frame(maxWidth: 680)
                                        .background(
                                            RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                                .fill((statusIsPositive ? sapphire : gold).opacity(0.11))
                                                .overlay(RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous).strokeBorder((statusIsPositive ? sapphire : gold).opacity(0.28), lineWidth: 1))
                                        )
                                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                                }

                                // Solved Ribbons
                                VStack(spacing: 10) {
                                    ForEach(solvedGroups) { group in
                                        let accent = tierColor(group.tier)
                                        VStack(spacing: 4) {
                                            Text(group.title.uppercased())
                                                .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                                                .foregroundStyle(accent)
                                            Text(group.words.joined(separator: "  ·  "))
                                                .lvFont(16, weight: .bold)
                                                .foregroundStyle(.primary)
                                            if !group.explanation.isEmpty {
                                                Text(group.explanation)
                                                    .lvFont(13, weight: .regular)
                                                    .foregroundStyle(.secondary)
                                                    .multilineTextAlignment(.center)
                                            }
                                        }
                                        .padding(.horizontal, 18)
                                        .padding(.vertical, 14)
                                        .frame(maxWidth: 680)
                                        .background(
                                            RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous)
                                                .fill(accent.opacity(0.14))
                                                .overlay(RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous).strokeBorder(accent.opacity(0.36), lineWidth: 1))
                                        )
                                        .scaleEffect(justSolvedId == group.id && !reduceMotion ? 1.02 : 1.0)
                                        .animation(reduceMotion ? .none : LVMotion.softBloom, value: justSolvedId)
                                    }
                                }

                                if !allSolved {
                                    LazyVGrid(
                                        columns: [GridItem(.adaptive(minimum: 136), spacing: 12)],
                                        spacing: 12
                                    ) {
                                        ForEach(remainingWords, id: \.self) { word in
                                            let isSelected = selectedWords.contains(word)
                                            Button {
                                                toggleWord(word)
                                            } label: {
                                                Text(word)
                                                    .lvFont(15, weight: .semibold)
                                                    .foregroundStyle(isSelected ? .white : .primary)
                                                    .multilineTextAlignment(.center)
                                                    .minimumScaleFactor(0.75)
                                                    .padding(.horizontal, 10)
                                                    .padding(.vertical, 18)
                                                    .frame(maxWidth: .infinity, minHeight: 58)
                                                    .background(
                                                        RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                                            .fill(isSelected ? sapphire : LVPalette.surfaceElevated(for: colorScheme))
                                                            .overlay(
                                                                RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                                                    .strokeBorder(isSelected ? sapphire : LVPalette.hairline(for: colorScheme), lineWidth: 1)
                                                            )
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .frame(maxWidth: 680)
                                    .offset(x: nudgeToken && !reduceMotion ? -4 : 0)
                                    .animation(reduceMotion ? .none : .easeInOut(duration: 0.14), value: nudgeToken)

                                    HStack(spacing: 12) {
                                        Button("Clear") {
                                            PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                                            selectedWords.removeAll()
                                        }
                                        .buttonStyle(.plain)
                                        .lvFont(13.5, weight: .medium)
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 18)
                                        .padding(.vertical, 10)
                                        .background(Capsule().fill(LVPalette.surfaceSubtle(for: colorScheme)))
                                        .disabled(selectedWords.isEmpty)
                                        .opacity(selectedWords.isEmpty ? 0.45 : 1)

                                        Button {
                                            submitSelection()
                                        } label: {
                                            Text("Check Group (\(selectedWords.count)/4)")
                                        }
                                        .buttonStyle(LVPrimaryPillButtonStyle(isGold: false))
                                        .disabled(selectedWords.count != 4)
                                        .opacity(selectedWords.count == 4 ? 1 : 0.45)
                                    }

                                    Text("Unlimited cozy tries · Tap any tile to hear pronunciation")
                                        .lvFont(12.5, weight: .regular)
                                        .foregroundStyle(.tertiary)
                                } else {
                                    HStack(spacing: 14) {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text("All 4 Threads Connected")
                                                .scaledFont(size: 19, weight: .bold, design: .serif)
                                            Text("16 \(LearningLanguage.from(puzzle.languageId).name) words mapped by meaning and nuance.")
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
                                    .frame(maxWidth: 680)
                                    .background(
                                        RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous)
                                            .fill(emerald.opacity(0.13))
                                            .overlay(RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous).strokeBorder(emerald.opacity(0.34), lineWidth: 1))
                                    )
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .frame(maxWidth: 960)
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
            loadPuzzle(initialPuzzle)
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

    private func topBar(gold: Color) -> some View {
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
                revealGentleHint()
            } label: {
                Text("Gentle Hint")
                    .lvFont(13, weight: .semibold)
                    .foregroundStyle(gold)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 7.5)
                    .background(Capsule().fill(gold.opacity(0.13)).overlay(Capsule().strokeBorder(gold.opacity(0.28), lineWidth: 1)))
            }
            .buttonStyle(.plain)
            .disabled(allSolved)
            .opacity(allSolved ? 0.45 : 1)

            Button {
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                remainingWords.shuffle()
            } label: {
                Label("Shuffle", systemImage: "shuffle")
                    .lvFont(13, weight: .medium)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7.5)
                    .background(Capsule().fill(LVPalette.surfaceSubtle(for: colorScheme)))
            }
            .buttonStyle(.plain)
            .disabled(allSolved)

            Button {
                Task { await generateFreshAIConnections() }
            } label: {
                HStack(spacing: 6) {
                    if isGeneratingAI {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "sparkles").font(.system(size: 12))
                    }
                    Text("Fresh AI")
                }
                .lvFont(12.5, weight: .semibold)
                .foregroundStyle(LVPalette.plum(for: colorScheme))
                .padding(.horizontal, 12)
                .padding(.vertical, 7.5)
                .background(Capsule().fill(LVPalette.plum(for: colorScheme).opacity(0.12)))
            }
            .buttonStyle(.plain)
            .disabled(isGeneratingAI)
        }
        .frame(maxWidth: 960)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }

    private func loadPuzzle(_ next: ConnectionsPuzzle) {
        puzzle = next
        remainingWords = PracticeLoungeEngine.deterministicShuffle(
            next.groups.flatMap(\.words),
            seed: next.id.hashValue
        )
        selectedWords = []
        solvedGroups = []
        statusMessage = nil
        justSolvedId = nil
    }

    private func toggleWord(_ word: String) {
        store.recordLearningInteraction()
        justSolvedId = nil
        if selectedWords.contains(word) {
            selectedWords.remove(word)
        } else if selectedWords.count < 4 {
            selectedWords.insert(word)
            audio.speak(word, languageId: puzzle.languageId)
        }
        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
        statusMessage = nil
    }

    private func submitSelection() {
        store.recordLearningInteraction()
        let solvedIds = Set(solvedGroups.map(\.id))
        let result = PracticeLoungeEngine.evaluateConnectionsSelection(
            Array(selectedWords),
            puzzle: puzzle,
            solvedGroupIds: solvedIds
        )

        withAnimation(reduceMotion ? .none : LVMotion.softBloom) {
            switch result {
            case .matched(let group):
                solvedGroups.append(group)
                justSolvedId = group.id
                let matchedSet = Set(group.words.map { $0.lowercased() })
                remainingWords.removeAll { matchedSet.contains($0.lowercased()) }
                selectedWords.removeAll()
                statusIsPositive = true
                statusMessage = "Discovered “\(group.title)” — \(group.explanation)"
                PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)

                if solvedGroups.count == puzzle.groups.count {
                    celebrationToken += 1
                    PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
                    let award = store.completePracticeLoungeGame(
                        kind: .wordConnections,
                        puzzleId: puzzle.id,
                        languageId: puzzle.languageId,
                        cefrLevel: puzzle.cefrLevel
                    )
                    onCompleted(award, "All 4 Connections discovered")
                }

            case .oneAway:
                statusIsPositive = false
                statusMessage = "So close — three of those belong together."
                PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
                triggerNudge()

            case .miss:
                statusIsPositive = false
                statusMessage = "Not a shared category yet — shuffle or try another thread."
                PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
                triggerNudge()
            }
        }
    }

    private func revealGentleHint() {
        let solvedIds = Set(solvedGroups.map(\.id))
        guard let next = puzzle.groups.first(where: { !solvedIds.contains($0.id) }) else { return }
        selectedWords = Set(next.words.prefix(2))
        statusIsPositive = true
        statusMessage = "Hint: look for “\(next.title)” (two words selected)."
        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
    }

    private func triggerNudge() {
        nudgeToken = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            nudgeToken = false
        }
    }

    private func generateFreshAIConnections() async {
        isGeneratingAI = true
        defer { isGeneratingAI = false }
        let service = AIPracticeLoungeService()
        let result = await service.generateConnections(
            languageId: puzzle.languageId,
            cefrLevel: puzzle.cefrLevel,
            config: store.aiConfig
        )
        switch result {
        case .generated(let fresh):
            loadPuzzle(fresh)
            statusIsPositive = true
            statusMessage = "Fresh AI Connections board ready."
        case .fallbackToOffline(let reason):
            statusIsPositive = false
            statusMessage = reason
        }
    }
}
