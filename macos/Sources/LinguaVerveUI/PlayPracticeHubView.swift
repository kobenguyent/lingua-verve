import SwiftUI
import LinguaVerveCore

/// Reimagined Golden Gate Editorial Practice Lounge (Spec 005 · Issue #8).
/// Unites 4 cozy, joyful mini-games (Mini Crossword, Audio Vocab Bingo, Word Connections,
/// and Story Lounge with Funny Readings + Mad Libs), a quiet 4-dot Daily Stamp Constellation,
/// Stealth Weak-Word weaving, a Playable Words Bank, and existing Quick Drills.
public struct PlayPracticeHubView: View {
    private enum BottomDeckTab: String, CaseIterable, Identifiable {
        case weakWords
        case wordsBank
        case quickDrills

        var id: String { rawValue }
        var title: String {
            switch self {
            case .weakWords: return "Stealth Weak Words"
            case .wordsBank: return "Playable Words Bank"
            case .quickDrills: return "Quick Drills"
            }
        }
    }

    private enum ActiveLoungeGame: Identifiable {
        case crossword(CrosswordPuzzle)
        case bingo(BingoBoard)
        case connections(ConnectionsPuzzle)
        case storyLounge(episode: FunnyReadingEpisode, madLib: MadLibTemplate, allEpisodes: [FunnyReadingEpisode])

        var id: String {
            switch self {
            case .crossword(let p): return "cw-\(p.id)"
            case .bingo(let b): return "bg-\(b.id)"
            case .connections(let c): return "cn-\(c.id)"
            case .storyLounge(let ep, _, _): return "st-\(ep.id)"
            }
        }
    }

    private struct PracticeSessionLaunch: Identifiable {
        let id = UUID()
        let title: String
        let topic: PlayTopicUnit
        let deck: PlayLessonSessionDeck
    }

    @Bindable var store: CurriculumStore
    @Binding public var isFocusSessionActive: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let audio = NativeAudioEngine.shared
    private let catalog = PracticeLoungeCatalogService.shared

    @State private var bottomTab: BottomDeckTab = .weakWords
    @State private var searchQuery: String = ""
    @State private var hoveredGame: PracticeLoungeGameKind? = nil
    @State private var activeGame: ActiveLoungeGame? = nil
    @State private var activePracticeSheet: PracticeSessionLaunch? = nil
    @State private var activeStoryLaunch: PlayActivitySelection? = nil
    @State private var toastMessage: String? = nil
    @State private var boardSeedCounter: Int = 0

    public init(store: CurriculumStore, isFocusSessionActive: Binding<Bool> = .constant(false)) {
        self.store = store
        self._isFocusSessionActive = isFocusSessionActive
    }

    // MARK: - Derived State

    private var languageId: String {
        LearningLanguage.normalize(store.courseLanguageId)
    }

    private var languageName: String {
        LearningLanguage.from(languageId).name
    }

    private var mistakes: [PlayMistakeRecord] {
        store.playMistakes(for: languageId)
    }

    private var levelTopics: [PlayTopicUnit] {
        store.playTopics(for: store.courseLevel, languageId: languageId)
    }

    private var activeTopic: PlayTopicUnit? {
        let activeNum = store.activePlayTopicNumber(for: store.courseLevel)
        return levelTopics.first(where: { $0.topicNumber == activeNum }) ?? levelTopics.first
    }

    private var savedWords: [SavedLoungeWord] {
        store.savedLoungeWords(for: languageId)
    }

    private var todayISO: String {
        store.practiceTodayISO()
    }

    private var loungeState: PracticeLoungeState {
        store.practiceLoungeState
    }

    private var stampedCountToday: Int {
        loungeState.stampedCountToday(todayISO: todayISO)
    }

    private var nextRecommendedGame: PracticeLoungeGameKind {
        loungeState.nextUnstampedGame(todayISO: todayISO)
    }

    private var vocabularyItems: [(id: String, target: String, english: String, isSaved: Bool, savedId: String?)] {
        var results: [(id: String, target: String, english: String, isSaved: Bool, savedId: String?)] = []
        var seen = Set<String>()

        for saved in savedWords {
            let key = saved.word.lowercased()
            guard seen.insert(key).inserted else { continue }
            results.append((id: "saved-\(saved.id)", target: saved.word, english: saved.meaning, isSaved: true, savedId: saved.id))
        }
        for topic in levelTopics {
            for pair in topic.matchPairs {
                let key = pair.german.lowercased()
                guard seen.insert(key).inserted else { continue }
                results.append((id: "\(topic.id)-\(pair.id)", target: pair.german, english: pair.english, isSaved: false, savedId: nil))
            }
        }

        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return Array(results.prefix(24)) }
        return results.filter {
            $0.target.lowercased().contains(q) || $0.english.lowercased().contains(q)
        }
    }

    // MARK: - Body

    public var body: some View {
        ZStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 26) {
                    if let toastMessage {
                        toastBanner(toastMessage)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    unboxedEditorialHero

                    gameCardsGrid

                    unifiedBottomDeck
                }
                .padding(.horizontal, 28)
                .padding(.top, 24)
                .padding(.bottom, 34)
                .frame(maxWidth: 1120, alignment: .topLeading)
                .frame(maxWidth: .infinity)
            }
            .opacity(isAnyOverlayActive ? 0 : 1)
            .animation(reduceMotion ? .none : LVMotion.stageDissolve, value: isAnyOverlayActive)

            // 4 Full-Bleed Practice Lounge Game Stages
            if let game = activeGame {
                gameStageView(game)
                    .id(game.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
                    .zIndex(120)
            }

            // Existing Full-Bleed Focus Mode for Legacy Quick Drills
            if let launch = activePracticeSheet {
                practiceFocusView(launch)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
                    .zIndex(100)
            }

            if let selection = activeStoryLaunch {
                PlayStoryAndQuestView(
                    store: store,
                    topic: selection.topic,
                    lesson: selection.lesson,
                    initialSubStep: 1,
                    onEarnedXP: { gained in
                        flashToast("+\(gained) XP · Dialogue episode completed")
                    },
                    onDismiss: {
                        withAnimation(reduceMotion ? .none : LVMotion.stageDissolve) {
                            activeStoryLaunch = nil
                        }
                    }
                )
                .id(selection.id)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity)
                .zIndex(110)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: isAnyOverlayActive) { _, active in
            isFocusSessionActive = active
        }
        .onDisappear {
            isFocusSessionActive = false
        }
        .trackLearningSession(
            store: store,
            activity: .practiceLounge,
            languageId: languageId,
            cefrLevel: store.courseLevel
        )
    }

    private var isAnyOverlayActive: Bool {
        activeGame != nil || activePracticeSheet != nil || activeStoryLaunch != nil
    }

    // MARK: - 1. Unboxed Editorial Hero & Daily Stamp Constellation

    private var unboxedEditorialHero: some View {
        let sapphire = LVPalette.sapphire(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)
        let gold = LVPalette.flameAmber(for: colorScheme)
        let nextGame = nextRecommendedGame
        let weakText: String = {
            guard loungeState.stealthMistakesEnabled, !mistakes.isEmpty else {
                return "Free relaxed play mode"
            }
            let count = min(3, mistakes.count)
            return "\(count) weak word\(count == 1 ? "" : "s") woven quietly into today’s play"
        }()

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: 24) {
                heroCopy(sapphire: sapphire, weakText: weakText)
                Spacer(minLength: 16)
                heroActions(nextGame: nextGame, emerald: emerald, gold: gold)
            }
            VStack(alignment: .leading, spacing: 18) {
                heroCopy(sapphire: sapphire, weakText: weakText)
                heroActions(nextGame: nextGame, emerald: emerald, gold: gold)
            }
        }
        .padding(.horizontal, 4)
    }

    private func heroCopy(sapphire: Color, weakText: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("\(languageName) · \(store.courseLevel.rawValue)")
                    .lvFont(13, weight: .semibold)
                    .foregroundStyle(sapphire)
                Text("/")
                    .lvFont(13, weight: .regular)
                    .foregroundStyle(.tertiary)
                Text(weakText)
                    .lvFont(13, weight: .medium)
                    .foregroundStyle(.secondary)
            }
            Text("Practice Lounge")
                .scaledFont(size: 34, weight: .bold, design: .serif)
                .foregroundStyle(.primary)
            Text("Play to unwind, laugh, and absorb \(languageName) naturally — zero heart penalties, real voice audio, and smart stealth review.")
                .lvFont(15.5, weight: .regular)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 580, alignment: .leading)
        }
    }

    private func heroActions(nextGame: PracticeLoungeGameKind, emerald: Color, gold: Color) -> some View {
        VStack(alignment: .trailing, spacing: 12) {
            HStack(spacing: 10) {
                // Cozy Pace / Arcade Rush Toggle
                Button {
                    PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                    let next: PracticePaceMode = loungeState.paceMode == .cozy ? .arcadeRush : .cozy
                    withAnimation(reduceMotion ? .none : LVMotion.softBloom) {
                        store.setPracticePaceMode(next)
                    }
                } label: {
                    let isCozy = loungeState.paceMode == .cozy
                    let tint = isCozy ? emerald : gold
                    HStack(spacing: 6) {
                        Circle()
                            .fill(tint)
                            .frame(width: 6, height: 6)
                        Text(loungeState.paceMode.displayLabel)
                            .lvFont(12.5, weight: .semibold)
                            .foregroundStyle(tint)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        Capsule(style: .continuous)
                            .fill(tint.opacity(0.11))
                            .overlay(Capsule(style: .continuous).strokeBorder(tint.opacity(0.28), lineWidth: 1))
                    )
                }
                .buttonStyle(.plain)

                Button {
                    launchGame(nextGame)
                } label: {
                    Label("Play \(nextGame.displayTitle)", systemImage: "play.fill")
                        .lvFont(14, weight: .semibold)
                }
                .buttonStyle(LVPrimaryPillButtonStyle(isGold: false))
            }

            // Quiet 4-Dot Daily Stamp Constellation
            HStack(spacing: 8) {
                Text("Today’s stamps")
                    .lvFont(12.5, weight: .medium)
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ForEach(PracticeLoungeGameKind.allCases) { kind in
                        let done = loungeState.isStampedToday(kind, todayISO: todayISO)
                        Circle()
                            .fill(done ? emerald : Color.primary.opacity(0.16))
                            .frame(width: 9, height: 9)
                            .shadow(color: done ? emerald.opacity(0.55) : .clear, radius: 5)
                            .accessibilityLabel("\(kind.displayTitle): \(done ? "stamped" : "pending")")
                    }
                }
                Text("\(stampedCountToday)/4")
                    .scaledFont(size: 12, weight: .semibold, design: .monospaced)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 2. 2×2 Living Game Cards

    private var gameCardsGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 380), spacing: 18)], spacing: 18) {
            ForEach(PracticeLoungeGameKind.allCases) { kind in
                loungeGameCard(kind)
            }
        }
    }

    private func gameAccent(_ kind: PracticeLoungeGameKind) -> Color {
        switch kind {
        case .crossword: return LVPalette.sapphire(for: colorScheme)
        case .audioBingo: return LVPalette.emerald(for: colorScheme)
        case .wordConnections: return LVPalette.flameAmber(for: colorScheme)
        case .storyLounge: return LVPalette.plum(for: colorScheme)
        }
    }

    private func gameMetadata(_ kind: PracticeLoungeGameKind) -> (title: String, description: String, footer: String, cta: String) {
        switch kind {
        case .crossword:
            let curated = catalog.pickCrossword(languageId: languageId, level: store.courseLevel)
            let title = curated?.title ?? "\(languageName) Mini Crossword"
            let footer = languageId == "japanese" ? "Kana tap board · 3 min · +\(kind.baseXP) XP" : "Keyboard flow · 3 min · +\(kind.baseXP) XP"
            return (title, "Intersecting word clues with spoken audio hints and zero-penalty letter peeks.", footer, "Play")
        case .audioBingo:
            let title = "\(languageName) Audio Bingo"
            let weakNote = (loungeState.stealthMistakesEnabled && !mistakes.isEmpty) ? "Weaves in weak words" : "Relaxed listening"
            return (title, "Hear a natural spoken sentence, stamp the matching tile, and light up winning lines.", "\(weakNote) · 2 min · +55 XP", "Play")
        case .wordConnections:
            let curated = catalog.pickConnections(languageId: languageId, level: store.courseLevel)
            let title = curated?.title ?? "\(languageName) Word Connections"
            return (title, "Uncover 4 hidden word families across 16 tiles — from café staples to sneaky false friends.", "Spoken tiles · Unlimited tries · +\(kind.baseXP) XP", "Play")
        case .storyLounge:
            return ("Funny Stories & Silly Maker", "Tap any word inside a charming micro-story, or build an absurd Mad Libs tale to hear aloud.", "Graded read + Mad Libs · +\(kind.baseXP) XP", "Open")
        }
    }

    private func loungeGameCard(_ kind: PracticeLoungeGameKind) -> some View {
        let accent = gameAccent(kind)
        let meta = gameMetadata(kind)
        let isHovered = hoveredGame == kind
        let isStamped = loungeState.isStampedToday(kind, todayISO: todayISO)
        let emerald = LVPalette.emerald(for: colorScheme)

        return Button {
            launchGame(kind)
        } label: {
            LVGlassCard(cornerRadius: LVRadius.panel, contentPadding: 24) {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top, spacing: 18) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Text(kind.eyebrowLabel)
                                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                                    .foregroundStyle(accent)
                                if isStamped {
                                    HStack(spacing: 4) {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 9.5, weight: .bold))
                                        Text("Done")
                                            .lvFont(11, weight: .semibold)
                                    }
                                    .foregroundStyle(emerald)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(emerald.opacity(0.13)))
                                }
                            }

                            Text(meta.title)
                                .scaledFont(size: 22, weight: .bold, design: .serif)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)

                            Text(meta.description)
                                .lvFont(14, weight: .regular)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 0)

                        PracticeCardMiniature(
                            kind: kind,
                            languageId: languageId,
                            isHovered: isHovered
                        )
                    }

                    Rectangle()
                        .fill(LVPalette.hairline(for: colorScheme))
                        .frame(height: 1)

                    HStack {
                        Text(meta.footer)
                            .lvFont(12.5, weight: .medium)
                            .foregroundStyle(.secondary)
                        Spacer()
                        HStack(spacing: 5) {
                            Text(meta.cta)
                                .lvFont(13.5, weight: .semibold)
                            Image(systemName: "arrow.right")
                                .font(.system(size: 12, weight: .semibold))
                                .offset(x: (isHovered && !reduceMotion) ? 3 : 0)
                        }
                        .foregroundStyle(accent)
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: LVRadius.panel, style: .continuous)
                    .strokeBorder(isHovered ? accent.opacity(0.32) : Color.clear, lineWidth: 1)
            )
            .offset(y: (isHovered && !reduceMotion) ? -2.5 : 0)
            .animation(reduceMotion ? .none : LVMotion.silkGlide, value: isHovered)
        }
        .buttonStyle(.plain)
        #if os(macOS)
        .onHover { inside in
            hoveredGame = inside ? kind : (hoveredGame == kind ? nil : hoveredGame)
        }
        #endif
    }

    // MARK: - 3. Unified Bottom Deck (Stealth Weak Words | Playable Words Bank | Quick Drills)

    private var unifiedBottomDeck: some View {
        LVGlassCard(cornerRadius: LVRadius.panel, contentPadding: 22) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    // Sliding Segmented Tab Control
                    HStack(spacing: 4) {
                        ForEach(BottomDeckTab.allCases) { tab in
                            let selected = bottomTab == tab
                            Button {
                                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                                withAnimation(reduceMotion ? .none : LVMotion.softBloom) {
                                    bottomTab = tab
                                }
                            } label: {
                                Text(tabLabel(for: tab))
                                    .lvFont(12.5, weight: selected ? .semibold : .medium)
                                    .foregroundStyle(selected ? .primary : .secondary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(selected ? LVPalette.surfaceElevated(for: colorScheme) : Color.clear)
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

                    Spacer(minLength: 8)

                    bottomDeckTrailingAction
                }

                Group {
                    switch bottomTab {
                    case .weakWords:
                        weakWordsContent
                    case .wordsBank:
                        wordsBankContent
                    case .quickDrills:
                        quickDrillsContent
                    }
                }
                .transition(.opacity)
                .animation(reduceMotion ? .none : LVMotion.stageDissolve, value: bottomTab)
            }
        }
    }

    private func tabLabel(for tab: BottomDeckTab) -> String {
        switch tab {
        case .weakWords: return "Stealth Weak Words (\(mistakes.count))"
        case .wordsBank: return "Words Bank (\(vocabularyItems.count))"
        case .quickDrills: return "Quick Drills"
        }
    }

    @ViewBuilder
    private var bottomDeckTrailingAction: some View {
        switch bottomTab {
        case .weakWords:
            HStack(spacing: 12) {
                Toggle(isOn: Binding(
                    get: { loungeState.stealthMistakesEnabled },
                    set: { store.setStealthMistakesEnabled($0) }
                )) {
                    Text("Auto-weave")
                        .lvFont(12.5, weight: .medium)
                        .foregroundStyle(.secondary)
                }
                .toggleStyle(.switch)
                .controlSize(.mini)

                if !mistakes.isEmpty {
                    Button {
                        launchGame(.audioBingo)
                    } label: {
                        Text("Practice in Bingo")
                            .lvFont(12.5, weight: .semibold)
                            .foregroundStyle(LVPalette.emerald(for: colorScheme))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6.5)
                            .background(Capsule().fill(LVPalette.emerald(for: colorScheme).opacity(0.13)))
                    }
                    .buttonStyle(.plain)
                }
            }

        case .wordsBank:
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    TextField("Filter words", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .lvFont(13, weight: .medium)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .frame(maxWidth: 190)
                .background(
                    Capsule(style: .continuous)
                        .fill(LVPalette.surfaceSubtle(for: colorScheme))
                        .overlay(Capsule(style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                )

                Button {
                    launchCrosswordFromWordsBank()
                } label: {
                    Text("Play Crossword")
                        .lvFont(12.5, weight: .semibold)
                        .foregroundStyle(LVPalette.sapphire(for: colorScheme))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6.5)
                        .background(Capsule().fill(LVPalette.sapphire(for: colorScheme).opacity(0.12)))
                }
                .buttonStyle(.plain)
            }

        case .quickDrills:
            EmptyView()
        }
    }

    private var weakWordsContent: some View {
        Group {
            if mistakes.isEmpty {
                HStack(spacing: 14) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(LVPalette.emerald(for: colorScheme))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Zero unresolved weak words")
                            .lvFont(15, weight: .semibold)
                        Text("Words missed in Play Path appear here automatically and weave quietly into Audio Bingo and Crosswords.")
                            .lvFont(13, weight: .regular)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        launchGame(.audioBingo)
                    } label: {
                        Text("Play Audio Bingo")
                            .lvFont(12.5, weight: .semibold)
                            .foregroundStyle(LVPalette.sapphire(for: colorScheme))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(LVPalette.sapphire(for: colorScheme).opacity(0.11)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                        ForEach(mistakes.prefix(6)) { record in
                            Button {
                                audio.speak(record.solution, languageId: languageId)
                            } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(record.solution)
                                            .lvFont(15, weight: .semibold)
                                            .foregroundStyle(.primary)
                                        Text(record.meaning)
                                            .lvFont(13, weight: .regular)
                                            .foregroundStyle(.secondary)
                                        if !record.grammarTip.isEmpty {
                                            Text(record.grammarTip)
                                                .lvFont(11.5, weight: .regular)
                                                .foregroundStyle(.tertiary)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer(minLength: 4)
                                    Image(systemName: "speaker.wave.2")
                                        .font(.system(size: 13))
                                        .foregroundStyle(LVPalette.sapphire(for: colorScheme))
                                }
                                .padding(14)
                                .background(
                                    RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                        .fill(LVPalette.surfaceSubtle(for: colorScheme))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack {
                        Button {
                            launchMistakesDrill()
                        } label: {
                            Label("Review in Classic Drill", systemImage: "play.circle")
                                .lvFont(12.5, weight: .semibold)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button("Clear Weak Words") {
                            store.clearPlayMistakes(for: languageId)
                        }
                        .buttonStyle(.plain)
                        .lvFont(12.5, weight: .medium)
                        .foregroundStyle(.tertiary)
                    }
                }
            }
        }
    }

    private var wordsBankContent: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
            ForEach(vocabularyItems.prefix(12), id: \.id) { entry in
                HStack(spacing: 10) {
                    Button {
                        audio.speak(entry.target, languageId: languageId)
                    } label: {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 5) {
                                    Text(entry.target)
                                        .lvFont(14.5, weight: .semibold)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    if entry.isSaved {
                                        Circle()
                                            .fill(LVPalette.plum(for: colorScheme))
                                            .frame(width: 5.5, height: 5.5)
                                    }
                                }
                                Text(entry.english)
                                    .lvFont(12.5, weight: .regular)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "speaker.wave.2")
                                .font(.system(size: 12))
                                .foregroundStyle(LVPalette.sapphire(for: colorScheme).opacity(0.8))
                        }
                    }
                    .buttonStyle(.plain)

                    if let savedId = entry.savedId {
                        Button {
                            store.removeSavedLoungeWord(id: savedId)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove saved word")
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: LVRadius.tile, style: .continuous)
                        .fill(LVPalette.surfaceSubtle(for: colorScheme))
                )
            }
        }
    }

    private var quickDrillsContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Button {
                    launchListenOnlyWorkout()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "headphones")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(LVPalette.sapphire(for: colorScheme))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Listen-Only Workout")
                                .lvFont(14.5, weight: .semibold)
                                .foregroundStyle(.primary)
                            Text("6 rapid audio cards from \(store.courseLevel.rawValue)")
                                .lvFont(12.5, weight: .regular)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(LVPalette.sapphire(for: colorScheme))
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous).fill(LVPalette.surfaceSubtle(for: colorScheme)))
                }
                .buttonStyle(.plain)
                .disabled(levelTopics.isEmpty)

                Button {
                    launchMistakesDrill()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(LVPalette.flameAmber(for: colorScheme))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Mistakes Drill")
                                .lvFont(14.5, weight: .semibold)
                                .foregroundStyle(.primary)
                            Text(mistakes.isEmpty ? "All clear" : "\(mistakes.count) saved cards")
                                .lvFont(12.5, weight: .regular)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(LVPalette.flameAmber(for: colorScheme))
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous).fill(LVPalette.surfaceSubtle(for: colorScheme)))
                }
                .buttonStyle(.plain)
                .disabled(mistakes.isEmpty)
                .opacity(mistakes.isEmpty ? 0.48 : 1)
            }

            if !levelTopics.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("PLAY PATH DIALOGUE EPISODES · \(store.courseLevel.rawValue)")
                        .scaledFont(size: 11, weight: .bold, design: .monospaced)
                        .foregroundStyle(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(levelTopics.prefix(6)) { topic in
                                if let storyLesson = topic.lessons.first(where: { $0.kind == .storyEpisode }) {
                                    Button {
                                        activeStoryLaunch = PlayActivitySelection(topic: topic, lesson: storyLesson, initialSubStep: 1)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(topic.subStage)
                                                .scaledFont(size: 11, weight: .bold, design: .monospaced)
                                                .foregroundStyle(LVPalette.flameAmber(for: colorScheme))
                                            Text(topic.story.title)
                                                .lvFont(13.5, weight: .semibold)
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .background(RoundedRectangle(cornerRadius: LVRadius.tile, style: .continuous).fill(LVPalette.surfaceSubtle(for: colorScheme)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Game Stage Router

    @ViewBuilder
    private func gameStageView(_ game: ActiveLoungeGame) -> some View {
        switch game {
        case .crossword(let puzzle):
            PracticeCrosswordView(
                store: store,
                puzzle: puzzle,
                onCompleted: { award, label in
                    flashToast("+\(award.totalXP) XP · \(label)")
                },
                onNextGame: {
                    launchGame(.audioBingo)
                },
                onClose: { closeActiveGame() }
            )

        case .bingo(let board):
            PracticeAudioBingoView(
                store: store,
                board: board,
                paceMode: loungeState.paceMode,
                onBuildNewBoard: {
                    boardSeedCounter += 1
                    return buildBingoBoard(seed: boardSeedCounter)
                },
                onCompleted: { award, label in
                    flashToast("+\(award.totalXP) XP · \(label)")
                },
                onNextGame: {
                    launchGame(.wordConnections)
                },
                onClose: { closeActiveGame() }
            )

        case .connections(let puzzle):
            PracticeConnectionsView(
                store: store,
                puzzle: puzzle,
                onCompleted: { award, label in
                    flashToast("+\(award.totalXP) XP · \(label)")
                },
                onNextGame: {
                    launchGame(.storyLounge)
                },
                onClose: { closeActiveGame() }
            )

        case .storyLounge(let episode, let madLib, let allEpisodes):
            PracticeStoryLoungeView(
                store: store,
                episode: episode,
                madLib: madLib,
                availableEpisodes: allEpisodes,
                onCompleted: { award, label in
                    flashToast("+\(award.totalXP) XP · \(label)")
                },
                onClose: { closeActiveGame() }
            )
        }
    }

    // MARK: - Launchers

    private func launchGame(_ kind: PracticeLoungeGameKind) {
        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
        let completedSet = Set(loungeState.completedPuzzleIds)
        boardSeedCounter += 1

        withAnimation(reduceMotion ? .none : LVMotion.stageDissolve) {
            switch kind {
            case .crossword:
                let curated = catalog.pickCrossword(
                    languageId: languageId,
                    level: store.courseLevel,
                    excluding: completedSet,
                    rotation: boardSeedCounter
                )
                if let curated {
                    activeGame = .crossword(curated)
                }

            case .audioBingo:
                activeGame = .bingo(buildBingoBoard(seed: boardSeedCounter))

            case .wordConnections:
                if let puzzle = catalog.pickConnections(
                    languageId: languageId,
                    level: store.courseLevel,
                    excluding: completedSet,
                    rotation: boardSeedCounter
                ) {
                    activeGame = .connections(puzzle)
                }

            case .storyLounge:
                let allEpisodes = catalog.funnyReadings(for: languageId)
                let episode = catalog.pickFunnyReading(
                    languageId: languageId,
                    level: store.courseLevel,
                    excluding: completedSet,
                    rotation: boardSeedCounter
                ) ?? allEpisodes.first
                let madLib = catalog.pickMadLib(
                    languageId: languageId,
                    level: store.courseLevel,
                    rotation: boardSeedCounter
                )
                if let episode, let madLib {
                    activeGame = .storyLounge(episode: episode, madLib: madLib, allEpisodes: allEpisodes)
                }
            }
        }
    }

    private func launchCrosswordFromWordsBank() {
        let candidates: [PracticeLoungeEngine.CrosswordWordCandidate] = vocabularyItems.prefix(18).map {
            .init(displayWord: $0.target, clue: $0.english, isWeakWord: false)
        } + mistakes.prefix(6).map {
            .init(displayWord: $0.solution, clue: $0.meaning, isWeakWord: true, mistakeRecordId: $0.id)
        }
        let dynamic = PracticeLoungeEngine.buildDynamicCrossword(
            id: "words-bank-\(languageId)-\(boardSeedCounter)",
            languageId: languageId,
            cefrLevel: store.courseLevel,
            candidates: candidates,
            title: "\(languageName) Words Bank Mini",
            subtitle: "Synthesized directly from your saved and active vocabulary"
        )
        if let dynamic {
            withAnimation(reduceMotion ? .none : LVMotion.stageDissolve) {
                activeGame = .crossword(dynamic)
            }
        } else {
            launchGame(.crossword)
        }
    }

    private func buildBingoBoard(seed: Int) -> BingoBoard {
        PracticeLoungeEngine.buildBingoBoard(
            languageId: languageId,
            cefrLevel: store.courseLevel,
            topics: levelTopics,
            mistakes: mistakes,
            savedWords: savedWords,
            stealthEnabled: loungeState.stealthMistakesEnabled,
            gridSize: 3,
            seed: seed
        )
    }

    private func closeActiveGame() {
        withAnimation(reduceMotion ? .none : LVMotion.stageDissolve) {
            activeGame = nil
        }
    }

    private func launchMistakesDrill() {
        guard let topic = activeTopic else { return }
        let deck = PlayTemplateEngine.buildMistakesDrillDeck(
            mistakes: mistakes,
            languageId: languageId,
            cefrLevel: store.courseLevel
        )
        guard !deck.cards.isEmpty else { return }
        activePracticeSheet = PracticeSessionLaunch(title: "Mistakes Drill", topic: topic, deck: deck)
    }

    private func launchListenOnlyWorkout() {
        guard let topic = activeTopic else { return }
        let deck = PlayTemplateEngine.buildListenOnlyDeck(
            topics: levelTopics,
            languageId: languageId,
            cefrLevel: store.courseLevel
        )
        guard !deck.cards.isEmpty else { return }
        activePracticeSheet = PracticeSessionLaunch(title: "Listen-Only Workout", topic: topic, deck: deck)
    }

    private func practiceFocusView(_ launch: PracticeSessionLaunch) -> some View {
        let placeholderLesson = launch.topic.lessons.first ?? PlayLessonNode(
            id: "practice-node",
            code: "P.1",
            title: launch.title,
            subtitle: "Practice Lounge",
            kind: .audioCloze
        )
        let closePractice = {
            withAnimation(reduceMotion ? .none : LVMotion.stageDissolve) {
                activePracticeSheet = nil
            }
        }
        return VStack(spacing: 0) {
            HStack {
                Button(action: closePractice) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(LVPalette.surfaceSubtle(for: colorScheme)))
                }
                .buttonStyle(.plain)
                Spacer()
                Text(launch.title)
                    .lvFont(15, weight: .bold)
                Spacer()
                Color.clear.frame(width: 34, height: 34)
            }
            .frame(maxWidth: 1080)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 40)
            .padding(.top, 22)
            .padding(.bottom, 12)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 0) {
                    LVGlassCard(cornerRadius: LVRadius.card, contentPadding: 0, useMaterial: false) {
                        PlayLessonSessionView(
                            store: store,
                            topic: launch.topic,
                            lesson: placeholderLesson,
                            deck: launch.deck,
                            accentColor: LVPalette.sapphire(for: colorScheme),
                            isPracticeMode: true,
                            isMistakesBankPractice: launch.title.localizedCaseInsensitiveContains("Mistakes"),
                            onProgressChanged: { _ in },
                            onSessionCompleted: { gained in
                                flashToast("+\(gained) XP · \(launch.title) completed")
                            },
                            onAdvanceSubStep: { _ in },
                            onClose: { closePractice() }
                        )
                    }
                    .frame(maxWidth: 1080)
                    .padding(.horizontal, 40)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(GoldenGateEditorialBackdrop())
        .trackLearningSession(
            store: store,
            activity: .practiceLounge,
            languageId: launch.topic.languageId,
            cefrLevel: launch.topic.level
        )
        #if os(macOS)
        .onExitCommand { closePractice() }
        #endif
    }

    private func toastBanner(_ message: String) -> some View {
        let emerald = LVPalette.emerald(for: colorScheme)
        return HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(emerald)
            Text(message)
                .lvFont(14, weight: .semibold)
            Spacer()
            Button("Dismiss") {
                withAnimation(reduceMotion ? .none : LVMotion.softBloom) {
                    toastMessage = nil
                }
            }
            .buttonStyle(.plain)
            .lvFont(12.5, weight: .semibold)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                .fill(emerald.opacity(0.12))
                .overlay(RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous).strokeBorder(emerald.opacity(0.28), lineWidth: 1))
        )
    }

    private func flashToast(_ message: String) {
        withAnimation(reduceMotion ? .none : LVMotion.softBloom) {
            toastMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
            withAnimation(reduceMotion ? .none : LVMotion.softBloom) {
                if toastMessage == message { toastMessage = nil }
            }
        }
    }
}
