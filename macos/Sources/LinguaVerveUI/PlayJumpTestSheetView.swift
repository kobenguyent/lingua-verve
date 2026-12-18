import SwiftUI
import LinguaVerveCore

/// Standardized Placement & Jump-Ahead Checkpoint Test for skipping ahead to a locked CEFR level or Topic.
public struct PlayJumpTestSheetView: View {
    @Bindable var store: CurriculumStore
    public let target: PlayJumpTestTarget
    public var onUnlocked: (Int) -> Void
    public var onDismiss: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var questions: [PlayJumpTestQuestion] = []
    @State private var currentIndex: Int = 0
    @State private var correctCount: Int = 0
    @State private var mistakes: Int = 0

    // Per-question interaction state
    @State private var selectedOption: String? = nil
    @State private var builtTokens: [String] = []
    @State private var remainingPool: [String] = []
    @State private var answeredCorrectly: Bool? = nil

    // Completion state
    @State private var phase: TestPhase = .intro
    @State private var unlockedXP: Int = 0

    private enum TestPhase {
        case intro
        case active
        case passed
        case failed
    }

    public init(
        store: CurriculumStore,
        target: PlayJumpTestTarget,
        onUnlocked: @escaping (Int) -> Void,
        onDismiss: (() -> Void)? = nil
    ) {
        self.store = store
        self.target = target
        self.onUnlocked = onUnlocked
        self.onDismiss = onDismiss
    }

    private func closeSheet() {
        if let onDismiss {
            onDismiss()
        } else {
            dismiss()
        }
    }

    private var activeLanguageId: String {
        switch target {
        case .level: return store.courseLanguageId
        case .topic(let topic): return topic.languageId
        }
    }

    private var maxLives: Int { target.maxMistakesAllowed + 1 }
    private var livesRemaining: Int { max(0, maxLives - mistakes) }

    private var currentQuestion: PlayJumpTestQuestion? {
        guard questions.indices.contains(currentIndex) else { return nil }
        return questions[currentIndex]
    }

    private var jumpTestBackdropColor: Color {
        if colorScheme == .dark {
            return Color(red: 0.11, green: 0.115, blue: 0.125)
        }
        #if os(macOS)
        return Color(nsColor: .windowBackgroundColor)
        #else
        return Color(uiColor: .systemGroupedBackground)
        #endif
    }

    public var body: some View {
        let content = VStack(spacing: 0) {
            headerBar
            Divider().opacity(0.4)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    switch phase {
                    case .intro:
                        introCard
                    case .active:
                        if let q = currentQuestion {
                            activeQuestionView(q)
                        }
                    case .passed:
                        resultSummaryCard(didPass: true)
                    case .failed:
                        resultSummaryCard(didPass: false)
                    }
                }
                .padding(32)
                .frame(maxWidth: 960, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .clipped()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(jumpTestBackdropColor)
        #if os(macOS)
        .onExitCommand {
            closeSheet()
        }
        #endif
        .trackLearningSession(
            store: store,
            activity: .playPath,
            languageId: activeLanguageId,
            cefrLevel: {
                switch target {
                case .level(let level): return level
                case .topic(let topic): return topic.level
                }
            }()
        )
        .onAppear {
            if questions.isEmpty {
                questions = PlayJumpTestGenerator.questions(
                    for: target,
                    languageId: activeLanguageId,
                    courses: store.bundle.intensiveCourses
                )
            }
        }

        if onDismiss != nil {
            content
        } else {
            content
                .playAdaptiveLessonSheetFrame()
                .interactiveDismissDisabled(true)
        }
    }

    // MARK: - Top Header Bar

    private var headerBar: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(target.badgeLabel)
                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    .foregroundStyle(PlayPalette.readableSky(for: colorScheme))
                Text(target.title)
                    .scaledFont(size: 16.5, weight: .bold, design: .rounded)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if phase == .active {
                // Progress + Test Lives
                HStack(spacing: 10) {
                    Text("\(currentIndex + 1)/\(max(1, questions.count))")
                        .scaledFont(size: 12.5, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)

                    HStack(spacing: 4) {
                        ForEach(0..<maxLives, id: \.self) { idx in
                            Image(systemName: idx < livesRemaining ? "shield.fill" : "shield")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(
                                    idx < livesRemaining
                                    ? PlayPalette.readableEmerald(for: colorScheme)
                                    : Color.secondary.opacity(0.35)
                                )
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.primary.opacity(0.05)))
            }

            Button("Close") {
                closeSheet()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    // MARK: - Intro Gate Card

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 16) {
                ScholarOwlCompanionView(size: 68)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ready to jump ahead?")
                        .scaledFont(size: 21, weight: .bold, design: .rounded)
                    Text(target.subtitle)
                        .scaledFont(size: 14, weight: .regular, design: .rounded)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // Standard Test Rules
            VStack(alignment: .leading, spacing: 10) {
                ruleRow(
                    icon: "list.bullet.clipboard.fill",
                    color: PlayPalette.readableSky(for: colorScheme),
                    title: "\(questions.count) Standardized Checkpoint Questions",
                    detail: "Covers vocabulary, German audio comprehension, dialogue, and word order."
                )
                ruleRow(
                    icon: "checkmark.seal.fill",
                    color: PlayPalette.readableEmerald(for: colorScheme),
                    title: "Pass Mark: \(Int(target.passingScoreRatio * 100))% · \(maxLives) Test Shields",
                    detail: "No hearts or penalties — you can retry anytime."
                )
                ruleRow(
                    icon: "bolt.fill",
                    color: PlayPalette.readableAmber(for: colorScheme),
                    title: "Instant Unlock + \(target.rewardXP) XP Placement Bonus",
                    detail: "Passing immediately opens this section and marks your milestone."
                )
            }
            .padding(16)
            .goldenGateSurface(cornerRadius: 16)

            HStack(spacing: 12) {
                Button {
                    startTest()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("Start Checkpoint Test")
                            .scaledFont(size: 15, weight: .bold, design: .rounded)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(PlayPalette.primaryColor(for: .sky))
                            .shadow(color: PlayPalette.lipColor(for: .sky), radius: 0, y: 3.5)
                    )
                    .silkyHover(cornerRadius: 14, glowColor: PlayPalette.primaryColor(for: .sky), hoverScale: 1.018)
                }
                .silkyTactile(pressedScale: 0.975)
            }
        }
    }

    private func ruleRow(icon: String, color: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                Text(detail)
                    .scaledFont(size: 12.5, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Active Question View

    private func activeQuestionView(_ question: PlayJumpTestQuestion) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            // Smooth linear progress bar
            GeometryReader { geo in
                let fraction = questions.isEmpty ? 0 : CGFloat(currentIndex) / CGFloat(questions.count)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(PlayPalette.primaryColor(for: .emerald))
                        .frame(width: max(12, geo.size.width * fraction))
                }
            }
            .frame(height: 8)

            // Source topic tag + Audio button
            HStack(spacing: 10) {
                Text(question.sourceTopicLabel.uppercased())
                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    .foregroundStyle(PlayPalette.readableSky(for: colorScheme))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(PlayPalette.readableSky(for: colorScheme).opacity(0.13)))

                Spacer()

                if let german = question.spokenGerman, !german.isEmpty {
                    FancyAudioOrbButton(text: german, languageId: activeLanguageId, showLabel: true, includeSlowButton: true)
                }
            }

            // Prompt
            Text(question.prompt)
                .scaledFont(size: 17.5, weight: .bold, design: .rounded)
                .fixedSize(horizontal: false, vertical: true)

            // Interactive body
            if question.kind == .wordOrder {
                wordOrderInteraction(question)
            } else {
                multipleChoiceInteraction(question)
            }

            // Feedback Banner
            if let isCorrect = answeredCorrectly {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(
                                isCorrect
                                ? PlayPalette.readableEmerald(for: colorScheme)
                                : PlayPalette.readableRose(for: colorScheme)
                            )
                        Text(isCorrect ? "Spot on!" : "Not quite — correct answer: \(question.correctOption)")
                            .scaledFont(size: 14, weight: .bold, design: .rounded)
                    }
                    Text(question.explanation)
                        .scaledFont(size: 13, weight: .regular, design: .rounded)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            (isCorrect ? PlayPalette.readableEmerald(for: colorScheme) : PlayPalette.readableRose(for: colorScheme))
                                .opacity(0.12)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    (isCorrect ? PlayPalette.readableEmerald(for: colorScheme) : PlayPalette.readableRose(for: colorScheme))
                                        .opacity(0.35),
                                    lineWidth: 1
                                )
                        )
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Action button
            HStack {
                Spacer()
                if answeredCorrectly == nil {
                    Button {
                        submitCurrentAnswer(for: question)
                    } label: {
                        Text("Check Answer")
                            .scaledFont(size: 14.5, weight: .bold, design: .rounded)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 11)
                            .background(
                                Capsule()
                                    .fill(canSubmit(question) ? PlayPalette.primaryColor(for: .emerald) : Color.secondary.opacity(0.35))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSubmit(question))
                } else {
                    Button {
                        advanceAfterFeedback()
                    } label: {
                        Text(shouldFinishNow ? "See Result" : "Next Question")
                            .scaledFont(size: 14.5, weight: .bold, design: .rounded)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 11)
                            .background(Capsule().fill(PlayPalette.primaryColor(for: .sky)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func multipleChoiceInteraction(_ question: PlayJumpTestQuestion) -> some View {
        VStack(spacing: 10) {
            ForEach(question.options, id: \.self) { option in
                let isSelected = selectedOption == option
                let isLocked = answeredCorrectly != nil
                let isRightOption = option == question.correctOption
                let accent = optionAccent(isSelected: isSelected, isLocked: isLocked, isRightOption: isRightOption)

                Button {
                    guard !isLocked else { return }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        selectedOption = option
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(accent ?? .secondary)
                        Text(option)
                            .scaledFont(size: 14.5, weight: isSelected ? .bold : .medium, design: .rounded)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill((accent ?? Color.primary).opacity(isSelected || (isLocked && isRightOption) ? 0.13 : 0.04))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(
                                        (accent ?? Color.primary).opacity(isSelected || (isLocked && isRightOption) ? 0.55 : 0.12),
                                        lineWidth: isSelected ? 1.5 : 1
                                    )
                            )
                    )
                    .silkyHover(
                        cornerRadius: 14,
                        glowColor: PlayPalette.readableSky(for: colorScheme),
                        hoverScale: 1.012,
                        isEnabled: !isLocked
                    )
                }
                .silkyTactile(pressedScale: 0.985)
            }
        }
    }

    private func optionAccent(isSelected: Bool, isLocked: Bool, isRightOption: Bool) -> Color? {
        if isLocked {
            if isRightOption { return PlayPalette.readableEmerald(for: colorScheme) }
            if isSelected { return PlayPalette.readableRose(for: colorScheme) }
            return nil
        }
        return isSelected ? PlayPalette.readableSky(for: colorScheme) : nil
    }

    private func wordOrderInteraction(_ question: PlayJumpTestQuestion) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Answer tray
            VStack(alignment: .leading, spacing: 8) {
                Text("YOUR GERMAN SENTENCE")
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)

                if builtTokens.isEmpty {
                    Text("Tap words below in the right order…")
                        .scaledFont(size: 13.5, weight: .regular, design: .rounded)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 10)
                } else {
                    FlowTokenGrid(tokens: builtTokens, tint: PlayPalette.readableSky(for: colorScheme)) { idx in
                        guard answeredCorrectly == nil else { return }
                        let removed = builtTokens.remove(at: idx)
                        remainingPool.append(removed)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                    )
            )

            // Word bank pool
            FlowTokenGrid(tokens: remainingPool, tint: nil) { idx in
                guard answeredCorrectly == nil else { return }
                let picked = remainingPool.remove(at: idx)
                builtTokens.append(picked)
            }
        }
    }

    // MARK: - Result Summary Card

    private func resultSummaryCard(didPass: Bool) -> some View {
        let total = max(1, questions.count)
        let pct = Int((Double(correctCount) / Double(total)) * 100)
        return VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill((didPass ? PlayPalette.readableEmerald(for: colorScheme) : PlayPalette.readableAmber(for: colorScheme)).opacity(0.16))
                    .frame(width: 78, height: 78)
                Image(systemName: didPass ? "lock.open.fill" : "arrow.counterclockwise.circle.fill")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(didPass ? PlayPalette.readableEmerald(for: colorScheme) : PlayPalette.readableAmber(for: colorScheme))
            }

            VStack(spacing: 6) {
                Text(didPass ? "Checkpoint Passed!" : "Almost There")
                    .scaledFont(size: 22, weight: .bold, design: .rounded)
                Text(
                    didPass
                    ? "You scored \(correctCount)/\(total) (\(pct)%) and unlocked \(target.title) (+\(unlockedXP) XP)."
                    : "You scored \(correctCount)/\(total) (\(pct)%). Review the earlier Guidebooks or try the checkpoint again!"
                )
                .scaledFont(size: 14, weight: .regular, design: .rounded)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            }

            HStack(spacing: 12) {
                if didPass {
                    Button {
                        onUnlocked(unlockedXP)
                        closeSheet()
                    } label: {
                        Text("Enter Unlocked Section")
                            .scaledFont(size: 15, weight: .bold, design: .rounded)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 26)
                            .padding(.vertical, 12)
                            .background(
                                Capsule()
                                    .fill(PlayPalette.primaryColor(for: .emerald))
                                    .shadow(color: PlayPalette.lipColor(for: .emerald), radius: 0, y: 3)
                            )
                    }
                    .buttonStyle(.plain)
                } else {
                    Button("Back to Path") {
                        closeSheet()
                    }
                    .buttonStyle(.bordered)

                    Button {
                        startTest()
                    } label: {
                        Text("Try Again")
                            .scaledFont(size: 14.5, weight: .bold, design: .rounded)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(PlayPalette.primaryColor(for: .sky)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    // MARK: - Test Engine Helpers

    private func startTest() {
        questions = PlayJumpTestGenerator.questions(for: target)
        currentIndex = 0
        correctCount = 0
        mistakes = 0
        answeredCorrectly = nil
        selectedOption = nil
        unlockedXP = 0
        loadQuestionState(index: 0)
        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
            phase = .active
        }
    }

    private func loadQuestionState(index: Int) {
        selectedOption = nil
        answeredCorrectly = nil
        builtTokens = []
        if questions.indices.contains(index) {
            let q = questions[index]
            remainingPool = q.kind == .wordOrder ? q.options : []
        } else {
            remainingPool = []
        }
    }

    private func canSubmit(_ question: PlayJumpTestQuestion) -> Bool {
        if question.kind == .wordOrder {
            return !builtTokens.isEmpty
        }
        return selectedOption != nil
    }

    private func submitCurrentAnswer(for question: PlayJumpTestQuestion) {
        let isCorrect: Bool
        if question.kind == .wordOrder {
            isCorrect = builtTokens == question.targetTokens
        } else {
            isCorrect = selectedOption == question.correctOption
        }

        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            answeredCorrectly = isCorrect
            if isCorrect {
                correctCount += 1
            } else {
                mistakes += 1
            }
        }
        PlaySoundFXEngine.shared.play(isCorrect ? .correct : .wrong, enabled: store.playProfile.soundEffectsEnabled)
    }

    private var shouldFinishNow: Bool {
        mistakes > target.maxMistakesAllowed || currentIndex + 1 >= questions.count
    }

    private func advanceAfterFeedback() {
        if mistakes > target.maxMistakesAllowed {
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
            withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                phase = .failed
            }
            return
        }

        if currentIndex + 1 < questions.count {
            currentIndex += 1
            loadQuestionState(index: currentIndex)
            return
        }

        // End of test: evaluate pass threshold
        let ratio = Double(correctCount) / Double(max(1, questions.count))
        if ratio >= target.passingScoreRatio {
            switch target {
            case .level(let level):
                unlockedXP = store.unlockPlayLevelViaPlacement(level)
            case .topic(let topic):
                unlockedXP = store.unlockPlayTopicViaJumpTest(topic)
            }
            PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
            withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                phase = .passed
            }
        } else {
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
            withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                phase = .failed
            }
        }
    }
}

// MARK: - Lightweight Wrapping Token Grid

private struct FlowTokenGrid: View {
    let tokens: [String]
    let tint: Color?
    let onTap: (Int) -> Void

    private let columns = [GridItem(.adaptive(minimum: 82), spacing: 8)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { idx, word in
                Button {
                    onTap(idx)
                } label: {
                    Text(word)
                        .scaledFont(size: 13.5, weight: .semibold, design: .rounded)
                        .foregroundStyle(tint ?? .primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill((tint ?? Color.primary).opacity(tint != nil ? 0.14 : 0.07))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder((tint ?? Color.primary).opacity(0.22), lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}
