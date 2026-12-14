import SwiftUI
import LinguaVerveCore

/// 3-Card Interleaved AI Mix Workout (`2/3 AI Mix`):
/// Card 1: Listen & Catch (Auditory Cloze) -> Card 2: Spot the Trap (Grammar Contrast + CorrectionDiff) -> Card 3: 3-Pair Recall Sprint.
public struct PlayAIMixWorkoutView: View {
    @Bindable var store: CurriculumStore
    public let topic: PlayTopicUnit
    public let lesson: PlayLessonNode
    public let pack: PlayAIMixWorkoutPack
    public let accentColor: Color
    public var onCompletedWorkout: (_ accuracyPercent: Int, _ bestCombo: Int, _ gainedXP: Int) -> Void
    public var onAdvanceToMastery: () -> Void
    public var onRequestReload: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var currentCardIndex: Int = 0 // 0 = Cloze, 1 = Spot the Trap, 2 = Recall Sprint, 3 = Summary
    @State private var combo: Int = 1
    @State private var bestCombo: Int = 1
    @State private var totalAttempts: Int = 0
    @State private var correctAttempts: Int = 0
    @State private var earnedXP: Int = 0
    @State private var hasReportedCompletion: Bool = false

    // Card 1: Listen & Catch Cloze
    @State private var clozeSlots: [String?] = []
    @State private var clozeCheckedCorrect: Bool? = nil

    // Card 2: Spot the Trap
    @State private var selectedTrapIndex: Int? = nil

    // Card 3: 3-Pair Recall Sprint
    @State private var leftPairs: [MatchBlitzPair] = []
    @State private var rightPairs: [MatchBlitzPair] = []
    @State private var selectedLeftId: String? = nil
    @State private var matchedPairIds: Set<String> = []

    public init(
        store: CurriculumStore,
        topic: PlayTopicUnit,
        lesson: PlayLessonNode,
        pack: PlayAIMixWorkoutPack,
        accentColor: Color,
        onCompletedWorkout: @escaping (_ accuracyPercent: Int, _ bestCombo: Int, _ gainedXP: Int) -> Void,
        onAdvanceToMastery: @escaping () -> Void,
        onRequestReload: @escaping () -> Void
    ) {
        self.store = store
        self.topic = topic
        self.lesson = lesson
        self.pack = pack
        self.accentColor = accentColor
        self.onCompletedWorkout = onCompletedWorkout
        self.onAdvanceToMastery = onAdvanceToMastery
        self.onRequestReload = onRequestReload
    }

    private var emerald: Color { PlayPalette.readableEmerald(for: colorScheme) }
    private var rose: Color { PlayPalette.readableRose(for: colorScheme) }
    private var amber: Color { PlayPalette.readableAmber(for: colorScheme) }

    private var trapOptions: [(text: String, isNatural: Bool)] {
        let naturalFirst = (pack.id.count % 2 == 0)
        return naturalFirst
            ? [(pack.trap.naturalSentence, true), (pack.trap.trapSentence, false)]
            : [(pack.trap.trapSentence, false), (pack.trap.naturalSentence, true)]
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            workoutProgressHeader

            Group {
                switch currentCardIndex {
                case 0:
                    card1ListenAndCatch
                case 1:
                    card2SpotTheTrap
                case 2:
                    card3RecallSprint
                default:
                    workoutSummaryCard
                }
            }
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .opacity.combined(with: .move(edge: .trailing)),
                removal: .opacity.combined(with: .move(edge: .leading))
            ))
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .onAppear {
            resetWorkoutState()
        }
        .onChange(of: pack.id) { _, _ in
            resetWorkoutState()
        }
    }

    // MARK: - Top 3-Segment Workout Header

    private var workoutProgressHeader: some View {
        let cardTitles = ["1 · Listen & Catch", "2 · Spot the Trap", "3 · Recall Sprint"]
        let isDark = colorScheme == .dark

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: pack.isAIGenerated ? "sparkles" : "bolt.fill")
                        .font(.system(size: 10.5, weight: .bold))
                    Text(pack.isAIGenerated ? "AI MIX WORKOUT · \(pack.cefrLevel.rawValue)" : "MIX WORKOUT · \(pack.cefrLevel.rawValue)")
                        .scaledFont(size: 11, weight: .bold, design: .monospaced)
                }
                .foregroundStyle(accentColor)

                Spacer()

                if combo >= 2 {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("\(combo)× Streak")
                            .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                            .monospacedDigit()
                    }
                    .foregroundStyle(amber)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(amber.opacity(isDark ? 0.16 : 0.12)))
                }

                Text(currentCardIndex < 3 ? cardTitles[currentCardIndex] : "Workout Complete")
                    .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { idx in
                    Capsule()
                        .fill(
                            idx < currentCardIndex
                                ? emerald
                                : (idx == currentCardIndex ? accentColor : Color.primary.opacity(isDark ? 0.12 : 0.09))
                        )
                        .frame(height: 5)
                        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: currentCardIndex)
                }
            }
        }
    }

    // MARK: - Card 1: Listen & Catch (Audio Cloze)

    private var card1ListenAndCatch: some View {
        let isDark = colorScheme == .dark
        let allFilled = !clozeSlots.isEmpty && clozeSlots.allSatisfy { $0 != nil }

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 12) {
                FancyAudioOrbButton(
                    text: pack.cloze.spokenGerman,
                    languageId: pack.languageId,
                    showLabel: true,
                    includeSlowButton: true
                )
                Spacer()
                Text("Tap the missing word")
                    .scaledFont(size: 12.5, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            // Sentence with interactive blank slots
            VStack(alignment: .leading, spacing: 8) {
                FlowLayout(spacing: 6, lineSpacing: 8) {
                    var blankCounter = 0
                    ForEach(Array(pack.cloze.tokens.enumerated()), id: \.offset) { _, token in
                        if let word = token {
                            Text(word)
                                .scaledFont(size: 17, weight: .semibold, design: .rounded)
                                .foregroundStyle(.primary)
                                .padding(.vertical, 4)
                        } else {
                            let slotIdx = {
                                let current = blankCounter
                                blankCounter += 1
                                return current
                            }()
                            let filled = slotIdx < clozeSlots.count ? clozeSlots[slotIdx] : nil
                            Button {
                                if slotIdx < clozeSlots.count {
                                    clozeSlots[slotIdx] = nil
                                    clozeCheckedCorrect = nil
                                }
                            } label: {
                                Text(filled ?? "_____")
                                    .scaledFont(size: 16.5, weight: .bold, design: .rounded)
                                    .foregroundStyle(
                                        clozeCheckedCorrect == true
                                            ? emerald
                                            : (clozeCheckedCorrect == false ? rose : accentColor)
                                    )
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(accentColor.opacity(isDark ? 0.14 : 0.10))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .strokeBorder(
                                                        clozeCheckedCorrect == true ? emerald : (clozeCheckedCorrect == false ? rose : accentColor.opacity(0.6)),
                                                        style: StrokeStyle(lineWidth: 1.5, dash: filled == nil ? [5, 4] : [])
                                                    )
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Text(pack.cloze.translation)
                    .scaledFont(size: 13.5, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.primary.opacity(isDark ? 0.05 : 0.035))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                    )
            )

            // Option pills
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(pack.cloze.options, id: \.self) { option in
                    let isUsed = clozeSlots.contains(option)
                    Button {
                        store.recordLearningInteraction()
                        NativeAudioEngine.shared.speak(option, languageId: pack.languageId, slow: false)
                        if let emptyIdx = clozeSlots.firstIndex(where: { $0 == nil }) {
                            clozeSlots[emptyIdx] = option
                            clozeCheckedCorrect = nil
                        }
                    } label: {
                        Text(option)
                            .scaledFont(size: 14.5, weight: .semibold, design: .rounded)
                            .foregroundStyle(isUsed ? .secondary : .primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(Color.primary.opacity(isUsed ? 0.03 : (isDark ? 0.08 : 0.055)))
                                    .overlay(Capsule().strokeBorder(Color.primary.opacity(isUsed ? 0.06 : 0.14), lineWidth: 1))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(isUsed || clozeCheckedCorrect == true)
                }
            }

            HStack {
                if clozeCheckedCorrect == false {
                    Text("Not quite — tap the blank to swap or listen at 0.75×.")
                        .scaledFont(size: 12.5, weight: .medium, design: .rounded)
                        .foregroundStyle(rose)
                } else if clozeCheckedCorrect == true {
                    Label("Locked in!", systemImage: "checkmark.circle.fill")
                        .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                        .foregroundStyle(emerald)
                }
                Spacer()
                if clozeCheckedCorrect == true {
                    Button("Next Card →") {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                            currentCardIndex = 1
                        }
                    }
                    .buttonStyle(GoldenGatePrimaryButtonStyle(accent: emerald))
                } else {
                    Button("Check") {
                        checkCard1Cloze()
                    }
                    .buttonStyle(GoldenGatePrimaryButtonStyle(accent: accentColor))
                    .disabled(!allFilled)
                }
            }
        }
    }

    // MARK: - Card 2: Spot the Trap (Grammar Contrast + CorrectionDiff)

    private var card2SpotTheTrap: some View {
        let isDark = colorScheme == .dark
        let options = trapOptions
        let hasAnswered = selectedTrapIndex != nil
        let answeredCorrectly = selectedTrapIndex.map { options[$0].isNatural } ?? false

        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(pack.trap.prompt)
                    .scaledFont(size: 17.5, weight: .bold, design: .rounded)
                    .foregroundStyle(.primary)
                Text("Compare both sentences carefully — one has a realistic learner slip.")
                    .scaledFont(size: 13, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 10) {
                ForEach(Array(options.enumerated()), id: \.offset) { idx, opt in
                    let isSelected = selectedTrapIndex == idx
                    let showRight = hasAnswered && opt.isNatural
                    let showWrong = isSelected && !opt.isNatural
                    let borderColor: Color = showRight ? emerald : (showWrong ? rose : Color.primary.opacity(0.12))
                    let fillTint: Color = showRight
                        ? emerald.opacity(isDark ? 0.14 : 0.10)
                        : (showWrong ? rose.opacity(isDark ? 0.14 : 0.10) : Color.primary.opacity(isDark ? 0.05 : 0.035))

                    Button {
                        guard !hasAnswered else { return }
                        handleCard2Selection(idx: idx, isNatural: opt.isNatural)
                    } label: {
                        HStack(alignment: .center, spacing: 12) {
                            Text(idx == 0 ? "A" : "B")
                                .scaledFont(size: 12, weight: .bold, design: .monospaced)
                                .foregroundStyle(showRight ? .white : (showWrong ? .white : .secondary))
                                .frame(width: 26, height: 26)
                                .background(
                                    Circle().fill(showRight ? emerald : (showWrong ? rose : Color.primary.opacity(0.08)))
                                )

                            Text(opt.text)
                                .scaledFont(size: 15.5, weight: .semibold, design: .rounded)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            if showRight {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(emerald)
                            } else if showWrong {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(rose)
                            }
                        }
                        .padding(15)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(fillTint)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(borderColor, lineWidth: (showRight || showWrong) ? 1.5 : 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            if hasAnswered {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Label(answeredCorrectly ? "Sharp eye!" : "Watch that trap:", systemImage: answeredCorrectly ? "sparkles" : "exclamationmark.triangle.fill")
                            .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                            .foregroundStyle(answeredCorrectly ? emerald : amber)
                        Spacer()
                        FancyAudioOrbButton(
                            text: pack.trap.naturalSentence,
                            languageId: pack.languageId,
                            showLabel: false,
                            includeSlowButton: true
                        )
                    }

                    CorrectionDiffView(original: pack.trap.trapSentence, corrected: pack.trap.naturalSentence)

                    Text(pack.trap.explanation)
                        .scaledFont(size: 13, weight: .regular, design: .rounded)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.primary.opacity(isDark ? 0.05 : 0.035))
                )

                HStack {
                    Spacer()
                    Button("Final Card →") {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                            currentCardIndex = 2
                        }
                    }
                    .buttonStyle(GoldenGatePrimaryButtonStyle(accent: emerald))
                }
            }
        }
    }

    // MARK: - Card 3: 3-Pair Recall Sprint

    private var card3RecallSprint: some View {
        let isDark = colorScheme == .dark

        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Match all 3 pairs to finish your workout")
                    .scaledFont(size: 17, weight: .bold, design: .rounded)
                Text("Tap a \(LearningLanguage.from(pack.languageId).name) phrase on the left, then its meaning on the right.")
                    .scaledFont(size: 13, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 10) {
                    ForEach(leftPairs) { pair in
                        let matched = matchedPairIds.contains(pair.id)
                        let selected = selectedLeftId == pair.id
                        Button {
                            guard !matched else { return }
                            store.recordLearningInteraction()
                            selectedLeftId = pair.id
                            NativeAudioEngine.shared.speak(pair.german, languageId: pack.languageId, slow: false)
                        } label: {
                            HStack {
                                Text(pair.german)
                                    .scaledFont(size: 14.5, weight: .semibold, design: .rounded)
                                    .foregroundStyle(matched ? .secondary : .primary)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 4)
                                if matched {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(emerald)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(selected ? accentColor.opacity(isDark ? 0.18 : 0.12) : Color.primary.opacity(isDark ? 0.05 : 0.035))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(matched ? emerald.opacity(0.45) : (selected ? accentColor : Color.primary.opacity(0.11)), lineWidth: selected ? 1.5 : 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .opacity(matched ? 0.55 : 1)
                    }
                }

                VStack(spacing: 10) {
                    ForEach(rightPairs) { pair in
                        let matched = matchedPairIds.contains(pair.id)
                        Button {
                            guard !matched, let leftId = selectedLeftId else { return }
                            evaluateRecallPair(leftId: leftId, rightId: pair.id)
                        } label: {
                            HStack {
                                Text(pair.english)
                                    .scaledFont(size: 14.5, weight: .medium, design: .rounded)
                                    .foregroundStyle(matched ? .secondary : .primary)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 4)
                                if matched {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(emerald)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.primary.opacity(isDark ? 0.05 : 0.035))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(matched ? emerald.opacity(0.45) : Color.primary.opacity(0.11), lineWidth: 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .opacity(matched ? 0.55 : 1)
                    }
                }
            }
        }
    }

    // MARK: - Workout Summary Card

    private var workoutSummaryCard: some View {
        let accuracy = totalAttempts > 0 ? min(100, Int((Double(correctAttempts) / Double(totalAttempts) * 100).rounded())) : 100
        let isDark = colorScheme == .dark

        return VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(emerald.opacity(isDark ? 0.18 : 0.12))
                    .frame(width: 64, height: 64)
                Image(systemName: "sparkles")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(emerald)
            }

            VStack(spacing: 5) {
                Text("2/3 AI Mix Complete!")
                    .scaledFont(size: 22, weight: .bold, design: .rounded)
                Text("You trained listening, grammar contrast, and active recall in one streak.")
                    .scaledFont(size: 13.5, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 14) {
                summaryMetric(label: "ACCURACY", value: "\(accuracy)%", tint: emerald)
                summaryMetric(label: "BEST STREAK", value: "\(bestCombo)×", tint: amber)
                summaryMetric(label: "XP EARNED", value: "+\(earnedXP)", tint: accentColor)
            }

            HStack(spacing: 12) {
                Button("Play Fresh Mix ↻") {
                    onRequestReload()
                }
                .buttonStyle(.plain)
                .scaledFont(size: 13.5, weight: .semibold, design: .rounded)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(Color.primary.opacity(0.06))
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
                )

                Button("Continue → 3/3 Mastery ★") {
                    onAdvanceToMastery()
                }
                .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.deepGold))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }

    private func summaryMetric(label: String, value: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .scaledFont(size: 20, weight: .bold, design: .monospaced)
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(label)
                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(colorScheme == .dark ? 0.12 : 0.08))
        )
    }

    // MARK: - Actions

    private func resetWorkoutState() {
        currentCardIndex = 0
        combo = 1
        bestCombo = 1
        totalAttempts = 0
        correctAttempts = 0
        earnedXP = 0
        hasReportedCompletion = false
        clozeSlots = Array(repeating: nil, count: max(1, pack.cloze.answers.count))
        clozeCheckedCorrect = nil
        selectedTrapIndex = nil
        leftPairs = pack.quickPairs.shuffled()
        rightPairs = pack.quickPairs.shuffled()
        selectedLeftId = nil
        matchedPairIds = []
    }

    private func checkCard1Cloze() {
        totalAttempts += 1
        let ok = zip(clozeSlots, pack.cloze.answers).allSatisfy { $0.0 == $0.1 }
        withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
            clozeCheckedCorrect = ok
        }
        if ok {
            correctAttempts += 1
            combo = min(3, combo + 1)
            bestCombo = max(bestCombo, combo)
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            NativeAudioEngine.shared.speak(pack.cloze.spokenGerman, languageId: pack.languageId, slow: false)
        } else {
            combo = 1
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
        }
    }

    private func handleCard2Selection(idx: Int, isNatural: Bool) {
        totalAttempts += 1
        store.recordLearningInteraction()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            selectedTrapIndex = idx
        }
        if isNatural {
            correctAttempts += 1
            combo = min(3, combo + 1)
            bestCombo = max(bestCombo, combo)
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
        } else {
            combo = 1
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
        }
        NativeAudioEngine.shared.speak(pack.trap.naturalSentence, languageId: pack.languageId, slow: false)
    }

    private func evaluateRecallPair(leftId: String, rightId: String) {
        totalAttempts += 1
        if leftId == rightId {
            correctAttempts += 1
            combo = min(3, combo + 1)
            bestCombo = max(bestCombo, combo)
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                matchedPairIds.insert(leftId)
                selectedLeftId = nil
            }
            if matchedPairIds.count >= pack.quickPairs.count {
                finishWorkout()
            } else {
                PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            }
        } else {
            combo = 1
            selectedLeftId = nil
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
        }
    }

    private func finishWorkout() {
        guard !hasReportedCompletion else { return }
        hasReportedCompletion = true
        PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
        let accuracy = totalAttempts > 0 ? min(100, Int((Double(correctAttempts) / Double(totalAttempts) * 100).rounded())) : 100
        let gained = store.completePlaySubLesson(
            lessonId: lesson.id,
            kind: lesson.kind,
            subStep: 2,
            baseXP: 35,
            comboMultiplier: 1
        )
        store.recordLearningSessionOutcome(accuracyPercent: accuracy, xpEarned: gained)
        earnedXP = gained
        onCompletedWorkout(accuracy, bestCombo, gained)
        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
            currentCardIndex = 3
        }
    }
}
