import SwiftUI
import LinguaVerveCore

/// Interactive DACH Story Episodes & 3-Objective Boss Roleplay Quests (Spec 004).
/// Styled with the unified Apple Glass Monolith stage matching PlayMiniGameView.
public struct PlayStoryAndQuestView: View {
    @Bindable var store: CurriculumStore
    public let topic: PlayTopicUnit
    public let lesson: PlayLessonNode
    public let initialSubStep: Int
    public var onEarnedXP: (Int) -> Void
    public var onDismiss: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Story state
    private struct RenderedBubble: Identifiable {
        let id = UUID()
        let speaker: String
        let isLearner: Bool
        let line: String
        let gloss: String
    }
    @State private var storyCursor: Int = 0
    @State private var storyBubbles: [RenderedBubble] = []
    @State private var storyWrongHint: String? = nil
    @State private var storyWrongOptionId: String? = nil
    @State private var storyDone: Bool = false
    @State private var showEnglishGlosses: Bool = true
    @State private var earnedXP: Int = 0

    // Boss Quest state
    private struct QuestMessage: Identifiable {
        let id = UUID()
        let isUser: Bool
        let text: String
        let gloss: String?
        let microFeedback: String?
        let correctedInput: String?

        init(
            isUser: Bool,
            text: String,
            gloss: String? = nil,
            microFeedback: String? = nil,
            correctedInput: String? = nil
        ) {
            self.isUser = isUser
            self.text = text
            self.gloss = gloss
            self.microFeedback = microFeedback
            self.correctedInput = correctedInput
        }
    }
    @State private var questMessages: [QuestMessage] = []
    @State private var questTurn: Int = 0
    @State private var metObjectiveIds: Set<String> = []
    @State private var usedTacticChips: Set<String> = []
    @State private var questInput: String = ""
    @State private var questRewarded: Bool = false
    @FocusState private var isComposerFocused: Bool

    // AI Remix & Live Boss Quest state (Issue #3)
    @State private var activeSubStep: Int = 1
    @State private var aiRounds: [PlayAIRemixRound] = []
    @State private var selectedAIRoundIndex: Int? = nil
    @State private var selectedVibe: PlayRemixVibe = .surprise
    @State private var isGeneratingRemix: Bool = false
    @State private var remixError: String? = nil
    @State private var useLiveAIBoss: Bool = true
    @State private var isAwaitingBossAI: Bool = false
    @State private var showAISettingsSheet: Bool = false
    @State private var reloadNonce: Int = 0
    @State private var refreshSpinAngle: Double = 0

    public init(
        store: CurriculumStore,
        topic: PlayTopicUnit,
        lesson: PlayLessonNode,
        initialSubStep: Int = 1,
        onEarnedXP: @escaping (Int) -> Void,
        onDismiss: (() -> Void)? = nil
    ) {
        self.store = store
        self.topic = topic
        self.lesson = lesson
        self.initialSubStep = min(3, max(1, initialSubStep))
        self.onEarnedXP = onEarnedXP
        self.onDismiss = onDismiss
    }

    private func closeLesson() {
        persistCurrentCheckpointIfNeeded()
        if let onDismiss {
            onDismiss()
        } else {
            dismiss()
        }
    }

    private var isStory: Bool {
        lesson.kind == .storyEpisode
    }

    private var stageAccentColor: Color {
        isStory
            ? PlayPalette.readableAmber(for: colorScheme)
            : PlayPalette.readableAmber(for: colorScheme)
    }

    private var baseXP: Int {
        isStory ? 25 : 35
    }

    private var activeAIRound: PlayAIRemixRound? {
        guard let idx = selectedAIRoundIndex, aiRounds.indices.contains(idx) else { return nil }
        return aiRounds[idx]
    }

    private var activeStory: StoryEpisodeExercise {
        activeAIRound?.story ?? topic.story
    }

    private var activeBossQuest: BossQuestExercise {
        activeAIRound?.bossQuest ?? topic.bossQuest
    }

    private var isLiveAIBossActive: Bool {
        !isStory && useLiveAIBoss && store.isPlayAIReady(for: topic.languageId)
    }

    private var stageProgress: Double {
        if isStory {
            if storyDone { return 1.0 }
            let total = max(1, activeStory.steps.count)
            return max(0.10, min(0.92, Double(storyCursor) / Double(total)))
        } else {
            if questRewarded { return 1.0 }
            let total = max(1, activeBossQuest.objectives.count)
            return max(0.10, Double(metObjectiveIds.count) / Double(total))
        }
    }

    private var isCompleted: Bool {
        isStory ? storyDone : questRewarded
    }

    public var body: some View {
        let stageContent = VStack(spacing: 0) {
            minimalTopBar

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 0) {
                    monolithCard
                        .frame(maxWidth: 1080)
                        .padding(.horizontal, 40)
                        .padding(.vertical, 16)
                }
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            minimalBottomFooter
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            celestialStageBackdrop
        }
        .onAppear {
            selectedVibe = PlayRemixVibe.defaultVibe(for: topic.level, subStep: initialSubStep)
            activeSubStep = initialSubStep
            syncRoundSelectionForSubStep(initialSubStep, autoGenerateIfNeeded: initialSubStep >= 2)
            store.prefetchPlaySubLesson(topic: topic, kind: lesson.kind, subStep: initialSubStep >= 2 ? 3 : 2)
        }
        .sheet(isPresented: $showAISettingsSheet) {
            AIProviderSheetView(store: store)
                .applyAppFontScale(store)
        }
        .focusable()
        .focusEffectDisabled()
        .onKeyPress { press in
            store.recordLearningInteraction()
            return handleKeyboardShortcut(press)
        }
        .onDisappear {
            persistCurrentCheckpointIfNeeded()
        }
        #if os(macOS)
        .onExitCommand {
            closeLesson()
        }
        #endif
        .trackLearningSession(store: store, activity: .playPath, languageId: topic.languageId, cefrLevel: topic.level)

        if onDismiss != nil {
            stageContent
        } else {
            stageContent
                .playAdaptiveLessonSheetFrame()
                .interactiveDismissDisabled(true)
        }
    }

    // MARK: - Keyboard Shortcuts

    private func handleKeyboardShortcut(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .escape {
            closeLesson()
            return .handled
        }
        guard isStory else {
            if press.key == .return && questRewarded && !isComposerFocused {
                closeLesson()
                return .handled
            }
            return .ignored
        }

        if storyDone && press.key == .return {
            closeLesson()
            return .handled
        }

        if !storyDone,
           storyCursor < activeStory.steps.count,
           let number = Int(press.characters),
           number >= 1 {
            let options = activeStory.steps[storyCursor].options
            let idx = number - 1
            if idx < options.count {
                selectStoryOption(options[idx])
                return .handled
            }
        }
        return .ignored
    }

    // MARK: - Celestial Ambient Backdrop (Unified with PlayMiniGameView)

    private var celestialStageBackdrop: some View {
        let isDark = colorScheme == .dark
        return ZStack {
            (isDark ? Color(red: 0.11, green: 0.115, blue: 0.125) : platformBackgroundColor)

            RadialGradient(
                colors: [
                    stageAccentColor.opacity(isDark ? 0.09 : 0.06),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.16),
                startRadius: 20,
                endRadius: 520
            )

            RadialGradient(
                colors: [
                    PlayPalette.primaryColor(for: .emerald).opacity(isDark ? 0.045 : 0.03),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.88),
                startRadius: 20,
                endRadius: 420
            )

            Canvas { ctx, size in
                let step: CGFloat = 28
                let dotColor = Color.primary.opacity(isDark ? 0.045 : 0.04)
                var dots = Path()
                var y: CGFloat = 14
                while y < size.height {
                    var x: CGFloat = 14
                    while x < size.width {
                        dots.addEllipse(in: CGRect(x: x, y: y, width: 1.5, height: 1.5))
                        x += step
                    }
                    y += step
                }
                ctx.fill(dots, with: .color(dotColor))
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var platformBackgroundColor: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemGroupedBackground)
        #endif
    }

    // MARK: - Minimal Top Chrome

    private var minimalTopBar: some View {
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let isDark = colorScheme == .dark

        return HStack(spacing: 16) {
            Button {
                closeLesson()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 34)
                    .background(
                        Circle()
                            .fill(Color.primary.opacity(isDark ? 0.05 : 0.06))
                            .overlay(Circle().strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
                    )
                    .contentShape(Circle())
                    .silkyHover(cornerRadius: 999, glowColor: .secondary, hoverScale: 1.07, showSheen: false)
            }
            .silkyTactile(pressedScale: 0.92)
            .help("Close lesson (Esc)")

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.09))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    isStory ? amber : PlayPalette.primaryColor(for: .sky),
                                    PlayPalette.primaryColor(for: .emerald)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(16, geo.size.width * stageProgress))
                        .shadow(color: (isCompleted ? emerald : amber).opacity(0.35), radius: 6, y: 0)
                        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: stageProgress)
                }
            }
            .frame(height: 8)

            // +XP Pill
            Text("+\(earnedXP > 0 ? earnedXP : baseXP) XP")
                .scaledFont(size: 12, weight: .bold, design: .monospaced)
                .monospacedDigit()
                .foregroundStyle(isCompleted ? emerald : amber)
                .padding(.horizontal, 11)
                .padding(.vertical, 5.5)
                .background(
                    Capsule()
                        .fill((isCompleted ? emerald : amber).opacity(0.12))
                        .overlay(Capsule().strokeBorder((isCompleted ? emerald : amber).opacity(0.28), lineWidth: 1))
                )

            // Status Pill (Goals or Story Steps)
            HStack(spacing: 5) {
                Image(systemName: isStory ? "book.closed.fill" : "flag.checkered")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(isCompleted ? emerald : amber)
                if isStory {
                    Text(storyDone ? "Done" : "\(min(storyCursor + 1, max(1, activeStory.steps.count)))/\(max(1, activeStory.steps.count))")
                        .scaledFont(size: 12.5, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(isCompleted ? emerald : .primary)
                } else {
                    Text("\(metObjectiveIds.count)/\(activeBossQuest.objectives.count) Goals")
                        .scaledFont(size: 12.5, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(isCompleted ? emerald : .primary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5.5)
            .background(
                Capsule()
                    .fill(Color.primary.opacity(isDark ? 0.055 : 0.05))
                    .overlay(Capsule().strokeBorder((isCompleted ? emerald : Color.primary).opacity(isCompleted ? 0.30 : 0.10), lineWidth: 1))
            )
        }
        .frame(maxWidth: 1080)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 40)
        .padding(.top, 22)
        .padding(.bottom, 12)
    }

    // MARK: - Apple Glass Monolith Container

    private var monolithCard: some View {
        let isDark = colorScheme == .dark

        return VStack(spacing: 0) {
            aiDeckAndModeBar
            Divider().opacity(isDark ? 0.16 : 0.10)
            if isStory {
                storyMonolithContent
            } else {
                bossQuestMonolithContent
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isDark
                            ? [Color.white.opacity(0.052), Color.white.opacity(0.018)]
                            : [Color.white.opacity(0.92), Color.white.opacity(0.78)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.primary.opacity(isDark ? 0.14 : 0.10),
                            Color.primary.opacity(isDark ? 0.06 : 0.05)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(isDark ? 0.44 : 0.10), radius: 34, y: 18)
    }

    private var fadeHairline: some View {
        LinearGradient(
            colors: [.clear, Color.primary.opacity(colorScheme == .dark ? 0.11 : 0.09), .clear],
            startPoint: .leading,
            endPoint: .trailing
        )
        .frame(height: 1)
    }

    // MARK: - Interactive Story Episode (Apple Glass Monolith)

    private var storyMonolithContent: some View {
        let isDark = colorScheme == .dark
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        return VStack(spacing: 0) {
            // Centered Scene Crown
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(amber)
                        .frame(width: 5.5, height: 5.5)
                        .shadow(color: amber.opacity(0.85), radius: 5)
                    Text("\(topic.subStage)  ·  \(activeStory.locationTag.uppercased()) STORY")
                        .scaledFont(size: 11, weight: .bold, design: .monospaced)
                        .tracking(1.3)
                        .foregroundStyle(amber)
                }

                Text(activeStory.title)
                    .scaledFont(size: 26, weight: .bold, design: .rounded)
                    .multilineTextAlignment(.center)

                Text("Listen to the dialogue and pick the most natural \(LearningLanguage.from(topic.languageId).name) response.")
                    .lvFont(LVTypography.directive, weight: .medium)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button {
                    withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                        showEnglishGlosses.toggle()
                    }
                } label: {
                    Label(showEnglishGlosses ? "Hide English" : "Show English", systemImage: showEnglishGlosses ? "eye.slash" : "eye")
                        .lvFont(13, weight: .semibold)
                        .foregroundStyle(amber)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(amber.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 32)
            .padding(.top, 26)
            .padding(.bottom, 20)

            fadeHairline

            // Theatrical Dialogue Stream
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        ForEach(storyBubbles) { bubble in
                            storyBubbleRow(bubble)
                                .id(bubble.id)
                                .transition(reduceMotion ? .opacity : .asymmetric(
                                    insertion: .opacity.combined(with: .move(edge: .bottom)),
                                    removal: .opacity
                                ))
                        }
                        Color.clear
                            .frame(height: 14)
                            .id("story-bottom-anchor")
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 24)
                    .padding(.bottom, 12)
                }
                .frame(minHeight: 200, maxHeight: 380)
                .clipped()
                .onChange(of: storyBubbles.count) { _, _ in
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                        proxy.scrollTo("story-bottom-anchor", anchor: .bottom)
                    }
                }
                .onChange(of: storyDone) { _, done in
                    if done {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                                proxy.scrollTo("story-bottom-anchor", anchor: .bottom)
                            }
                        }
                    }
                }
            }

            // Recessed Bottom Dock (Choices or Victory)
            VStack(spacing: 14) {
                if storyDone {
                    victoryCard(
                        title: "Episode Mastered!",
                        subtitle: "Natural \(activeStory.locationTag) dialogue completed by \(store.displayLearnerName).",
                        ctaLabel: "Continue",
                        accent: emerald
                    )
                } else if storyCursor < activeStory.steps.count,
                          let prompt = activeStory.steps[storyCursor].choicePrompt {
                    let options = activeStory.steps[storyCursor].options

                    HStack(spacing: 8) {
                        Image(systemName: "bubble.left.and.text.bubble.right.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(sky)
                        Text(prompt)
                            .scaledFont(size: 14, weight: .bold, design: .rounded)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("KEYS 1–\(options.count)")
                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                            .tracking(0.8)
                            .foregroundStyle(.secondary)
                    }

                    VStack(spacing: 10) {
                        ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                            let isWrongMarked = storyWrongOptionId == option.id
                            Button {
                                selectStoryOption(option)
                            } label: {
                                HStack(spacing: 14) {
                                    Text("\(index + 1)")
                                        .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                                        .foregroundStyle(isWrongMarked ? amber : .secondary)
                                        .frame(width: 24, height: 24)
                                        .background(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .fill(isWrongMarked ? amber.opacity(0.16) : Color.primary.opacity(isDark ? 0.08 : 0.06))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                        .strokeBorder(isWrongMarked ? amber.opacity(0.35) : Color.primary.opacity(0.10), lineWidth: 1)
                                                )
                                        )

                                    Text(option.text)
                                        .scaledFont(size: 15, weight: .semibold, design: .rounded)
                                        .foregroundStyle(.primary)
                                        .multilineTextAlignment(.leading)

                                    Spacer(minLength: 8)

                                    Image(systemName: isWrongMarked ? "exclamationmark.triangle.fill" : "arrow.turn.down.left")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(isWrongMarked ? amber : Color.secondary.opacity(0.55))
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(isWrongMarked ? amber.opacity(0.10) : Color.primary.opacity(isDark ? 0.045 : 0.04))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .strokeBorder(
                                                    isWrongMarked ? amber.opacity(0.45) : Color.primary.opacity(isDark ? 0.11 : 0.10),
                                                    lineWidth: 1
                                                )
                                        )
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .silkyHover(cornerRadius: 14, glowColor: isWrongMarked ? amber : sky, hoverScale: 1.008)
                            }
                            .silkyTactile(pressedScale: 0.985)
                        }
                    }

                    if let hint = storyWrongHint {
                        HStack(spacing: 10) {
                            Image(systemName: "lightbulb.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(amber)
                            Text(hint)
                                .scaledFont(size: 13, weight: .medium, design: .rounded)
                                .foregroundStyle(amber)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(amber.opacity(0.10))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(amber.opacity(0.28), lineWidth: 1)
                                )
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity)
            .background(Color.black.opacity(isDark ? 0.22 : 0.03))
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.primary.opacity(isDark ? 0.07 : 0.06))
                    .frame(height: 1)
            }
        }
    }

    private func storyBubbleRow(_ bubble: RenderedBubble) -> some View {
        let isDark = colorScheme == .dark
        let sky = PlayPalette.readableSky(for: colorScheme)
        let amber = PlayPalette.readableAmber(for: colorScheme)

        return HStack(alignment: .top, spacing: 12) {
            if bubble.isLearner {
                Spacer(minLength: 60)
            } else {
                speakerAvatar(name: bubble.speaker, accent: amber)
            }

            VStack(alignment: bubble.isLearner ? .trailing : .leading, spacing: 5) {
                HStack(spacing: 6) {
                    if bubble.isLearner {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(PlayPalette.readableEmerald(for: colorScheme))
                    }
                    Text(bubble.speaker)
                        .scaledFont(size: 11.5, weight: .bold, design: .rounded)
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .center, spacing: 12) {
                    if !bubble.isLearner {
                        LVSpeakerButton(style: .inline, isSpeaking: NativeAudioEngine.shared.currentlySpeakingText == bubble.line) {
                            NativeAudioEngine.shared.speak(bubble.line, languageId: topic.languageId)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(bubble.line)
                            .lvFont(17, weight: .semibold)
                            .foregroundStyle(.primary)
                        if showEnglishGlosses && !bubble.gloss.isEmpty {
                            Text(bubble.gloss)
                                .lvFont(14, weight: .regular)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            bubble.isLearner
                                ? sky.opacity(isDark ? 0.16 : 0.12)
                                : Color.primary.opacity(isDark ? 0.055 : 0.045)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(
                                    bubble.isLearner
                                        ? sky.opacity(0.32)
                                        : Color.primary.opacity(isDark ? 0.10 : 0.08),
                                    lineWidth: 1
                                )
                        )
                )
            }

            if bubble.isLearner {
                speakerAvatar(name: bubble.speaker, accent: sky)
            } else {
                Spacer(minLength: 60)
            }
        }
    }

    private func speakerAvatar(name: String, accent: Color) -> some View {
        let initial = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1)).uppercased()
        return Text(initial.isEmpty ? "D" : initial)
            .scaledFont(size: 13, weight: .bold, design: .rounded)
            .foregroundStyle(accent)
            .frame(width: 34, height: 34)
            .background(
                Circle()
                    .fill(accent.opacity(0.14))
                    .overlay(Circle().strokeBorder(accent.opacity(0.32), lineWidth: 1))
            )
            .padding(.top, 18)
    }

    private func selectStoryOption(_ option: StoryChoiceOption) {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            if option.isCorrect {
                PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
                storyWrongHint = nil
                storyWrongOptionId = nil
                storyBubbles.append(RenderedBubble(
                    speaker: store.displayLearnerName,
                    isLearner: true,
                    line: option.text,
                    gloss: option.feedback
                ))
                storyCursor += 1
                advanceStory()
            } else {
                PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
                storyWrongOptionId = option.id
                storyWrongHint = option.feedback
            }
        }
    }

    private func loadOrResetStory() {
        if let cp = store.playStoryCheckpoint(lessonId: lesson.id, subStep: activeSubStep),
           cp.storyTitle == activeStory.title,
           cp.storyCursor < activeStory.steps.count {
            storyCursor = cp.storyCursor
            storyBubbles = cp.bubbles.map {
                RenderedBubble(speaker: $0.speaker, isLearner: $0.isLearner, line: $0.line, gloss: $0.gloss)
            }
            storyWrongHint = nil
            storyWrongOptionId = nil
            storyDone = false
            earnedXP = 0
            return
        }
        resetStory()
    }

    private func persistStoryCheckpoint() {
        guard isStory, !storyDone else { return }
        let cp = PlayStoryCheckpoint(
            lessonId: lesson.id,
            subStep: activeSubStep,
            storyTitle: activeStory.title,
            storyCursor: storyCursor,
            bubbles: storyBubbles.map {
                PlayStoryBubbleSnapshot(speaker: $0.speaker, isLearner: $0.isLearner, line: $0.line, gloss: $0.gloss)
            }
        )
        if cp.hasMeaningfulProgress {
            store.savePlayStoryCheckpoint(cp)
        }
    }

    private func persistQuestCheckpoint() {
        guard !isStory, !questRewarded else { return }
        let cp = PlayQuestCheckpoint(
            lessonId: lesson.id,
            subStep: activeSubStep,
            questTitle: activeBossQuest.title,
            messages: questMessages.map {
                PlayQuestMessageSnapshot(
                    isUser: $0.isUser,
                    text: $0.text,
                    gloss: $0.gloss,
                    microFeedback: $0.microFeedback,
                    correctedInput: $0.correctedInput
                )
            },
            questTurn: questTurn,
            metObjectiveIds: Array(metObjectiveIds),
            usedTacticChips: Array(usedTacticChips)
        )
        if cp.hasMeaningfulProgress {
            store.savePlayQuestCheckpoint(cp)
        }
    }

    private func persistCurrentCheckpointIfNeeded() {
        if isStory {
            persistStoryCheckpoint()
        } else {
            persistQuestCheckpoint()
        }
    }

    private func resetStory() {
        storyCursor = 0
        storyBubbles = []
        storyWrongHint = nil
        storyWrongOptionId = nil
        storyDone = false
        earnedXP = 0
        advanceStory()
    }

    private func advanceStory() {
        let steps = activeStory.steps
        while storyCursor < steps.count, let line = steps[storyCursor].line {
            let s = steps[storyCursor]
            storyBubbles.append(RenderedBubble(
                speaker: s.isLearner ? store.displayLearnerName : (s.speaker ?? "Speaker"),
                isLearner: s.isLearner,
                line: line,
                gloss: s.gloss ?? ""
            ))
            storyCursor += 1
        }
        if storyCursor >= steps.count && !storyDone {
            storyDone = true
            let base = activeSubStep == 1 ? 25 : (activeSubStep == 2 ? 25 : 40)
            let gained = store.completePlaySubLesson(lessonId: lesson.id, kind: .storyEpisode, subStep: activeSubStep, baseXP: base, comboMultiplier: 1)
            earnedXP = gained
            onEarnedXP(gained)
        } else {
            persistStoryCheckpoint()
        }
    }

    // MARK: - 3-Objective Boss Roleplay Quest (Apple Glass Monolith)

    private var bossQuestMonolithContent: some View {
        let boss = activeBossQuest
        let isDark = colorScheme == .dark
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        return VStack(spacing: 0) {
            // Centered Boss Crown + 3-Goal Mission Strip
            VStack(spacing: 16) {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(amber)
                            .frame(width: 5.5, height: 5.5)
                            .shadow(color: amber.opacity(0.85), radius: 5)
                        Text("\(topic.subStage)  ·  TOPIC \(topic.topicNumber) BOSS QUEST")
                            .scaledFont(size: 11, weight: .bold, design: .monospaced)
                            .tracking(1.3)
                            .foregroundStyle(amber)
                    }

                    Text(boss.title)
                        .scaledFont(size: 26, weight: .bold, design: .rounded)
                        .multilineTextAlignment(.center)

                    Text(boss.scenario)
                        .scaledFont(size: 13.5, weight: .medium, design: .rounded)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 640)
                }

                // 3-Column Horizontal Mission Strip
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        ForEach(Array(boss.objectives.enumerated()), id: \.element.id) { idx, obj in
                            missionObjectiveCard(index: idx + 1, objective: obj)
                        }
                    }

                    VStack(spacing: 8) {
                        ForEach(Array(boss.objectives.enumerated()), id: \.element.id) { idx, obj in
                            missionObjectiveCard(index: idx + 1, objective: obj)
                        }
                    }
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 26)
            .padding(.bottom, 20)

            fadeHairline

            // Live Roleplay Conversation Stage
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        ForEach(questMessages) { msg in
                            questBubbleRow(msg)
                                .id(msg.id)
                                .transition(reduceMotion ? .opacity : .asymmetric(
                                    insertion: .opacity.combined(with: .move(edge: .bottom)),
                                    removal: .opacity
                                ))
                        }
                    }
                    .padding(.horizontal, 32)
                    .padding(.vertical, 22)
                }
                .frame(minHeight: 160, maxHeight: 280)
                .onChange(of: questMessages.count) { _, _ in
                    if let last = questMessages.last {
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }

            // Recessed Tactical Dock & Glass Composer
            VStack(alignment: .leading, spacing: 14) {
                if questRewarded {
                    victoryCard(
                        title: "Boss Quest Conquered!",
                        subtitle: "All \(boss.objectives.count) roleplay objectives completed in natural German.",
                        ctaLabel: "Claim & Continue",
                        accent: emerald
                    )
                } else {
                    // Quick Tactic Lines
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(sky)
                            Text("QUICK TACTIC LINES  ·  TAP TO SEND OR WRITE YOUR OWN")
                                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                                .tracking(0.8)
                                .foregroundStyle(.secondary)
                        }

                        FlowLayout(spacing: 8) {
                            ForEach(boss.tacticChips, id: \.self) { chip in
                                let used = usedTacticChips.contains(chip)
                                Button {
                                    submitQuestResponse(chip)
                                } label: {
                                    HStack(spacing: 6) {
                                        if used {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(emerald)
                                        }
                                        Text(chip)
                                            .scaledFont(size: 13, weight: .semibold, design: .rounded)
                                            .foregroundStyle(used ? .secondary : .primary)
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8.5)
                                    .background(
                                        Capsule()
                                            .fill(used ? emerald.opacity(0.08) : Color.primary.opacity(isDark ? 0.06 : 0.05))
                                            .overlay(
                                                Capsule()
                                                    .strokeBorder(
                                                        used ? emerald.opacity(0.28) : Color.primary.opacity(isDark ? 0.13 : 0.11),
                                                        lineWidth: 1
                                                    )
                                            )
                                    )
                                    .contentShape(Capsule())
                                    .silkyHover(cornerRadius: 999, glowColor: used ? emerald : sky, hoverScale: 1.02)
                                }
                                .silkyTactile(pressedScale: 0.96)
                            }
                        }
                    }

                    // Integrated Glass Composer Capsule
                    let canSend = !questInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    HStack(spacing: 10) {
                        Image(systemName: "text.bubble")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(isComposerFocused ? sky : .secondary)
                            .padding(.leading, 4)

                        TextField("Write your German reply…", text: $questInput)
                            .textFieldStyle(.plain)
                            .scaledFont(size: 14.5, weight: .medium, design: .rounded)
                            .focused($isComposerFocused)
                            .onSubmit { submitQuestResponse(questInput) }

                        Button {
                            submitQuestResponse(questInput)
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(canSend ? .white : .secondary)
                                .frame(width: 32, height: 32)
                                .background(
                                    Circle()
                                        .fill(
                                            canSend
                                                ? LinearGradient(
                                                    colors: [PlayPalette.primaryColor(for: .sky), PlayPalette.primaryColor(for: .emerald)],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                                : LinearGradient(
                                                    colors: [Color.primary.opacity(0.08), Color.primary.opacity(0.08)],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                )
                                        )
                                )
                                .shadow(color: canSend ? sky.opacity(0.35) : .clear, radius: 6, y: 2)
                        }
                        .buttonStyle(.plain)
                        .disabled(!canSend)
                        .help("Send reply (Return)")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(isDark ? 0.06 : 0.045))
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        isComposerFocused ? sky.opacity(0.55) : Color.primary.opacity(isDark ? 0.13 : 0.11),
                                        lineWidth: isComposerFocused ? 1.5 : 1
                                    )
                            )
                    )
                    .animation(.easeInOut(duration: 0.18), value: isComposerFocused)
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity)
            .background(Color.black.opacity(isDark ? 0.22 : 0.03))
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.primary.opacity(isDark ? 0.07 : 0.06))
                    .frame(height: 1)
            }
        }
    }

    private func missionObjectiveCard(index: Int, objective: BossQuestObjective) -> some View {
        let met = metObjectiveIds.contains(objective.id)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let isDark = colorScheme == .dark

        return HStack(alignment: .center, spacing: 10) {
            ZStack {
                Circle()
                    .fill(met ? emerald.opacity(0.18) : Color.primary.opacity(isDark ? 0.07 : 0.06))
                    .frame(width: 24, height: 24)
                if met {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(emerald)
                } else {
                    Text("\(index)")
                        .scaledFont(size: 11, weight: .bold, design: .monospaced)
                        .foregroundStyle(.secondary)
                }
            }

            Text(objective.label)
                .scaledFont(size: 12.5, weight: met ? .bold : .medium, design: .rounded)
                .foregroundStyle(met ? .primary : .secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(met ? emerald.opacity(isDark ? 0.13 : 0.10) : Color.primary.opacity(isDark ? 0.04 : 0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(
                            met ? emerald.opacity(0.36) : Color.primary.opacity(isDark ? 0.09 : 0.08),
                            lineWidth: 1
                        )
                )
        )
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: met)
    }

    private func questBubbleRow(_ msg: QuestMessage) -> some View {
        let isDark = colorScheme == .dark
        let sky = PlayPalette.readableSky(for: colorScheme)
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let npcLabel = activeBossQuest.title

        return HStack(alignment: .top, spacing: 12) {
            if msg.isUser {
                Spacer(minLength: 60)
            } else {
                speakerAvatar(name: npcLabel, accent: amber)
            }

            VStack(alignment: msg.isUser ? .trailing : .leading, spacing: 6) {
                Text(msg.isUser ? store.displayLearnerName : npcLabel)
                    .scaledFont(size: 11.5, weight: .bold, design: .rounded)
                    .foregroundStyle(.secondary)

                HStack(alignment: .center, spacing: 11) {
                    if !msg.isUser {
                        FancyAudioOrbButton(text: msg.text, languageId: topic.languageId, showLabel: false, includeSlowButton: false)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(msg.text)
                            .scaledFont(size: 15, weight: .medium, design: .rounded)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let gloss = msg.gloss, !gloss.isEmpty {
                            Text(gloss)
                                .scaledFont(size: 12.5, weight: .regular, design: .rounded)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            msg.isUser
                                ? sky.opacity(isDark ? 0.16 : 0.12)
                                : Color.primary.opacity(isDark ? 0.055 : 0.045)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(
                                    msg.isUser
                                        ? sky.opacity(0.32)
                                        : Color.primary.opacity(isDark ? 0.10 : 0.08),
                                    lineWidth: 1
                                )
                        )
                )

                if let corrected = msg.correctedInput, !corrected.isEmpty {
                    CorrectionDiffView(original: msg.text, corrected: corrected)
                        .padding(.top, 2)
                }

                if let tip = msg.microFeedback, !tip.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(amber)
                        Text(tip)
                            .scaledFont(size: 12, weight: .medium, design: .rounded)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(amber.opacity(isDark ? 0.12 : 0.08))
                    )
                }
            }

            if msg.isUser {
                speakerAvatar(name: store.displayLearnerName, accent: sky)
            } else {
                Spacer(minLength: 60)
            }
        }
    }

    // MARK: - Shared Victory Card & Minimal Bottom Footer

    private func victoryCard(title: String, subtitle: String, ctaLabel: String, accent: Color) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(accent.opacity(0.18))
                    .frame(width: 42, height: 42)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .scaledFont(size: 16.5, weight: .bold, design: .rounded)
                    .foregroundStyle(accent)
                Text(subtitle)
                    .scaledFont(size: 13, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            Button {
                closeLesson()
            } label: {
                HStack(spacing: 6) {
                    Text(ctaLabel)
                        .scaledFont(size: 14, weight: .bold, design: .rounded)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [PlayPalette.primaryColor(for: .emerald), PlayPalette.primaryColor(for: .sky)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                )
                .shadow(color: accent.opacity(0.35), radius: 10, y: 4)
            }
            .silkyTactile(pressedScale: 0.96)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(accent.opacity(0.11))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(accent.opacity(0.32), lineWidth: 1)
                )
        )
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
    }

    private var minimalBottomFooter: some View {
        let isDark = colorScheme == .dark
        return HStack(spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "keyboard")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(isStory ? "Press 1–2 to choose  ·  Esc to close" : "Tap a tactic line or type in German  ·  ↵ to send")
                    .scaledFont(size: 12, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
                    if isStory {
                        resetStory()
                    } else {
                        resetQuest()
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("Restart")
                        .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6.5)
                .background(
                    Capsule()
                        .fill(Color.primary.opacity(isDark ? 0.05 : 0.045))
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
                )
                .contentShape(Capsule())
                .silkyHover(cornerRadius: 999, glowColor: .secondary, hoverScale: 1.03, showSheen: false)
            }
            .silkyTactile(pressedScale: 0.95)
        }
        .padding(.horizontal, 36)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(isDark ? 0.18 : 0.02))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.primary.opacity(isDark ? 0.08 : 0.07))
                .frame(height: 1)
        }
    }

    // MARK: - Boss Quest Actions

    private func loadOrResetQuest() {
        if let cp = store.playQuestCheckpoint(lessonId: lesson.id, subStep: activeSubStep),
           cp.questTitle == activeBossQuest.title,
           !cp.messages.isEmpty {
            questTurn = cp.questTurn
            metObjectiveIds = Set(cp.metObjectiveIds)
            usedTacticChips = Set(cp.usedTacticChips)
            questInput = ""
            questRewarded = false
            isAwaitingBossAI = false
            earnedXP = 0
            questMessages = cp.messages.map {
                QuestMessage(
                    isUser: $0.isUser,
                    text: $0.text,
                    gloss: $0.gloss,
                    microFeedback: $0.microFeedback,
                    correctedInput: $0.correctedInput
                )
            }
            return
        }
        resetQuest()
    }

    private func resetQuest() {
        questTurn = 0
        metObjectiveIds = []
        usedTacticChips = []
        questInput = ""
        questRewarded = false
        isAwaitingBossAI = false
        earnedXP = 0
        questMessages = [QuestMessage(isUser: false, text: activeBossQuest.openingLine)]
    }

    private func submitQuestResponse(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isAwaitingBossAI else { return }

        store.recordLearningInteraction()
        let currentQuest = activeBossQuest
        if currentQuest.tacticChips.contains(trimmed) {
            usedTacticChips.insert(trimmed)
        }

        let priorHistory = questMessages.map { (isUser: $0.isUser, text: $0.text) }
        let userMsg = QuestMessage(isUser: true, text: trimmed)
        withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
            questMessages.append(userMsg)
            questInput = ""
        }

        if isLiveAIBossActive {
            isAwaitingBossAI = true
            let turnSnapshot = questTurn
            let metSnapshot = metObjectiveIds

            Task {
                let eval = await store.aiPlayService.evaluateBossQuestTurn(
                    config: store.aiConfig,
                    topic: topic,
                    quest: currentQuest,
                    history: priorHistory,
                    learnerMessage: trimmed,
                    alreadyMetObjectiveIds: metSnapshot,
                    fallbackTurnIndex: turnSnapshot
                )
                await MainActor.run {
                    isAwaitingBossAI = false
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
                        if let lastUserIdx = questMessages.lastIndex(where: { $0.id == userMsg.id }),
                           (eval.correctedLearnerInput != nil || eval.microFeedback != nil) {
                            questMessages[lastUserIdx] = QuestMessage(
                                isUser: true,
                                text: trimmed,
                                microFeedback: eval.microFeedback,
                                correctedInput: eval.correctedLearnerInput
                            )
                        }

                        var newlySatisfied = false
                        for objId in eval.satisfiedObjectiveIds {
                            if metObjectiveIds.insert(objId).inserted {
                                newlySatisfied = true
                            }
                        }
                        if newlySatisfied {
                            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
                        }

                        questTurn += 1
                        questMessages.append(
                            QuestMessage(
                                isUser: false,
                                text: eval.npcReply,
                                gloss: eval.npcReplyGloss
                            )
                        )
                        NativeAudioEngine.shared.speak(eval.npcReply, languageId: topic.languageId, slow: false)

                        if metObjectiveIds.count >= currentQuest.objectives.count && !questRewarded {
                            questRewarded = true
                            let base = activeSubStep == 1 ? 35 : (activeSubStep == 2 ? 35 : 45)
                            let gained = store.completePlaySubLesson(lessonId: lesson.id, kind: .bossQuest, subStep: activeSubStep, baseXP: base, comboMultiplier: 1)
                            earnedXP = gained
                            onEarnedXP(gained)
                        } else {
                            persistQuestCheckpoint()
                        }
                    }
                }
            }
            return
        }

        withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
            var newlySatisfied = false
            for obj in currentQuest.objectives where obj.isSatisfied(by: trimmed) {
                if metObjectiveIds.insert(obj.id).inserted {
                    newlySatisfied = true
                }
            }
            if newlySatisfied {
                PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            }

            let replies = currentQuest.replies
            if !replies.isEmpty {
                let reply = replies[min(questTurn, replies.count - 1)]
                questTurn += 1
                questMessages.append(QuestMessage(isUser: false, text: reply))
                NativeAudioEngine.shared.speak(reply, languageId: topic.languageId, slow: false)
            }

            if metObjectiveIds.count >= currentQuest.objectives.count && !questRewarded {
                questRewarded = true
                let base = activeSubStep == 1 ? 35 : (activeSubStep == 2 ? 35 : 45)
                let gained = store.completePlaySubLesson(lessonId: lesson.id, kind: .bossQuest, subStep: activeSubStep, baseXP: base, comboMultiplier: 1)
                earnedXP = gained
                onEarnedXP(gained)
            } else {
                persistQuestCheckpoint()
            }
        }
    }

    // MARK: - Tidy 3-Step Sub-Lesson & Live Boss Bar (Pillars 1 & 2)

    private var aiDeckAndModeBar: some View {
        let aiReady = store.isPlayAIReady(for: topic.languageId)
        let isDark = colorScheme == .dark
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let completedSteps = store.subLessonProgress(for: lesson.id)
        let steps: [(num: Int, title: String)] = [
            (1, PlaySubLessonTier.core.shortLabel),
            (2, PlaySubLessonTier.guidedPractice.shortLabel),
            (3, PlaySubLessonTier.masteryChallenge.shortLabel)
        ]
        let levelVibes = PlayRemixVibe.allowedVibes(for: topic.level)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    ForEach(steps, id: \.num) { item in
                        let isSelected = activeSubStep == item.num
                        let isDone = completedSteps >= item.num
                        Button {
                            persistCurrentCheckpointIfNeeded()
                            activeSubStep = item.num
                            syncRoundSelectionForSubStep(item.num, autoGenerateIfNeeded: item.num >= 2)
                        } label: {
                            HStack(spacing: 4) {
                                if isDone && !isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundStyle(emerald)
                                }
                                Text(item.title)
                                    .scaledFont(size: 11.5, weight: isSelected ? .bold : .semibold, design: .rounded)
                            }
                            .foregroundStyle(isSelected ? .white : .secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule().fill(isSelected ? stageAccentColor : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(
                    Capsule().fill(Color.primary.opacity(isDark ? 0.08 : 0.055))
                )

                Spacer(minLength: 4)

                if !isStory {
                    Button {
                        if aiReady {
                            useLiveAIBoss.toggle()
                        } else {
                            showAISettingsSheet = true
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: isLiveAIBossActive ? "waveform.and.magnifyingglass" : "text.quote")
                                .font(.system(size: 10.5, weight: .bold))
                            Text(isLiveAIBossActive ? "Live AI" : (aiReady ? "Script" : "Connect AI"))
                                .scaledFont(size: 11.5, weight: .bold, design: .rounded)
                        }
                        .foregroundStyle(isLiveAIBossActive ? emerald : .secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill((isLiveAIBossActive ? emerald : Color.primary).opacity(isDark ? 0.14 : 0.08))
                        )
                    }
                    .buttonStyle(.plain)
                    .help(store.activePlayAIModelLabel(for: topic.languageId))
                }

                HStack(spacing: 2) {
                    Button {
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                            refreshSpinAngle += 360
                        }
                        if isStory {
                            store.clearPlayStoryCheckpoint(lessonId: lesson.id, subStep: activeSubStep)
                        } else {
                            store.clearPlayQuestCheckpoint(lessonId: lesson.id, subStep: activeSubStep)
                        }
                        if activeSubStep < 2 { activeSubStep = 2 }
                        if aiReady {
                            generateAIRemix()
                        } else {
                            showAISettingsSheet = true
                        }
                    } label: {
                        Group {
                            if isGeneratingRemix {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .rotationEffect(.degrees(refreshSpinAngle))
                            }
                        }
                        .foregroundStyle(.primary.opacity(0.85))
                        .frame(width: 28, height: 26)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isGeneratingRemix)
                    .help(aiReady ? "Refresh with a fresh variation" : "Connect AI provider")

                    Rectangle()
                        .fill(Color.primary.opacity(isDark ? 0.14 : 0.10))
                        .frame(width: 1, height: 14)

                    Menu {
                        ForEach(levelVibes) { vibe in
                            Button {
                                selectedVibe = vibe
                                if activeSubStep < 2 { activeSubStep = 2 }
                                if aiReady {
                                    generateAIRemix()
                                } else {
                                    showAISettingsSheet = true
                                }
                            } label: {
                                Label(vibe.label, systemImage: selectedVibe == vibe ? "checkmark" : vibe.iconName)
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(stageAccentColor)
                            Text(isGeneratingRemix ? "Loading…" : "Remix")
                                .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                                .foregroundStyle(.primary.opacity(0.88))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .disabled(isGeneratingRemix)
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(Color.primary.opacity(isDark ? 0.08 : 0.055))
                        .overlay(
                            Capsule().strokeBorder(Color.primary.opacity(isDark ? 0.12 : 0.08), lineWidth: 1)
                        )
                )
            }

            if isAwaitingBossAI {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("AI partner is evaluating your reply…")
                        .scaledFont(size: 12, weight: .medium, design: .rounded)
                        .foregroundStyle(.secondary)
                }
            }

            if let err = remixError {
                Text(err)
                    .scaledFont(size: 12, weight: .medium, design: .rounded)
                    .foregroundStyle(PlayPalette.readableRose(for: colorScheme))
            }
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 12)
    }

    private func syncRoundSelectionForSubStep(_ step: Int, autoGenerateIfNeeded: Bool) {
        remixError = nil
        if step <= 1 {
            aiRounds = []
            selectedAIRoundIndex = nil
            if isStory { loadOrResetStory() } else { loadOrResetQuest() }
            return
        }
        let targetStep = min(3, max(2, step))
        aiRounds = store.aiRemixRounds(for: topic.id, kind: lesson.kind, subStep: targetStep)
        let hasCheckpoint = isStory
            ? (store.playStoryCheckpoint(lessonId: lesson.id, subStep: targetStep) != nil)
            : (store.playQuestCheckpoint(lessonId: lesson.id, subStep: targetStep) != nil)
        if !aiRounds.isEmpty {
            selectedAIRoundIndex = aiRounds.count - 1
            if isStory { loadOrResetStory() } else { loadOrResetQuest() }
        } else if !hasCheckpoint && autoGenerateIfNeeded && store.isPlayAIReady(for: topic.languageId) {
            selectedVibe = PlayRemixVibe.defaultVibe(for: topic.level, subStep: targetStep)
            generateAIRemix()
        } else {
            selectedAIRoundIndex = nil
            if isStory { loadOrResetStory() } else { loadOrResetQuest() }
        }
    }

    private func generateAIRemix() {
        let targetStep = min(3, max(2, activeSubStep))
        reloadNonce += 1
        isGeneratingRemix = true
        remixError = nil
        let allExisting = store.aiRemixRounds(for: topic.id, kind: lesson.kind)
        let baseAvoid: [String] = isStory
            ? [topic.story.title] + allExisting.compactMap { $0.story?.title }
            : [topic.bossQuest.title] + allExisting.compactMap { $0.bossQuest?.title }
        // Include reloadNonce token so repeated Reload taps keep advancing variationOffset even after cache caps at 5.
        let avoid = baseAvoid + (0..<reloadNonce).map { "reload-\($0)" }

        Task {
            do {
                let round = try await store.aiPlayService.generateRemixRound(
                    config: store.aiConfig,
                    topic: topic,
                    kind: lesson.kind,
                    subStep: targetStep,
                    vibe: selectedVibe,
                    avoidTexts: avoid
                )
                await MainActor.run {
                    store.saveAIRemixRound(round)
                    aiRounds = store.aiRemixRounds(for: topic.id, kind: lesson.kind, subStep: targetStep)
                    selectedAIRoundIndex = max(0, aiRounds.count - 1)
                    isGeneratingRemix = false
                    if isStory { resetStory() } else { resetQuest() }
                }
            } catch {
                await MainActor.run {
                    remixError = error.localizedDescription
                    isGeneratingRemix = false
                }
            }
        }
    }
}
