import SwiftUI
import LinguaVerveCore

// MARK: - Full-Bleed Story Lounge: Funny Graded Readings + Silly Story Maker (Spec 005 · SC-05)

public struct PracticeStoryLoungeView: View {
    private enum LoungeStoryTab: String, CaseIterable, Identifiable {
        case reading
        case madLibs

        var id: String { rawValue }
        var label: String {
            switch self {
            case .reading: return "Funny Reading"
            case .madLibs: return "Silly Story Maker"
            }
        }
    }

    @Bindable var store: CurriculumStore
    public let initialEpisode: FunnyReadingEpisode
    public let initialMadLib: MadLibTemplate
    public let availableEpisodes: [FunnyReadingEpisode]
    public var onCompleted: (PlayXPAwardBreakdown, String) -> Void
    public var onClose: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let audio = NativeAudioEngine.shared

    @State private var activeTab: LoungeStoryTab = .reading
    @State private var episode: FunnyReadingEpisode
    @State private var madLib: MadLibTemplate
    @State private var slowPlayback: Bool = false
    @State private var activeToken: StoryGlossToken? = nil
    @State private var selectedAnswers: [String: Int] = [:]
    @State private var readingCompleted: Bool = false
    @State private var madLibPicks: [String: MadLibChoice] = [:]
    @State private var madLibRevealed: Bool = false
    @State private var aiStatusMessage: String? = nil
    @State private var isGeneratingAI: Bool = false
    @State private var celebrationToken: Int = 0

    public init(
        store: CurriculumStore,
        episode: FunnyReadingEpisode,
        madLib: MadLibTemplate,
        availableEpisodes: [FunnyReadingEpisode],
        onCompleted: @escaping (PlayXPAwardBreakdown, String) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.store = store
        self.initialEpisode = episode
        self.initialMadLib = madLib
        self.availableEpisodes = availableEpisodes
        self.onCompleted = onCompleted
        self.onClose = onClose
        self._episode = State(initialValue: episode)
        self._madLib = State(initialValue: madLib)
    }

    private var allMadLibPicked: Bool {
        madLib.slots.allSatisfy { madLibPicks[$0.slotKey] != nil }
    }

    public var body: some View {
        let plum = LVPalette.plum(for: colorScheme)
        let sapphire = LVPalette.sapphire(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)
        let gold = LVPalette.flameAmber(for: colorScheme)

        return ZStack {
            GoldenGateEditorialBackdrop()

            VStack(spacing: 0) {
                topBar(plum: plum)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 22) {
                        LVGlassCard(cornerRadius: LVRadius.card, contentPadding: 28) {
                            Group {
                                if activeTab == .reading {
                                    readingContent(plum: plum, sapphire: sapphire, emerald: emerald, gold: gold)
                                        .transition(.opacity)
                                } else {
                                    madLibsContent(plum: plum, sapphire: sapphire, gold: gold)
                                        .transition(.opacity)
                                }
                            }
                            .animation(reduceMotion ? .none : LVMotion.stageDissolve, value: activeTab)
                        }
                        .frame(maxWidth: 880)
                        .padding(.horizontal, 28)
                        .padding(.bottom, 32)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            PracticeCelebrationMotesView(triggerToken: celebrationToken)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #if os(macOS)
        .onExitCommand { onClose() }
        #endif
        .trackLearningSession(
            store: store,
            activity: .practiceLounge,
            languageId: episode.languageId,
            cefrLevel: episode.cefrLevel
        )
    }

    private func topBar(plum: Color) -> some View {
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
                Text("Story Lounge")
                    .scaledFont(size: 20, weight: .bold, design: .serif)
                Text("Tap-any-word reading and playful Mad Libs")
                    .lvFont(13, weight: .regular)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            // Smooth segmented tab switch
            HStack(spacing: 4) {
                ForEach(LoungeStoryTab.allCases) { tab in
                    let isSelected = activeTab == tab
                    Button {
                        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                        withAnimation(reduceMotion ? .none : LVMotion.stageDissolve) {
                            activeTab = tab
                        }
                    } label: {
                        Text(tab.label)
                            .lvFont(13, weight: isSelected ? .semibold : .medium)
                            .foregroundStyle(isSelected ? .primary : .secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? LVPalette.surfaceElevated(for: colorScheme) : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(
                Capsule(style: .continuous)
                    .fill(LVPalette.surfaceSubtle(for: colorScheme))
                    .overlay(Capsule(style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
            )
        }
        .frame(maxWidth: 880)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }

    // MARK: - Funny Graded Reading

    private func readingContent(plum: Color, sapphire: Color, emerald: Color, gold: Color) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(episode.badge.uppercased())
                        .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                        .foregroundStyle(plum)
                    Text(episode.title)
                        .scaledFont(size: 28, weight: .bold, design: .serif)
                        .foregroundStyle(.primary)
                    Text("\(episode.englishTitle) · \(episode.summary)")
                        .lvFont(13.5, weight: .regular)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                HStack(spacing: 8) {
                    Button {
                        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                        audio.speak(
                            episode.spokenFullText,
                            languageId: episode.languageId,
                            slow: slowPlayback,
                            trackId: "story:\(episode.id)"
                        )
                    } label: {
                        Label("Read Aloud", systemImage: "speaker.wave.2.fill")
                            .lvFont(13, weight: .semibold)
                    }
                    .buttonStyle(LVPrimaryPillButtonStyle(isGold: false))

                    Button {
                        slowPlayback.toggle()
                        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                    } label: {
                        Text(slowPlayback ? "0.75×" : "1.0×")
                            .scaledFont(size: 12.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8.5)
                            .background(Capsule().fill(LVPalette.surfaceSubtle(for: colorScheme)))
                    }
                    .buttonStyle(.plain)
                }
            }

            ShadowCompareStripView(
                targetText: episode.spokenFullText,
                languageId: episode.languageId,
                trackId: "story:\(episode.id)",
                allowShadowing: true
            )

            // Inline Tap-Any-Word Gloss Bar
            HStack(spacing: 12) {
                if let token = activeToken {
                    Text(token.text)
                        .lvFont(15.5, weight: .bold)
                        .foregroundStyle(.primary)
                    Text("→")
                        .foregroundStyle(.secondary)
                    Text(token.gloss)
                        .lvFont(15, weight: .semibold)
                        .foregroundStyle(plum)
                    Spacer(minLength: 8)
                    Button {
                        audio.speak(token.baseWord, languageId: episode.languageId)
                    } label: {
                        Label("Hear", systemImage: "speaker.wave.2")
                            .lvFont(12.5, weight: .semibold)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(LVPalette.surfaceElevated(for: colorScheme)))
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.saveLoungeWord(languageId: episode.languageId, word: token.baseWord, meaning: token.gloss)
                        PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
                        aiStatusMessage = "Saved “\(token.baseWord)” to your Playable Words Bank."
                    } label: {
                        Text("+ Save")
                            .lvFont(12.5, weight: .semibold)
                            .foregroundStyle(emerald)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(emerald.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("Tap any word in the passage below for instant translation and pronunciation.")
                        .lvFont(13.5, weight: .regular)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 48)
            .background(
                RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                    .fill(activeToken != nil ? plum.opacity(0.10) : LVPalette.surfaceSubtle(for: colorScheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                            .strokeBorder(activeToken != nil ? plum.opacity(0.28) : LVPalette.hairline(for: colorScheme), lineWidth: 1)
                    )
            )
            .animation(reduceMotion ? .none : LVMotion.softBloom, value: activeToken?.id)

            // Editorial Passage
            VStack(alignment: .leading, spacing: 18) {
                ForEach(Array(episode.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    FlowLayout(spacing: episode.languageId == "japanese" ? 2 : 6, lineSpacing: 10, alignment: .leading) {
                        ForEach(paragraph) { token in
                            let isSelected = activeToken?.id == token.id
                            Button {
                                store.recordLearningInteraction()
                                activeToken = token
                                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                                audio.speak(token.baseWord, languageId: episode.languageId)
                            } label: {
                                Text(token.text)
                                    .lvFont(18, weight: isSelected ? .semibold : .regular)
                                    .foregroundStyle(isSelected ? plum : .primary)
                                    .padding(.horizontal, 3)
                                    .padding(.vertical, 2)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(isSelected ? plum.opacity(0.14) : Color.clear)
                                    )
                                    .overlay(alignment: .bottom) {
                                        Rectangle()
                                            .stroke(style: StrokeStyle(lineWidth: 1.2, dash: [2, 2.5]))
                                            .foregroundStyle(token.isWeakWord ? gold.opacity(0.85) : plum.opacity(0.32))
                                            .frame(height: 1)
                                            .offset(y: 1)
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: LVRadius.panel, style: .continuous)
                    .fill(LVPalette.surfaceSubtle(for: colorScheme))
                    .overlay(RoundedRectangle(cornerRadius: LVRadius.panel, style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
            )

            // Comprehension Checks
            VStack(alignment: .leading, spacing: 12) {
                Text("LIGHT COMPREHENSION CHECKS")
                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)

                ForEach(Array(episode.questions.enumerated()), id: \.element.id) { idx, q in
                    let picked = selectedAnswers[q.id]
                    VStack(alignment: .leading, spacing: 10) {
                        Text("\(idx + 1). \(q.question)")
                            .lvFont(15, weight: .semibold)
                        VStack(spacing: 8) {
                            ForEach(Array(q.options.enumerated()), id: \.offset) { optIdx, option in
                                let isPicked = picked == optIdx
                                let isCorrect = optIdx == q.correctIndex
                                let bg: Color = isPicked
                                    ? (isCorrect ? emerald.opacity(0.14) : LVPalette.danger(for: colorScheme).opacity(0.13))
                                    : LVPalette.surfaceElevated(for: colorScheme)
                                let border: Color = isPicked
                                    ? (isCorrect ? emerald : LVPalette.danger(for: colorScheme))
                                    : LVPalette.hairline(for: colorScheme)
                                Button {
                                    answerQuestion(q, optionIndex: optIdx)
                                } label: {
                                    Text(option)
                                        .lvFont(14, weight: isPicked && isCorrect ? .semibold : .regular)
                                        .foregroundStyle(.primary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 11)
                                        .background(
                                            RoundedRectangle(cornerRadius: LVRadius.tile, style: .continuous)
                                                .fill(bg)
                                                .overlay(RoundedRectangle(cornerRadius: LVRadius.tile, style: .continuous).strokeBorder(border, lineWidth: 1))
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        if picked == q.correctIndex && !q.culturalNote.isEmpty {
                            Text(q.culturalNote)
                                .lvFont(13, weight: .medium)
                                .foregroundStyle(emerald)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous)
                            .fill(LVPalette.surfaceSubtle(for: colorScheme))
                    )
                }
            }

            if let aiStatusMessage {
                Text(aiStatusMessage)
                    .lvFont(13, weight: .medium)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Button {
                    Task { await generateFreshStory() }
                } label: {
                    HStack(spacing: 6) {
                        if isGeneratingAI {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "sparkles").font(.system(size: 12))
                        }
                        Text("Generate Fresh Story (AI)")
                    }
                    .lvFont(13, weight: .semibold)
                    .foregroundStyle(plum)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(plum.opacity(0.12)).overlay(Capsule().strokeBorder(plum.opacity(0.28), lineWidth: 1)))
                }
                .buttonStyle(.plain)
                .disabled(isGeneratingAI)

                if availableEpisodes.count > 1 {
                    Button {
                        switchToNextEpisode()
                    } label: {
                        Text("Next Story")
                            .lvFont(13, weight: .semibold)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(LVPalette.surfaceSubtle(for: colorScheme)))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button {
                    withAnimation(reduceMotion ? .none : LVMotion.stageDissolve) {
                        activeTab = .madLibs
                    }
                } label: {
                    Label("Try Silly Story Maker", systemImage: "arrow.right")
                        .lvFont(13, weight: .semibold)
                        .foregroundStyle(sapphire)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(sapphire.opacity(0.11)))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 6)
        }
    }

    // MARK: - Silly Story Maker (Mad Libs)

    private func madLibsContent(plum: Color, sapphire: Color, gold: Color) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("MAD LIBS GRAMMAR PLAY")
                    .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(plum)
                Text(madLib.title)
                    .scaledFont(size: 28, weight: .bold, design: .serif)
                Text(madLib.subtitle)
                    .lvFont(14, weight: .regular)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 14)], spacing: 14) {
                ForEach(Array(madLib.slots.enumerated()), id: \.element.id) { idx, slot in
                    VStack(alignment: .leading, spacing: 12) {
                        Text("\(idx + 1). \(slot.grammarRole.uppercased())")
                            .scaledFont(size: 11, weight: .bold, design: .monospaced)
                            .foregroundStyle(plum)

                        FlowLayout(spacing: 8, lineSpacing: 8, alignment: .leading) {
                            ForEach(slot.choices) { choice in
                                let isSelected = madLibPicks[slot.slotKey]?.id == choice.id
                                Button {
                                    store.recordLearningInteraction()
                                    madLibPicks[slot.slotKey] = choice
                                    PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                                    audio.speak(choice.word, languageId: madLib.languageId)
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(choice.word)
                                            .lvFont(14, weight: .semibold)
                                            .foregroundStyle(isSelected ? .white : .primary)
                                        Text(choice.meaning)
                                            .lvFont(11.5, weight: .regular)
                                            .foregroundStyle(isSelected ? Color.white.opacity(0.84) : .secondary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: LVRadius.tile, style: .continuous)
                                            .fill(isSelected ? sapphire : LVPalette.surfaceElevated(for: colorScheme))
                                            .overlay(RoundedRectangle(cornerRadius: LVRadius.tile, style: .continuous).strokeBorder(isSelected ? sapphire : LVPalette.hairline(for: colorScheme), lineWidth: 1))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous)
                            .fill(LVPalette.surfaceSubtle(for: colorScheme))
                    )
                }
            }

            HStack {
                Spacer()
                Button {
                    revealMadLib()
                } label: {
                    Text("Reveal & Listen to My Story")
                        .lvFont(14.5, weight: .semibold)
                }
                .buttonStyle(LVPrimaryPillButtonStyle(isGold: false))
                .disabled(!allMadLibPicked)
                .opacity(allMadLibPicked ? 1 : 0.42)
                Spacer()
            }

            if madLibRevealed && allMadLibPicked {
                let rendered = PracticeLoungeEngine.renderMadLib(template: madLib, picks: madLibPicks)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("YOUR CREATED STORY")
                            .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(gold)
                        Spacer()
                        Button {
                            audio.speak(rendered.targetText, languageId: madLib.languageId)
                        } label: {
                            Label("Replay", systemImage: "speaker.wave.2")
                                .lvFont(12.5, weight: .semibold)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(LVPalette.surfaceElevated(for: colorScheme)))
                        }
                        .buttonStyle(.plain)
                    }
                    Text(rendered.targetText)
                        .scaledFont(size: 20, weight: .bold, design: .serif)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(rendered.englishText)
                        .lvFont(14, weight: .regular)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(22)
                .background(
                    RoundedRectangle(cornerRadius: LVRadius.panel, style: .continuous)
                        .fill(gold.opacity(0.12))
                        .overlay(RoundedRectangle(cornerRadius: LVRadius.panel, style: .continuous).strokeBorder(gold.opacity(0.32), lineWidth: 1))
                )
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
    }

    // MARK: - Actions

    private func answerQuestion(_ q: StoryCheckQuestion, optionIndex: Int) {
        store.recordLearningInteraction()
        selectedAnswers[q.id] = optionIndex
        if optionIndex == q.correctIndex {
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            if episode.questions.allSatisfy({ selectedAnswers[$0.id] == $0.correctIndex }) && !readingCompleted {
                readingCompleted = true
                celebrationToken += 1
                PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
                let award = store.completePracticeLoungeGame(
                    kind: .storyLounge,
                    puzzleId: episode.id,
                    languageId: episode.languageId,
                    cefrLevel: episode.cefrLevel,
                    overrideBaseXP: 30
                )
                onCompleted(award, "Story completed")
            }
        } else {
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
        }
    }

    private func revealMadLib() {
        guard allMadLibPicked else { return }
        let wasRevealed = madLibRevealed
        withAnimation(reduceMotion ? .none : LVMotion.softBloom) {
            madLibRevealed = true
        }
        let rendered = PracticeLoungeEngine.renderMadLib(template: madLib, picks: madLibPicks)
        audio.speak(rendered.targetText, languageId: madLib.languageId)
        if !wasRevealed {
            celebrationToken += 1
            PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
            let award = store.completePracticeLoungeGame(
                kind: .storyLounge,
                puzzleId: "\(madLib.id)-madlib",
                languageId: madLib.languageId,
                cefrLevel: madLib.cefrLevel,
                overrideBaseXP: 25
            )
            onCompleted(award, "Silly Story created")
        }
    }

    private func switchToNextEpisode() {
        guard let currentIdx = availableEpisodes.firstIndex(where: { $0.id == episode.id }) else { return }
        let next = availableEpisodes[(currentIdx + 1) % availableEpisodes.count]
        withAnimation(reduceMotion ? .none : LVMotion.stageDissolve) {
            episode = next
            activeToken = nil
            selectedAnswers = [:]
            readingCompleted = false
            aiStatusMessage = nil
        }
    }

    private func generateFreshStory() async {
        isGeneratingAI = true
        defer { isGeneratingAI = false }
        let weakWords = store.playMistakes(for: episode.languageId).prefix(3).map(\.solution)
        let service = AIPracticeLoungeService()
        let result = await service.generateFunnyReading(
            languageId: episode.languageId,
            cefrLevel: episode.cefrLevel,
            weakWords: weakWords,
            config: store.aiConfig
        )
        switch result {
        case .generated(let fresh):
            withAnimation(reduceMotion ? .none : LVMotion.stageDissolve) {
                episode = fresh
                activeToken = nil
                selectedAnswers = [:]
                readingCompleted = false
                aiStatusMessage = "Fresh AI story crafted for \(episode.cefrLevel.rawValue)."
            }
        case .fallbackToOffline(let reason):
            aiStatusMessage = reason
        }
    }
}
