import SwiftUI
import Combine
import LinguaVerveCore

/// Apple Glass Monolith + Floating Dynamic Island Lesson Stage for
/// Listen & Complete (Audio Cloze), Sentence Builder, and 60s Vocabulary Blitz.
public struct PlayMiniGameView: View {
    @Bindable var store: CurriculumStore
    public let topic: PlayTopicUnit
    public let lesson: PlayLessonNode
    public let initialSubStep: Int
    public var onEarnedXP: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var audio = NativeAudioEngine.shared

    // Sentence Builder state
    private struct WordTile: Identifiable, Hashable {
        let id: String
        let text: String
    }
    @State private var builderPool: [WordTile] = []
    @State private var builderSelected: [WordTile] = []
    @State private var builderCheckedCorrect: Bool? = nil
    @State private var peekedWordIndex: Int? = nil
    @State private var combo: Int = 1

    // 60s Vocab Blitz state
    @State private var leftPairs: [MatchBlitzPair] = []
    @State private var rightPairs: [MatchBlitzPair] = []
    @State private var selectedLeftId: String? = nil
    @State private var selectedRightId: String? = nil
    @State private var matchedPairIds: Set<String> = []
    @State private var secondsRemaining: Int = 60
    @State private var blitzFinished: Bool = false

    // Audio Cloze & Dynamic Island Audio state
    @State private var clozeSlots: [String?] = [nil, nil]
    @State private var clozeSolved: Bool? = nil
    @State private var isSlowPlayback: Bool = false
    @State private var activeSlotPulse: Bool = false
    @State private var wavePhase: Bool = false
    @State private var earnedXP: Int = 0

    // Native Drag & Drop target states
    @State private var targetedBuilderTileId: String? = nil
    @State private var isBuilderTrayTargeted: Bool = false
    @State private var isBuilderBankTargeted: Bool = false
    @State private var targetedClozeSlotIndex: Int? = nil

    // AI Remix & Sub-Lesson Deck state (Issue #3)
    @State private var activeSubStep: Int = 1
    @State private var aiRounds: [PlayAIRemixRound] = []
    @State private var selectedAIRoundIndex: Int? = nil
    @State private var selectedVibe: PlayRemixVibe = .surprise
    @State private var isGeneratingRemix: Bool = false
    @State private var remixError: String? = nil
    @State private var showAISettingsSheet: Bool = false
    @State private var sessionProgress: Double = 0.08
    @State private var sessionReloadNonce: Int = 0
    @State private var refreshSpinAngle: Double = 0

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private let waveformHeights: [CGFloat] = [
        9, 16, 22, 12, 24, 18, 10, 21, 15, 24, 13, 20,
        11, 23, 16, 19, 11, 22, 17, 13, 23, 14, 19, 10
    ]

    public init(
        store: CurriculumStore,
        topic: PlayTopicUnit,
        lesson: PlayLessonNode,
        initialSubStep: Int = 1,
        onEarnedXP: @escaping (Int) -> Void
    ) {
        self.store = store
        self.topic = topic
        self.lesson = lesson
        self.initialSubStep = min(3, max(1, initialSubStep))
        self.onEarnedXP = onEarnedXP
    }

    private var activeAIRound: PlayAIRemixRound? {
        guard let idx = selectedAIRoundIndex, aiRounds.indices.contains(idx) else { return nil }
        return aiRounds[idx]
    }

    private var activeCloze: AudioClozeExercise {
        activeAIRound?.cloze ?? topic.cloze
    }

    private var activeBuilder: SentenceBuilderExercise {
        activeAIRound?.builder ?? topic.builder
    }

    private var activeMatchPairs: [MatchBlitzPair] {
        activeAIRound?.matchPairs ?? topic.matchPairs
    }

    private var activeMixPack: PlayAIMixWorkoutPack {
        activeAIRound?.mixPack ?? AIPlayContentService.buildOfflineMixPack(for: topic)
    }

    private var activeSessionDeck: PlayLessonSessionDeck {
        PlayLessonSessionBuilder.buildDeck(
            topic: topic,
            kind: lesson.kind,
            subStep: activeSubStep,
            aiRound: activeAIRound,
            variantOffset: sessionReloadNonce
        )
    }

    private var lessonProgress: Double {
        sessionProgress
    }

    private var lessonBaseXP: Int {
        switch lesson.kind {
        case .audioCloze: return 20
        case .sentenceBuilder: return 25
        case .vocabBlitz: return 30
        default: return 20
        }
    }

    private var stageAccentColor: Color {
        switch lesson.kind {
        case .audioCloze: return PlayPalette.readableSky(for: colorScheme)
        case .sentenceBuilder: return PlayPalette.readableFocusLilac(for: colorScheme)
        case .vocabBlitz: return PlayPalette.readableAmber(for: colorScheme)
        default: return PlayPalette.readableSky(for: colorScheme)
        }
    }

    private var currentAudioText: String {
        switch lesson.kind {
        case .audioCloze: return activeCloze.spokenGerman
        case .sentenceBuilder: return activeBuilder.spokenGerman
        default: return ""
        }
    }

    private var isSpeakingActiveAudio: Bool {
        let trimmed = currentAudioText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return audio.currentlySpeakingText == trimmed
    }

    public var body: some View {
        ZStack {
            // Subtle Celestial Ambient Aura + Static Dot Field
            celestialStageBackdrop

            VStack(spacing: 0) {
                // Minimalist Top Chrome: Close · Progress Rail · XP Pill · Hearts Pill
                minimalTopBar

                // Centered Apple Glass Monolith
                GeometryReader { geo in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 0) {
                            Spacer(minLength: 12)

                            monolithCard
                                .frame(maxWidth: 920)
                                .padding(.horizontal, 36)

                            Spacer(minLength: 20)
                        }
                        .frame(maxWidth: .infinity, minHeight: geo.size.height)
                    }
                }

                // Session footer is managed inline by PlayLessonSessionView
            }
        }
        .onAppear {
            setupGame()
            selectedVibe = PlayRemixVibe.defaultVibe(for: topic.level, subStep: initialSubStep)
            activeSubStep = initialSubStep
            syncRoundSelectionForSubStep(initialSubStep, autoGenerateIfNeeded: initialSubStep >= 2)
            store.prefetchPlaySubLesson(topic: topic, kind: lesson.kind, subStep: initialSubStep >= 2 ? 3 : 2)
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                activeSlotPulse = true
            }
        }
        .sheet(isPresented: $showAISettingsSheet) {
            AIProviderSheetView(store: store)
                .applyAppFontScale(store)
        }
        .onChange(of: isSpeakingActiveAudio) { _, speaking in
            guard !reduceMotion else { return }
            if speaking {
                let speed = isSlowPlayback ? 0.62 : 0.42
                withAnimation(.easeInOut(duration: speed).repeatForever(autoreverses: true)) {
                    wavePhase = true
                }
            } else {
                withAnimation(.easeOut(duration: 0.22)) {
                    wavePhase = false
                }
            }
        }
        .onReceive(timer) { _ in
            guard lesson.kind == .vocabBlitz, !blitzFinished, secondsRemaining > 0 else { return }
            secondsRemaining -= 1
        }
        .focusable()
        .onKeyPress { press in
            store.recordLearningInteraction()
            return handleKeyboardShortcut(press)
        }
        .trackLearningSession(store: store, activity: .playPath, languageId: topic.languageId, cefrLevel: topic.level)
        .playAdaptiveLessonSheetFrame()
    }

    // MARK: - Subtle Celestial Ambient Backdrop

    private var celestialStageBackdrop: some View {
        let isDark = colorScheme == .dark
        return ZStack {
            (isDark ? Color(red: 0.08, green: 0.09, blue: 0.115) : Color(NSColorOrUIColorBackground))

            RadialGradient(
                colors: [
                    stageAccentColor.opacity(isDark ? 0.11 : 0.07),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.18),
                startRadius: 20,
                endRadius: 520
            )

            RadialGradient(
                colors: [
                    PlayPalette.primaryColor(for: .emerald).opacity(isDark ? 0.05 : 0.03),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.88),
                startRadius: 20,
                endRadius: 420
            )

            // Subtle static dot matrix (zero per-frame redraws)
            Canvas { ctx, size in
                let step: CGFloat = 28
                let dotColor = Color.primary.opacity(isDark ? 0.055 : 0.045)
                var y: CGFloat = 14
                while y < size.height {
                    var x: CGFloat = 14
                    while x < size.width {
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.5, height: 1.5)), with: .color(dotColor))
                        x += step
                    }
                    y += step
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var NSColorOrUIColorBackground: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemGroupedBackground)
        #endif
    }

    // MARK: - Minimal Top Chrome

    private var minimalTopBar: some View {
        let rose = PlayPalette.readableRose(for: colorScheme)
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let isDark = colorScheme == .dark

        return HStack(spacing: 16) {
            Button {
                dismiss()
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
            .help("Close lesson")

            // Continuous Sky -> Emerald progress rail
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.09))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [PlayPalette.primaryColor(for: .sky), PlayPalette.primaryColor(for: .emerald)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(16, geo.size.width * lessonProgress))
                        .shadow(color: PlayPalette.primaryColor(for: .sky).opacity(0.35), radius: 6, y: 0)
                        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: lessonProgress)
                }
            }
            .frame(height: 8)

            // +XP Pill
            Text("+\(lessonBaseXP) XP")
                .scaledFont(size: 12, weight: .bold, design: .monospaced)
                .monospacedDigit()
                .foregroundStyle(amber)
                .padding(.horizontal, 11)
                .padding(.vertical, 5.5)
                .background(
                    Capsule()
                        .fill(amber.opacity(0.11))
                        .overlay(Capsule().strokeBorder(amber.opacity(0.26), lineWidth: 1))
                )

            // Hearts Pill
            HStack(spacing: 5) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(rose)
                Text("\(store.playProfile.hearts)")
                    .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                    .monospacedDigit()
                    .foregroundStyle(rose)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5.5)
            .background(
                Capsule()
                    .fill(rose.opacity(0.11))
                    .overlay(Capsule().strokeBorder(rose.opacity(0.25), lineWidth: 1))
            )
        }
        .frame(maxWidth: 920)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 36)
        .padding(.top, 22)
        .padding(.bottom, 12)
    }

    // MARK: - Apple Glass Monolith Container

    private var monolithCard: some View {
        let isDark = colorScheme == .dark

        return VStack(spacing: 0) {
            aiRemixDeckBar
            Divider().opacity(isDark ? 0.16 : 0.10)
            PlayLessonSessionView(
                store: store,
                topic: topic,
                lesson: lesson,
                deck: activeSessionDeck,
                accentColor: stageAccentColor,
                onProgressChanged: { progress in
                    sessionProgress = progress
                },
                onSessionCompleted: { gained in
                    earnedXP = gained
                    onEarnedXP(gained)
                },
                onAdvanceSubStep: { nextStep in
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        activeSubStep = nextStep
                        sessionProgress = 0.08
                        syncRoundSelectionForSubStep(nextStep, autoGenerateIfNeeded: nextStep >= 2)
                    }
                },
                onClose: {
                    dismiss()
                }
            )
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

    // MARK: - Shared Centered Island Crown & Fade Hairline

    private func centeredIslandCrown<CapsuleContent: View>(
        eyebrow: String,
        accent: Color,
        @ViewBuilder capsule: () -> CapsuleContent
    ) -> some View {
        let isDark = colorScheme == .dark
        return VStack(spacing: 16) {
            HStack(spacing: 8) {
                Circle()
                    .fill(accent)
                    .frame(width: 5.5, height: 5.5)
                    .shadow(color: accent.opacity(0.85), radius: 5)
                Text(eyebrow)
                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    .tracking(1.4)
                    .foregroundStyle(accent.opacity(0.92))
            }

            capsule()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.top, 26)
        .padding(.bottom, 24)
        .background(
            RadialGradient(
                colors: [accent.opacity(isDark ? 0.10 : 0.07), Color.clear],
                center: .top,
                startRadius: 10,
                endRadius: 340
            )
        )
    }

    private var fadeHairline: some View {
        LinearGradient(
            colors: [Color.clear, Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.09), Color.clear],
            startPoint: .leading,
            endPoint: .trailing
        )
        .frame(height: 1)
    }

    // MARK: - Floating Dynamic Island Audio Capsule (Design B)

    private func dynamicIslandAudioCapsule(text: String, accent: Color, deepAccent: Color) -> some View {
        let isDark = colorScheme == .dark
        let isPlaying = audio.currentlySpeakingText == text.trimmingCharacters(in: .whitespacesAndNewlines)

        return HStack(spacing: 14) {
            // Glowing Play Orb
            Button {
                NativeAudioEngine.shared.speak(text, languageId: topic.languageId, slow: isSlowPlayback)
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [accent, deepAccent],
                                center: UnitPoint(x: 0.32, y: 0.28),
                                startRadius: 2,
                                endRadius: 26
                            )
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.38), lineWidth: 1)
                        )
                        .shadow(color: accent.opacity(isPlaying ? 0.55 : 0.34), radius: isPlaying ? 14 : 9)

                    Image(systemName: isPlaying ? "waveform" : "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .offset(x: isPlaying ? 0 : 1)
                }
                .frame(width: 40, height: 40)
                .silkyHover(cornerRadius: 999, glowColor: accent, hoverScale: 1.06, showSheen: false)
            }
            .silkyTactile(pressedScale: 0.94)
            .help(isSlowPlayback ? "Play German audio (0.75× slow)" : "Play German audio (1.0×)")

            // 24-Bar Reactive Studio Equalizer
            HStack(spacing: 4) {
                ForEach(Array(waveformHeights.enumerated()), id: \.offset) { idx, baseHeight in
                    let modulated: CGFloat = {
                        guard isPlaying else { return baseHeight }
                        let alt = (idx % 2 == 0) ? (wavePhase ? 1.15 : 0.42) : (wavePhase ? 0.46 : 1.12)
                        return max(6, min(26, baseHeight * alt))
                    }()
                    Capsule()
                        .fill(
                            isPlaying
                                ? LinearGradient(
                                    colors: [accent, PlayPalette.primaryColor(for: .emerald)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                : LinearGradient(
                                    colors: [accent.opacity(isDark ? 0.40 : 0.48), accent.opacity(isDark ? 0.26 : 0.34)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                        )
                        .frame(maxWidth: 3.5, minHeight: modulated, maxHeight: modulated)
                        .animation(
                            isPlaying ? .easeInOut(duration: isSlowPlayback ? 0.55 : 0.36).delay(Double(idx % 6) * 0.04) : .easeOut(duration: 0.22),
                            value: wavePhase
                        )
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 26)
            .contentShape(Rectangle())
            .onTapGesture {
                NativeAudioEngine.shared.speak(text, languageId: topic.languageId, slow: isSlowPlayback)
            }

            // 1.0× / 0.75× Speed Pill
            Button {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                    isSlowPlayback.toggle()
                }
                NativeAudioEngine.shared.speak(text, languageId: topic.languageId, slow: isSlowPlayback)
            } label: {
                Text(isSlowPlayback ? "0.75×" : "1.0×")
                    .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                    .monospacedDigit()
                    .foregroundStyle(isSlowPlayback ? accent : .secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(isSlowPlayback ? accent.opacity(0.16) : Color.primary.opacity(isDark ? 0.06 : 0.07))
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        isSlowPlayback ? accent.opacity(0.45) : Color.primary.opacity(0.12),
                                        lineWidth: 1
                                    )
                            )
                    )
                    .silkyHover(cornerRadius: 999, glowColor: accent, hoverScale: 1.04, showSheen: false)
            }
            .silkyTactile(pressedScale: 0.95)
            .help("Toggle playback speed (1.0× / 0.75×)")
        }
        .padding(.leading, 7)
        .padding(.trailing, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: 480)
        .background(
            Capsule()
                .fill(isDark ? Color(red: 0.055, green: 0.07, blue: 0.10).opacity(0.92) : Color.white.opacity(0.92))
                .overlay(
                    Capsule()
                        .strokeBorder(accent.opacity(isPlaying ? 0.52 : 0.28), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(isDark ? 0.42 : 0.10), radius: 18, y: 8)
                .shadow(color: accent.opacity(isPlaying ? 0.20 : 0.10), radius: 18)
        )
    }

    // MARK: - 1. Audio Cloze Monolith Content

    private var audioClozeMonolithContent: some View {
        let cloze = activeCloze
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let rose = PlayPalette.readableRose(for: colorScheme)
        let nextEmptySlotIndex = clozeSlots.firstIndex(where: { $0 == nil })

        return VStack(spacing: 0) {
            // Centered Island Crown
            centeredIslandCrown(
                eyebrow: "\(topic.subStage) · LISTEN & COMPLETE",
                accent: sky
            ) {
                dynamicIslandAudioCapsule(
                    text: cloze.spokenGerman,
                    accent: PlayPalette.primaryColor(for: .sky),
                    deepAccent: Color(red: 0.01, green: 0.52, blue: 0.78)
                )
            }

            fadeHairline

            // Hero Center Stage: Oversized Centered Cloze Sentence + Quote
            VStack(spacing: 20) {
                FlowLayout(spacing: 10, lineSpacing: 14, alignment: .center) {
                    ForEach(Array(cloze.tokens.enumerated()), id: \.offset) { idx, tok in
                        if let word = tok {
                            Text(word)
                                .scaledFont(size: 28, weight: .bold, design: .rounded)
                                .foregroundStyle(.primary)
                                .padding(.vertical, 4)
                        } else {
                            let slotIdx = cloze.tokens.prefix(idx).filter { $0 == nil }.count
                            let filled = slotIdx < clozeSlots.count ? clozeSlots[slotIdx] : nil
                            let isDropTarget = targetedClozeSlotIndex == slotIdx && clozeSolved != true
                            let isActiveTarget = ((slotIdx == nextEmptySlotIndex) && clozeSolved == nil) || isDropTarget
                            let slotAccent: Color = {
                                if clozeSolved == true { return emerald }
                                if clozeSolved == false {
                                    if let filled, slotIdx < cloze.answers.count, filled == cloze.answers[slotIdx] {
                                        return emerald
                                    }
                                    return rose
                                }
                                return sky
                            }()

                            Button {
                                guard clozeSolved != true, slotIdx < clozeSlots.count, clozeSlots[slotIdx] != nil else { return }
                                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                    clozeSlots[slotIdx] = nil
                                    clozeSolved = nil
                                }
                            } label: {
                                Text(filled ?? "_____")
                                    .scaledFont(size: 22, weight: .bold, design: .rounded)
                                    .foregroundStyle(filled != nil ? (clozeSolved == nil ? .primary : slotAccent) : (isActiveTarget ? sky : .secondary.opacity(0.45)))
                                    .frame(minWidth: 108, minHeight: 46)
                                    .padding(.horizontal, 16)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(
                                                isDropTarget
                                                    ? sky.opacity(0.24)
                                                    : (filled != nil
                                                       ? slotAccent.opacity(0.17)
                                                       : (isActiveTarget ? sky.opacity(activeSlotPulse ? 0.13 : 0.06) : Color.primary.opacity(0.03)))
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .strokeBorder(
                                                        isDropTarget ? sky : (filled != nil ? slotAccent.opacity(0.62) : (isActiveTarget ? sky.opacity(0.75) : Color.primary.opacity(0.18))),
                                                        style: StrokeStyle(lineWidth: isDropTarget ? 1.8 : 1.4, dash: (filled == nil && !isDropTarget) ? [4, 3.5] : [])
                                                    )
                                            )
                                            .shadow(color: isActiveTarget ? sky.opacity(activeSlotPulse ? 0.24 : 0.10) : .clear, radius: 14)
                                    )
                                    .scaleEffect(isDropTarget ? 1.05 : 1.0)
                                    .animation(.spring(response: 0.25, dampingFraction: 0.82), value: isDropTarget)
                                    .silkyHover(cornerRadius: 14, glowColor: slotAccent, hoverScale: 1.03, isEnabled: filled != nil && clozeSolved != true)
                            }
                            .silkyTactile(pressedScale: 0.96)
                            .draggable(filled ?? "") {
                                if let filled {
                                    sculptedKeycap(filled, shortcutNumber: nil, isPlaced: true, isUsed: false, accent: sky)
                                }
                            }
                            .dropDestination(for: String.self) { items, _ in
                                guard clozeSolved != true,
                                      let dropped = items.first,
                                      !dropped.isEmpty,
                                      cloze.options.contains(dropped),
                                      slotIdx < clozeSlots.count else { return false }
                                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                                NativeAudioEngine.shared.speak(dropped, languageId: topic.languageId, slow: false)
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    if let existingIdx = clozeSlots.firstIndex(of: dropped) {
                                        let previous = clozeSlots[slotIdx]
                                        clozeSlots[slotIdx] = dropped
                                        clozeSlots[existingIdx] = previous
                                    } else {
                                        clozeSlots[slotIdx] = dropped
                                    }
                                    clozeSolved = nil
                                }
                                return true
                            } isTargeted: { targeted in
                                targetedClozeSlotIndex = targeted ? slotIdx : (targetedClozeSlotIndex == slotIdx ? nil : targetedClozeSlotIndex)
                            }
                        }
                    }
                }
                .frame(maxWidth: 800)

                // Editorial English Translation Quote
                (Text("“").foregroundColor(sky.opacity(0.70)).fontWeight(.bold)
                 + Text(cloze.translation).foregroundColor(.secondary)
                 + Text("”").foregroundColor(sky.opacity(0.70)).fontWeight(.bold))
                    .scaledFont(size: 16.5, weight: .medium, design: .rounded)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 660)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 40)
            .padding(.vertical, 42)

            // Recessed Dark-Glass Keycap Tray
            recessedKeycapTray(caption: "SELECT MISSING WORDS · KEYBOARD 1 – \(cloze.options.count)") {
                FlowLayout(spacing: 12, lineSpacing: 12, alignment: .center) {
                    ForEach(Array(cloze.options.enumerated()), id: \.element) { idx, option in
                        let used = clozeSlots.contains(option)
                        Button {
                            guard !used, clozeSolved != true,
                                  let emptyIdx = clozeSlots.firstIndex(where: { $0 == nil }) else { return }
                            PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                            NativeAudioEngine.shared.speak(option, languageId: topic.languageId, slow: false)
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                                clozeSlots[emptyIdx] = option
                                clozeSolved = nil
                            }
                        } label: {
                            sculptedKeycap(option, shortcutNumber: idx + 1, isPlaced: false, isUsed: used, accent: sky)
                        }
                        .silkyTactile(pressedScale: 0.95)
                        .disabled(used || clozeSolved == true)
                        .draggable(option) {
                            sculptedKeycap(option, shortcutNumber: nil, isPlaced: true, isUsed: false, accent: sky)
                        }
                    }
                }
                .frame(maxWidth: 800)
            }
        }
    }

    // MARK: - 2. Sentence Builder Monolith Content

    private var sentenceBuilderMonolithContent: some View {
        let exercise = activeBuilder
        let lilac = PlayPalette.readableFocusLilac(for: colorScheme)
        let isDark = colorScheme == .dark

        return VStack(spacing: 0) {
            // Centered Island Crown with Target German Audio Island (post-check or ear-training)
            centeredIslandCrown(
                eyebrow: "\(topic.subStage) · TRANSLATE INTO GERMAN",
                accent: lilac
            ) {
                dynamicIslandAudioCapsule(
                    text: exercise.spokenGerman,
                    accent: lilac,
                    deepAccent: Color(red: 0.48, green: 0.23, blue: 0.93)
                )
            }

            fadeHairline

            // Hero Center Stage: English Prompt + Magnetic Assembly Rail
            VStack(spacing: 24) {
                (Text("“").foregroundColor(lilac.opacity(0.75)).fontWeight(.bold)
                 + Text(exercise.promptEnglish).foregroundColor(.primary)
                 + Text("”").foregroundColor(lilac.opacity(0.75)).fontWeight(.bold))
                    .scaledFont(size: 24, weight: .bold, design: .rounded)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 720)

                // Post-check reveal: German sentence with inline tap-to-gloss popover
                if builderCheckedCorrect != nil {
                    FlowLayout(spacing: 8, lineSpacing: 8, alignment: .center) {
                        ForEach(Array(exercise.targetTokens.enumerated()), id: \.offset) { idx, word in
                            let clean = word.trimmingCharacters(in: .punctuationCharacters)
                            let gloss = exercise.wordGlosses[word] ?? exercise.wordGlosses[clean] ?? "Tap to hear"
                            let isFocus = idx == exercise.focusWordIndex
                            let isPeeking = peekedWordIndex == idx

                            Button {
                                NativeAudioEngine.shared.speak(clean, languageId: topic.languageId, slow: false)
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.84)) {
                                    peekedWordIndex = (peekedWordIndex == idx) ? nil : idx
                                }
                            } label: {
                                Text(word)
                                    .scaledFont(size: 15, weight: isFocus ? .bold : .semibold, design: .rounded)
                                    .foregroundStyle(isFocus ? lilac : .secondary)
                                    .overlay(alignment: .bottom) {
                                        Rectangle()
                                            .stroke(style: StrokeStyle(lineWidth: 1.3, dash: [2, 2.5]))
                                            .foregroundStyle(isFocus ? lilac.opacity(0.85) : Color.secondary.opacity(0.45))
                                            .frame(height: 1)
                                            .offset(y: 2)
                                    }
                            }
                            .buttonStyle(.plain)
                            .overlay(alignment: .top) {
                                if isPeeking {
                                    Text(gloss)
                                        .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                                        .foregroundStyle(.primary)
                                        .fixedSize()
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(.ultraThickMaterial)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                        .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                                                )
                                                .shadow(color: .black.opacity(0.22), radius: 8, y: 4)
                                        )
                                        .offset(y: -34)
                                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                                        .zIndex(10)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: 700)
                    .transition(.opacity.combined(with: .move(edge: .top)))

                    if !exercise.grammarTip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "lightbulb.fill")
                                .scaledFont(size: 13)
                                .foregroundStyle(PlayPalette.readableAmber(for: colorScheme))
                                .padding(.top, 2)
                            Text(exercise.grammarTip)
                                .scaledFont(size: 13.5, weight: .medium, design: .rounded)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: 680, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(PlayPalette.readableAmber(for: colorScheme).opacity(0.10))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(PlayPalette.readableAmber(for: colorScheme).opacity(0.28), lineWidth: 1)
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                // Sculpted Magnetic Assembly Rail (Drag & Drop Reorderable)
                ZStack {
                    if builderSelected.isEmpty {
                        Text("Tap or drag tiles below to assemble the German sentence…")
                            .scaledFont(size: 15, weight: .medium, design: .rounded)
                            .foregroundStyle(.secondary.opacity(0.55))
                    } else {
                        FlowLayout(spacing: 10, lineSpacing: 10, alignment: .center) {
                            ForEach(builderSelected) { tile in
                                let isTargetedTile = targetedBuilderTileId == tile.id && builderCheckedCorrect != true
                                HStack(spacing: 4) {
                                    if isTargetedTile {
                                        Capsule()
                                            .fill(lilac)
                                            .frame(width: 3, height: 28)
                                            .transition(.scale.combined(with: .opacity))
                                    }
                                    Button {
                                        guard builderCheckedCorrect != true else { return }
                                        PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                            builderSelected.removeAll { $0.id == tile.id }
                                            builderCheckedCorrect = nil
                                        }
                                    } label: {
                                        sculptedKeycap(tile.text, shortcutNumber: nil, isPlaced: true, isUsed: false, accent: lilac)
                                    }
                                    .silkyTactile(pressedScale: 0.95)
                                    .draggable(tile.id) {
                                        sculptedKeycap(tile.text, shortcutNumber: nil, isPlaced: true, isUsed: false, accent: lilac)
                                    }
                                }
                                .dropDestination(for: String.self) { items, _ in
                                    guard builderCheckedCorrect != true,
                                          let draggedId = items.first else { return false }
                                    return handleBuilderDrop(draggedId: draggedId, beforeTileId: tile.id)
                                } isTargeted: { targeted in
                                    withAnimation(.spring(response: 0.22, dampingFraction: 0.84)) {
                                        targetedBuilderTileId = targeted ? tile.id : (targetedBuilderTileId == tile.id ? nil : targetedBuilderTileId)
                                    }
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: 760, minHeight: 74)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.black.opacity(isDark ? 0.22 : 0.035))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(
                                    isBuilderTrayTargeted ? lilac : lilac.opacity(builderSelected.isEmpty ? 0.30 : 0.45),
                                    style: StrokeStyle(lineWidth: isBuilderTrayTargeted ? 1.8 : 1.3, dash: builderSelected.isEmpty ? [5, 4] : [])
                                )
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .animation(.spring(response: 0.24, dampingFraction: 0.85), value: isBuilderTrayTargeted)
                .dropDestination(for: String.self) { items, _ in
                    guard builderCheckedCorrect != true,
                          let draggedId = items.first else { return false }
                    return handleBuilderDrop(draggedId: draggedId, beforeTileId: nil)
                } isTargeted: { targeted in
                    isBuilderTrayTargeted = targeted
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 40)
            .padding(.vertical, 36)

            // Recessed Dark-Glass Keycap Tray (Drop back to remove)
            recessedKeycapTray(
                caption: "TAP OR DRAG TILES IN ORDER · KEYBOARD 1 – \(min(9, builderPool.count))",
                tintOverlay: isBuilderBankTargeted ? PlayPalette.readableRose(for: colorScheme).opacity(0.08) : .clear
            ) {
                FlowLayout(spacing: 11, lineSpacing: 11, alignment: .center) {
                    ForEach(Array(builderPool.enumerated()), id: \.element.id) { idx, tile in
                        let isUsed = builderSelected.contains(tile)
                        Button {
                            guard !isUsed, builderCheckedCorrect != true else { return }
                            PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                            NativeAudioEngine.shared.speak(tile.text, languageId: topic.languageId, slow: false)
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                builderSelected.append(tile)
                                builderCheckedCorrect = nil
                            }
                        } label: {
                            sculptedKeycap(tile.text, shortcutNumber: idx < 9 ? idx + 1 : nil, isPlaced: false, isUsed: isUsed, accent: lilac)
                        }
                        .silkyTactile(pressedScale: 0.95)
                        .disabled(isUsed || builderCheckedCorrect == true)
                        .draggable(isUsed ? "" : tile.id) {
                            sculptedKeycap(tile.text, shortcutNumber: nil, isPlaced: true, isUsed: false, accent: lilac)
                        }
                    }
                }
                .frame(maxWidth: 800)
            }
            .dropDestination(for: String.self) { items, _ in
                guard builderCheckedCorrect != true,
                      let draggedId = items.first,
                      builderSelected.contains(where: { $0.id == draggedId }) else { return false }
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    builderSelected.removeAll { $0.id == draggedId }
                    builderCheckedCorrect = nil
                }
                return true
            } isTargeted: { targeted in
                isBuilderBankTargeted = targeted
            }
        }
    }

    // MARK: - 3. 60-Second Vocab Blitz Monolith Content

    private var vocabBlitzMonolithContent: some View {
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let rose = PlayPalette.readableRose(for: colorScheme)
        let isDark = colorScheme == .dark

        return VStack(spacing: 0) {
            // Centered Island Crown with Live Countdown + Match Telemetry Island
            centeredIslandCrown(
                eyebrow: "\(topic.subStage) · 60S VOCABULARY BLITZ",
                accent: amber
            ) {
                HStack(spacing: 14) {
                    HStack(spacing: 6) {
                        Image(systemName: "timer")
                            .font(.system(size: 13, weight: .bold))
                        Text(String(format: "00:%02d", secondsRemaining))
                            .scaledFont(size: 14, weight: .bold, design: .monospaced)
                            .monospacedDigit()
                    }
                    .foregroundStyle(secondsRemaining <= 10 ? rose : amber)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill((secondsRemaining <= 10 ? rose : amber).opacity(0.14))
                            .overlay(Capsule().strokeBorder((secondsRemaining <= 10 ? rose : amber).opacity(0.35), lineWidth: 1))
                    )

                    Text("\(matchedPairIds.count) / \(activeMatchPairs.count) MATCHED")
                        .scaledFont(size: 12.5, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(emerald)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(emerald.opacity(0.14))
                                .overlay(Capsule().strokeBorder(emerald.opacity(0.34), lineWidth: 1))
                        )
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(isDark ? Color(red: 0.055, green: 0.07, blue: 0.10).opacity(0.90) : Color.white.opacity(0.92))
                        .overlay(Capsule().strokeBorder(amber.opacity(0.26), lineWidth: 1))
                        .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.08), radius: 14, y: 6)
                )
            }

            fadeHairline

            // Paired Sculpted Glass Tiles
            HStack(alignment: .top, spacing: 24) {
                VStack(spacing: 12) {
                    ForEach(leftPairs) { pair in
                        let matched = matchedPairIds.contains(pair.id)
                        let selected = selectedLeftId == pair.id
                        Button {
                            guard !matched, secondsRemaining > 0 else { return }
                            NativeAudioEngine.shared.speak(pair.german, languageId: topic.languageId, slow: false)
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                selectedLeftId = pair.id
                            }
                            evaluateBlitzMatch()
                        } label: {
                            matchCard(pair.german, matched: matched, selected: selected, accent: amber)
                        }
                        .silkyTactile(pressedScale: 0.97)
                        .disabled(matched || secondsRemaining == 0)
                    }
                }
                .frame(maxWidth: .infinity)

                VStack(spacing: 12) {
                    ForEach(rightPairs) { pair in
                        let matched = matchedPairIds.contains(pair.id)
                        let selected = selectedRightId == pair.id
                        Button {
                            guard !matched, secondsRemaining > 0 else { return }
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                selectedRightId = pair.id
                            }
                            evaluateBlitzMatch()
                        } label: {
                            matchCard(pair.english, matched: matched, selected: selected, accent: amber)
                        }
                        .silkyTactile(pressedScale: 0.97)
                        .disabled(matched || secondsRemaining == 0)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: 780)
            .padding(.horizontal, 40)
            .padding(.vertical, 34)

            // Recessed Caption Strip
            recessedKeycapTray(caption: "TAP ONE GERMAN TILE ON THE LEFT AND ITS ENGLISH MATCH ON THE RIGHT") {
                EmptyView()
            }
        }
    }

    // MARK: - Recessed Dark-Glass Keycap Tray & Sculpted Keycaps

    private func recessedKeycapTray<Content: View>(
        caption: String,
        tintOverlay: Color = .clear,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isDark = colorScheme == .dark
        return VStack(spacing: 14) {
            Text(caption)
                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                .tracking(1.1)
                .foregroundStyle(.secondary.opacity(0.65))

            content()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.top, 22)
        .padding(.bottom, 26)
        .background(
            ZStack {
                Color.black.opacity(isDark ? 0.25 : 0.035)
                tintOverlay
            }
        )
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.primary.opacity(isDark ? 0.07 : 0.08))
                .frame(height: 1)
        }
    }

    private func sculptedKeycap(
        _ text: String,
        shortcutNumber: Int?,
        isPlaced: Bool,
        isUsed: Bool,
        accent: Color
    ) -> some View {
        let isDark = colorScheme == .dark
        return HStack(spacing: 9) {
            #if os(macOS)
            if let shortcutNumber {
                Text("\(shortcutNumber)")
                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary.opacity(0.70))
                    .frame(width: 21, height: 21)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.primary.opacity(isDark ? 0.065 : 0.06))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
                            )
                    )
            }
            #endif

            Text(text)
                .scaledFont(size: 16.5, weight: .semibold, design: .rounded)
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 19)
        .padding(.vertical, 11.5)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(
                    isPlaced
                        ? LinearGradient(colors: [accent.opacity(0.24), accent.opacity(0.12)], startPoint: .top, endPoint: .bottom)
                        : LinearGradient(
                            colors: isDark
                                ? [Color.white.opacity(0.078), Color.white.opacity(0.032)]
                                : [Color.white, Color.primary.opacity(0.03)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(
                            isPlaced ? accent.opacity(0.55) : Color.primary.opacity(isDark ? 0.13 : 0.14),
                            lineWidth: 1.1
                        )
                )
                .shadow(color: isUsed ? .clear : Color.black.opacity(isDark ? 0.44 : 0.12), radius: 0, y: 3.5)
                .shadow(color: isUsed ? .clear : Color.black.opacity(isDark ? 0.22 : 0.06), radius: 8, y: 6)
        )
        .silkyHover(cornerRadius: 15, glowColor: accent, hoverScale: 1.03, isEnabled: !isUsed)
        .opacity(isUsed ? 0.20 : 1.0)
    }

    private func matchCard(_ text: String, matched: Bool, selected: Bool, accent: Color) -> some View {
        let isDark = colorScheme == .dark
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        return Text(text)
            .scaledFont(size: 16.5, weight: selected ? .bold : .semibold, design: .rounded)
            .foregroundStyle(matched ? emerald : (selected ? accent : .primary))
            .strikethrough(matched)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, 20)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        matched
                            ? emerald.opacity(0.12)
                            : (selected
                               ? accent.opacity(0.16)
                               : Color.primary.opacity(isDark ? 0.048 : 0.04))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(
                                matched ? emerald.opacity(0.45) : (selected ? accent : Color.primary.opacity(0.13)),
                                lineWidth: selected ? 1.6 : 1.1
                            )
                    )
                    .shadow(color: matched ? .clear : Color.black.opacity(isDark ? 0.36 : 0.10), radius: 0, y: 3.5)
            )
            .silkyHover(cornerRadius: 16, glowColor: accent, hoverScale: 1.02, isEnabled: !matched)
            .opacity(matched ? 0.50 : 1.0)
    }

    // MARK: - Minimal Full-Width Bottom Footer

    private var minimalBottomFooter: some View {
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let rose = PlayPalette.readableRose(for: colorScheme)
        let feedback = currentFeedback

        let barTint: Color = {
            guard let feedback else { return Color.clear }
            return (feedback.isPositive ? emerald : rose).opacity(colorScheme == .dark ? 0.13 : 0.09)
        }()

        return VStack(spacing: 0) {
            Rectangle()
                .fill(
                    feedback != nil
                    ? (feedback!.isPositive ? emerald : rose).opacity(0.34)
                    : Color.primary.opacity(0.10)
                )
                .frame(height: 1)

            HStack(spacing: 14) {
                if let feedback {
                    HStack(spacing: 10) {
                        Image(systemName: feedback.isPositive ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 20, weight: .bold))
                        Text(feedback.message)
                            .scaledFont(size: 14.5, weight: .bold, design: .rounded)
                            .lineLimit(2)
                    }
                    .foregroundStyle(feedback.isPositive ? emerald : rose)
                    .transition(.opacity.combined(with: .move(edge: .leading)))
                } else {
                    leftFooterAction
                }

                Spacer(minLength: 12)

                rightFooterAction
            }
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 36)
            .padding(.vertical, 19)
            .background(barTint)
            .animation(.spring(response: 0.32, dampingFraction: 0.86), value: feedback?.message)
        }
    }

    @ViewBuilder
    private var leftFooterAction: some View {
        switch lesson.kind {
        case .audioCloze:
            Button {
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    clozeSlots = Array(repeating: nil, count: max(1, activeCloze.answers.count))
                    clozeSolved = nil
                }
            } label: {
                Text("RESET")
                    .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11.5)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(Color.primary.opacity(0.03))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1.1)
                            )
                    )
                    .silkyHover(cornerRadius: 13, glowColor: .secondary, hoverScale: 1.025, showSheen: false)
            }
            .silkyTactile(pressedScale: 0.96)
            .disabled(clozeSlots.allSatisfy { $0 == nil })
            .opacity(clozeSlots.allSatisfy { $0 == nil } ? 0.40 : 1)

        case .sentenceBuilder:
            Button {
                let nextIdx = builderSelected.count
                guard nextIdx < activeBuilder.targetTokens.count else { return }
                let needed = activeBuilder.targetTokens[nextIdx]
                if let tile = builderPool.first(where: { $0.text == needed && !builderSelected.contains($0) }) {
                    PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        builderSelected.append(tile)
                    }
                }
            } label: {
                Text("HINT")
                    .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 11.5)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(Color.primary.opacity(0.03))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1.1)
                            )
                    )
                    .silkyHover(cornerRadius: 13, glowColor: PlayPalette.readableAmber(for: colorScheme), hoverScale: 1.025, showSheen: false)
            }
            .silkyTactile(pressedScale: 0.96)

        default:
            Text("\(activeMatchPairs.count - matchedPairIds.count) pairs left")
                .scaledFont(size: 13.5, weight: .semibold, design: .rounded)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var rightFooterAction: some View {
        switch lesson.kind {
        case .audioCloze:
            if clozeSolved == true {
                primaryFooterPill(title: "CONTINUE →", tone: .emerald) { dismiss() }
            } else {
                let ready = !clozeSlots.contains(nil)
                primaryFooterPill(title: "CHECK", tone: .sky, enabled: ready) { checkClozeAnswer() }
            }

        case .sentenceBuilder:
            if builderCheckedCorrect == true {
                primaryFooterPill(title: "CONTINUE →", tone: .emerald) { dismiss() }
            } else {
                primaryFooterPill(title: "CHECK", tone: .sky, enabled: !builderSelected.isEmpty) { checkBuilderAnswer() }
            }

        case .vocabBlitz:
            if blitzFinished {
                primaryFooterPill(title: "CONTINUE →", tone: .emerald) { dismiss() }
            } else {
                EmptyView()
            }

        default:
            primaryFooterPill(title: "DONE", tone: .emerald) { dismiss() }
        }
    }

    private func primaryFooterPill(
        title: String,
        tone: TopicAccentTone,
        enabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        let primary = PlayPalette.primaryColor(for: tone)
        let secondaryTone: Color = tone == .emerald
            ? Color(red: 0.02, green: 0.59, blue: 0.41)
            : Color(red: 0.15, green: 0.39, blue: 0.92)

        return Button(action: action) {
            Text(title)
                .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                .tracking(0.8)
                .foregroundStyle(enabled ? .white : .secondary.opacity(0.45))
                .padding(.horizontal, 32)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            enabled
                                ? LinearGradient(colors: [primary, secondaryTone], startPoint: .topLeading, endPoint: .bottomTrailing)
                                : LinearGradient(colors: [Color.primary.opacity(0.09), Color.primary.opacity(0.09)], startPoint: .top, endPoint: .bottom)
                        )
                        .shadow(color: enabled ? primary.opacity(0.32) : .clear, radius: 14, y: 6)
                )
                .silkyHover(cornerRadius: 14, glowColor: primary, hoverScale: 1.03, isEnabled: enabled)
        }
        .silkyTactile(pressedScale: 0.96)
        .disabled(!enabled)
    }

    // MARK: - Keyboard Shortcuts (1–9, Backspace, Space, Return)

    private func handleKeyboardShortcut(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .space, !currentAudioText.isEmpty {
            NativeAudioEngine.shared.speak(currentAudioText, languageId: topic.languageId, slow: isSlowPlayback)
            return .handled
        }
        if press.key == .return {
            switch lesson.kind {
            case .audioCloze:
                if clozeSolved == true { dismiss(); return .handled }
                if !clozeSlots.contains(nil) { checkClozeAnswer(); return .handled }
            case .sentenceBuilder:
                if builderCheckedCorrect == true { dismiss(); return .handled }
                if !builderSelected.isEmpty { checkBuilderAnswer(); return .handled }
            case .vocabBlitz:
                if blitzFinished { dismiss(); return .handled }
            default: break
            }
            return .ignored
        }
        if press.key == .delete {
            switch lesson.kind {
            case .audioCloze where clozeSolved != true:
                if let lastIdx = clozeSlots.lastIndex(where: { $0 != nil }) {
                    PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                        clozeSlots[lastIdx] = nil
                        clozeSolved = nil
                    }
                    return .handled
                }
            case .sentenceBuilder where builderCheckedCorrect != true:
                if !builderSelected.isEmpty {
                    PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                        builderSelected.removeLast()
                        builderCheckedCorrect = nil
                    }
                    return .handled
                }
            default: break
            }
            return .ignored
        }
        if let digit = Int(press.characters), digit >= 1, digit <= 9 {
            let idx = digit - 1
            switch lesson.kind {
            case .audioCloze where clozeSolved != true:
                let options = activeCloze.options
                guard idx < options.count else { return .ignored }
                let option = options[idx]
                guard !clozeSlots.contains(option), let emptyIdx = clozeSlots.firstIndex(where: { $0 == nil }) else { return .ignored }
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                NativeAudioEngine.shared.speak(option, languageId: topic.languageId, slow: false)
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    clozeSlots[emptyIdx] = option
                    clozeSolved = nil
                }
                return .handled
            case .sentenceBuilder where builderCheckedCorrect != true:
                guard idx < builderPool.count else { return .ignored }
                let tile = builderPool[idx]
                guard !builderSelected.contains(tile) else { return .ignored }
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                NativeAudioEngine.shared.speak(tile.text, languageId: topic.languageId, slow: false)
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    builderSelected.append(tile)
                    builderCheckedCorrect = nil
                }
                return .handled
            default:
                return .ignored
            }
        }
        return .ignored
    }

    private var currentFeedback: (isPositive: Bool, message: String)? {
        switch lesson.kind {
        case .audioCloze:
            guard let ok = clozeSolved else { return nil }
            return ok
                ? (true, "Sharp ear! +\(earnedXP) XP")
                : (false, "Not quite — tap or drag a blank to adjust.")
        case .sentenceBuilder:
            guard let ok = builderCheckedCorrect else { return nil }
            return ok
                ? (true, "Great German! +\(earnedXP) XP")
                : (false, "Try reordering — tap any German word above for a hint.")
        case .vocabBlitz:
            guard blitzFinished else { return nil }
            return (true, "Cleared in \(60 - secondsRemaining)s! +\(earnedXP) XP")
        default:
            return nil
        }
    }

    // MARK: - Drag & Drop Reorder Helper

    private func handleBuilderDrop(draggedId: String, beforeTileId: String?) -> Bool {
        guard !draggedId.isEmpty else { return false }

        if let fromIdx = builderSelected.firstIndex(where: { $0.id == draggedId }) {
            let moving = builderSelected[fromIdx]
            if let beforeTileId,
               let targetIdx = builderSelected.firstIndex(where: { $0.id == beforeTileId }) {
                guard fromIdx != targetIdx else { return false }
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                    builderSelected.remove(at: fromIdx)
                    let adjustedIdx = fromIdx < targetIdx ? max(0, targetIdx - 1) : targetIdx
                    builderSelected.insert(moving, at: min(adjustedIdx, builderSelected.count))
                    builderCheckedCorrect = nil
                }
                return true
            } else {
                PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
                withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                    builderSelected.remove(at: fromIdx)
                    builderSelected.append(moving)
                    builderCheckedCorrect = nil
                }
                return true
            }
        }

        if let poolTile = builderPool.first(where: { $0.id == draggedId }) {
            PlaySoundFXEngine.shared.play(.tileTap, enabled: store.playProfile.soundEffectsEnabled)
            NativeAudioEngine.shared.speak(poolTile.text, languageId: topic.languageId, slow: false)
            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                if let beforeTileId,
                   let targetIdx = builderSelected.firstIndex(where: { $0.id == beforeTileId }) {
                    builderSelected.insert(poolTile, at: targetIdx)
                } else {
                    builderSelected.append(poolTile)
                }
                builderCheckedCorrect = nil
            }
            return true
        }
        return false
    }

    // MARK: - Evaluation & Setup

    private func checkClozeAnswer() {
        let ok = zip(clozeSlots, activeCloze.answers).allSatisfy { $0.0 == $0.1 }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            clozeSolved = ok
        }
        if ok {
            combo = min(4, combo + 1)
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            let spoken = activeCloze.spokenGerman
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 280_000_000)
                NativeAudioEngine.shared.speak(spoken, languageId: topic.languageId, slow: false)
            }
            let base = activeSubStep == 1 ? 20 : (activeSubStep == 2 ? 25 : 40)
            let gained = store.completePlaySubLesson(lessonId: lesson.id, kind: .audioCloze, subStep: activeSubStep, baseXP: base, comboMultiplier: 1)
            store.recordLearningSessionOutcome(accuracyPercent: combo > 1 ? 100 : 85, xpEarned: gained)
            earnedXP = gained
            onEarnedXP(gained)
        } else {
            combo = 1
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
            store.deductPlayHeart()
        }
    }

    private func checkBuilderAnswer() {
        let attempt = builderSelected.map(\.text).joined(separator: " ")
        let expected = activeBuilder.targetTokens.joined(separator: " ")
        let ok = attempt == expected
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            builderCheckedCorrect = ok
        }
        if ok {
            combo = min(4, combo + 1)
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            let spoken = activeBuilder.spokenGerman
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 280_000_000)
                NativeAudioEngine.shared.speak(spoken, languageId: topic.languageId, slow: false)
            }
            let base = activeSubStep == 1 ? 20 : (activeSubStep == 2 ? 25 : 40)
            let gained = store.completePlaySubLesson(lessonId: lesson.id, kind: .sentenceBuilder, subStep: activeSubStep, baseXP: base, comboMultiplier: combo)
            store.recordLearningSessionOutcome(accuracyPercent: combo > 1 ? 100 : 85, xpEarned: gained)
            earnedXP = gained
            onEarnedXP(gained)
        } else {
            combo = 1
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
            store.deductPlayHeart()
        }
    }

    private func evaluateBlitzMatch() {
        guard let l = selectedLeftId, let r = selectedRightId else { return }
        if l == r {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                matchedPairIds.insert(l)
                selectedLeftId = nil
                selectedRightId = nil
                combo = min(4, combo + 1)
            }
            if matchedPairIds.count == activeMatchPairs.count {
                blitzFinished = true
                PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
                let base = activeSubStep == 1 ? 25 : (activeSubStep == 2 ? 25 : 40)
                let gained = store.completePlaySubLesson(lessonId: lesson.id, kind: .vocabBlitz, subStep: activeSubStep, baseXP: base, comboMultiplier: 1)
                store.recordLearningSessionOutcome(accuracyPercent: 100, xpEarned: gained)
                earnedXP = gained
                onEarnedXP(gained)
            } else {
                PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            }
        } else {
            combo = 1
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
            selectedLeftId = nil
            selectedRightId = nil
        }
    }

    private func setupGame() {
        let b = activeBuilder
        builderPool = (b.targetTokens + b.distractors).enumerated().map { WordTile(id: "\($0.offset)-\($0.element)", text: $0.element) }.shuffled()
        builderSelected = []
        builderCheckedCorrect = nil
        peekedWordIndex = nil

        leftPairs = activeMatchPairs.shuffled()
        rightPairs = activeMatchPairs.shuffled()
        matchedPairIds = []
        selectedLeftId = nil
        selectedRightId = nil
        secondsRemaining = 60
        blitzFinished = false

        clozeSlots = Array(repeating: nil, count: max(1, activeCloze.answers.count))
        clozeSolved = nil
        earnedXP = 0
    }

    // MARK: - Tidy 3-Step Sub-Lesson Bar (1/3 Core -> 2/3 AI Mix -> 3/3 Mastery)

    private var aiRemixDeckBar: some View {
        let aiReady = store.isPlayAIReady(for: topic.languageId)
        let isDark = colorScheme == .dark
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
                            activeSubStep = item.num
                            syncRoundSelectionForSubStep(item.num, autoGenerateIfNeeded: item.num >= 2)
                        } label: {
                            HStack(spacing: 4) {
                                if isDone && !isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundStyle(PlayPalette.readableEmerald(for: colorScheme))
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

                HStack(spacing: 2) {
                    Button {
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                            refreshSpinAngle += 360
                        }
                        if activeSubStep == 1 {
                            sessionReloadNonce += 1
                            sessionProgress = 0.08
                        } else if aiReady {
                            generateAIRemixRound()
                        } else {
                            sessionReloadNonce += 1
                            sessionProgress = 0.08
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
                    .help("Refresh with a fresh variation")

                    Rectangle()
                        .fill(Color.primary.opacity(isDark ? 0.14 : 0.10))
                        .frame(width: 1, height: 14)

                    Menu {
                        ForEach(levelVibes) { vibe in
                            Button {
                                selectedVibe = vibe
                                if activeSubStep < 2 { activeSubStep = 2 }
                                if aiReady {
                                    generateAIRemixRound()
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
                            Text(isGeneratingRemix ? "Loading…" : (aiReady ? "Remix" : "Connect AI"))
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
            setupGame()
            return
        }
        let targetStep = min(3, max(2, step))
        aiRounds = store.aiRemixRounds(for: topic.id, kind: lesson.kind, subStep: targetStep)
        if !aiRounds.isEmpty {
            selectedAIRoundIndex = aiRounds.count - 1
            setupGame()
        } else if autoGenerateIfNeeded && store.isPlayAIReady(for: topic.languageId) {
            selectedVibe = PlayRemixVibe.defaultVibe(for: topic.level, subStep: targetStep)
            generateAIRemixRound()
        } else {
            selectedAIRoundIndex = nil
            setupGame()
        }
    }

    private func generateAIRemixRound() {
        let targetStep = min(3, max(2, activeSubStep))
        sessionReloadNonce += 1
        isGeneratingRemix = true
        remixError = nil
        let allExisting = store.aiRemixRounds(for: topic.id, kind: lesson.kind)
        var avoid: [String] = []
        switch lesson.kind {
        case .audioCloze:
            avoid = [topic.cloze.spokenGerman] + allExisting.compactMap { $0.cloze?.spokenGerman }
        case .sentenceBuilder:
            avoid = [topic.builder.spokenGerman] + allExisting.compactMap { $0.builder?.spokenGerman }
        case .vocabBlitz:
            avoid = topic.matchPairs.map(\.german) + allExisting.flatMap { ($0.matchPairs ?? []).map(\.german) }
        default:
            break
        }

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
                    setupGame()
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
