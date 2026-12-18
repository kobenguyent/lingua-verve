import SwiftUI
import LinguaVerveCore
#if os(macOS)
import AppKit
#endif

/// Keyboard shortcut actions resolved for the active card inside `PlayLessonSessionView`.
public enum PlaySessionKeyboardAction: Equatable {
    case ignored
    case replayAudio(String)
    case advanceToNextCard
}

/// Pure, testable keyboard routing policy for PlayPath lesson sessions.
/// Guarantees that typing cards and focused text inputs never have Spacebar, Return,
/// Delete, or character keys hijacked by audio/navigation shortcuts.
public enum PlaySessionKeyboardPolicy {
    public static func resolve(
        key: KeyEquivalent,
        modifiers: EventModifiers = [],
        card: PlayActivityCard?,
        sessionFinished: Bool,
        cardSolvedCorrectly: Bool?,
        isTextInputFocused: Bool
    ) -> PlaySessionKeyboardAction {
        guard !isTextInputFocused, modifiers.isEmpty, !sessionFinished, let card else {
            return .ignored
        }

        if case .activeTypeIt = card, cardSolvedCorrectly == nil {
            return .ignored
        }

        if key == .space {
            switch card {
            case .listenPickMeaning(_, let ex):
                let spoken = ex.spokenTarget.trimmingCharacters(in: .whitespacesAndNewlines)
                return spoken.isEmpty ? .ignored : .replayAudio(spoken)
            case .audioCloze(_, let ex):
                let spoken = ex.spokenGerman.trimmingCharacters(in: .whitespacesAndNewlines)
                return spoken.isEmpty ? .ignored : .replayAudio(spoken)
            default:
                return .ignored
            }
        }

        if key == .return, cardSolvedCorrectly != nil {
            return .advanceToNextCard
        }

        return .ignored
    }
}

/// 5-Card Multi-Activity Lesson Session Runner (SLA Interleaving + Scaffolding + Mistake Review Queue).
/// Powers `.audioCloze`, `.sentenceBuilder`, and `.vocabBlitz` nodes across 1/3 Learn -> 2/3 Practice -> 3/3 Master.
public struct PlayLessonSessionView: View {
    @Bindable var store: CurriculumStore
    public let topic: PlayTopicUnit
    public let lesson: PlayLessonNode
    public let deck: PlayLessonSessionDeck
    public let accentColor: Color
    public var onProgressChanged: (Double) -> Void
    public var onSessionCompleted: (Int) -> Void
    public var onAdvanceSubStep: (Int) -> Void
    public var onClose: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    private let audio = NativeAudioEngine.shared

    // Session flow state
    @State private var activeDeck: PlayLessonSessionDeck? = nil
    @State private var activeQueue: [PlayActivityCard] = []
    @State private var currentIndex: Int = 0
    @State private var mistakeQueue: [PlayActivityCard] = []
    @State private var isReviewingMistakes: Bool = false
    @State private var sessionFinished: Bool = false
    @State private var resumedFromCheckpoint: Bool = false

    // Stats & Combo
    @State private var firstTryCorrectCount: Int = 0
    @State private var firstTryAttemptedIds: Set<String> = []
    @State private var currentCombo: Int = 0
    @State private var bestCombo: Int = 0
    @State private var earnedXP: Int = 0

    // Per-card feedback state
    @State private var cardSolvedCorrectly: Bool? = nil
    @State private var cardFeedbackText: String? = nil

    // Card 1: Listen & Pick Meaning
    @State private var pickedMeaningOption: String? = nil

    // Card 2: Audio Cloze
    @State private var clozeSlots: [String?] = []

    // Card 3: Spot the Trap
    @State private var selectedTrapSentence: String? = nil

    // Card 4: Sentence Builder
    @State private var builderSelected: [String] = []
    @State private var builderBank: [String] = []

    // Card 5: Vocab Match (Text & Audio-Only)
    @State private var matchLeft: [MatchBlitzPair] = []
    @State private var matchRight: [MatchBlitzPair] = []
    @State private var matchedIds: Set<String> = []
    @State private var selectedLeftId: String? = nil
    @State private var selectedRightId: String? = nil
    @State private var matchWrongPair: Bool = false
    @State private var matchHadError: Bool = false

    // Card 6: Active Type-It
    @State private var typedAnswer: String = ""
    @State private var showTypeHint: Bool = false
    @FocusState private var isTypeFieldFocused: Bool

    public init(
        store: CurriculumStore,
        topic: PlayTopicUnit,
        lesson: PlayLessonNode,
        deck: PlayLessonSessionDeck,
        accentColor: Color,
        onProgressChanged: @escaping (Double) -> Void,
        onSessionCompleted: @escaping (Int) -> Void,
        onAdvanceSubStep: @escaping (Int) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.store = store
        self.topic = topic
        self.lesson = lesson
        self.deck = deck
        self.accentColor = accentColor
        self.onProgressChanged = onProgressChanged
        self.onSessionCompleted = onSessionCompleted
        self.onAdvanceSubStep = onAdvanceSubStep
        self.onClose = onClose
    }

    private var resolvedDeck: PlayLessonSessionDeck {
        activeDeck ?? deck
    }

    private var hasMidSessionProgress: Bool {
        !sessionFinished && (
            currentIndex > 0 ||
            isReviewingMistakes ||
            !firstTryAttemptedIds.isEmpty ||
            !mistakeQueue.isEmpty ||
            cardSolvedCorrectly != nil
        )
    }

    private var currentCard: PlayActivityCard? {
        guard activeQueue.indices.contains(currentIndex) else { return nil }
        return activeQueue[currentIndex]
    }

    private var isTypingCardOpen: Bool {
        if case .activeTypeIt = currentCard, cardSolvedCorrectly == nil {
            return true
        }
        return false
    }

    private var isAnyTextInputActive: Bool {
        if isTypeFieldFocused { return true }
        #if os(macOS)
        if let responder = NSApp?.keyWindow?.firstResponder, responder is NSTextView {
            return true
        }
        #endif
        return false
    }

    private var emerald: Color { PlayPalette.readableEmerald(for: colorScheme) }
    private var rose: Color { PlayPalette.readableRose(for: colorScheme) }
    private var amber: Color { PlayPalette.readableAmber(for: colorScheme) }
    private var sky: Color { PlayPalette.readableSky(for: colorScheme) }

    public var body: some View {
        VStack(spacing: 18) {
            if sessionFinished {
                sessionSummaryView
            } else if let card = currentCard {
                sessionStatusHeader(for: card)
                cardStageView(for: card)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 22)
        .focusable(!isTypingCardOpen && !sessionFinished)
        .focusEffectDisabled()
        .onKeyPress(phases: .down) { press in
            store.recordLearningInteraction()
            return handleKeyboardShortcut(press)
        }
        .onAppear {
            loadOrResumeSession()
        }
        .onChange(of: deck.id) { _, _ in
            let currentStep = activeDeck?.subStep ?? deck.subStep
            if deck.subStep != currentStep {
                persistMidSessionCheckpoint(advancingPastSolvedCard: cardSolvedCorrectly != nil)
                loadOrResumeSession()
            } else if !hasMidSessionProgress || store.playSessionCheckpoint(lessonId: lesson.id, subStep: deck.subStep) == nil {
                resetSession(clearSavedCheckpoint: false)
            }
        }
        .onDisappear {
            if !sessionFinished {
                persistMidSessionCheckpoint(advancingPastSolvedCard: cardSolvedCorrectly != nil)
            }
        }
    }

    private func handleKeyboardShortcut(_ press: KeyPress) -> KeyPress.Result {
        let action = PlaySessionKeyboardPolicy.resolve(
            key: press.key,
            modifiers: press.modifiers,
            card: currentCard,
            sessionFinished: sessionFinished,
            cardSolvedCorrectly: cardSolvedCorrectly,
            isTextInputFocused: isAnyTextInputActive
        )
        switch action {
        case .ignored:
            return .ignored
        case .replayAudio(let text):
            audio.speak(text, languageId: topic.languageId, slow: false)
            return .handled
        case .advanceToNextCard:
            advanceToNextCard()
            return .handled
        }
    }

    // MARK: - Top Session Status Bar (Segmented Progress + Combo + Activity Pill)

    private func sessionStatusHeader(for card: PlayActivityCard) -> some View {
        let isDark = colorScheme == .dark
        let total = max(1, activeQueue.count)

        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                if isReviewingMistakes {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("MISTAKE REVIEW · \(currentIndex + 1)/\(total)")
                            .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    }
                    .foregroundStyle(amber)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(amber.opacity(isDark ? 0.16 : 0.12)))
                } else {
                    HStack(spacing: 5) {
                        Image(systemName: card.iconName)
                            .font(.system(size: 10.5, weight: .bold))
                        Text("\(card.badgeLabel.uppercased()) · \(currentIndex + 1)/\(total)")
                            .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    }
                    .foregroundStyle(accentColor)
                }

                Spacer()

                if currentCombo >= 2 {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("\(currentCombo) in a row")
                            .scaledFont(size: 11.5, weight: .bold, design: .rounded)
                    }
                    .foregroundStyle(amber)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(amber.opacity(isDark ? 0.16 : 0.12)))
                    .transition(.scale.combined(with: .opacity))
                }

                if resumedFromCheckpoint {
                    HStack(spacing: 5) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 10, weight: .bold))
                        Text("Resumed")
                            .scaledFont(size: 10.5, weight: .bold, design: .rounded)
                        Button("Restart") {
                            resetSession(clearSavedCheckpoint: true)
                        }
                        .buttonStyle(.plain)
                        .scaledFont(size: 10.5, weight: .bold, design: .rounded)
                        .underline()
                    }
                    .foregroundStyle(emerald)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(emerald.opacity(isDark ? 0.16 : 0.11)))
                }

                Text("\(resolvedDeck.cefrLevel.rawValue) · \(resolvedDeck.sourceLabel)")
                    .scaledFont(size: 11, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 6) {
                ForEach(0..<total, id: \.self) { idx in
                    Capsule()
                        .fill(
                            idx < currentIndex
                                ? emerald
                                : (idx == currentIndex ? (isReviewingMistakes ? amber : accentColor) : Color.primary.opacity(isDark ? 0.12 : 0.10))
                        )
                        .frame(height: 5)
                }
            }
        }
    }

    // MARK: - Card Dispatcher

    @ViewBuilder
    private func cardStageView(for card: PlayActivityCard) -> some View {
        switch card {
        case .listenPickMeaning(_, let exercise):
            listenPickMeaningView(exercise)
        case .audioCloze(_, let exercise):
            audioClozeView(exercise)
        case .spotTheTrap(_, let exercise):
            spotTheTrapView(exercise)
        case .sentenceBuilder(_, let exercise, let showGlosses):
            sentenceBuilderView(exercise, showGlosses: showGlosses)
        case .vocabMatch(_, let pairs, let audioOnlyLeft):
            vocabMatchView(pairs: pairs, audioOnlyLeft: audioOnlyLeft)
        case .activeTypeIt(_, let exercise):
            activeTypeItView(exercise)
        }
    }

    // MARK: - 1. Listen & Pick Meaning (Pure Ear Comprehension)

    private func listenPickMeaningView(_ ex: ListenPickMeaningExercise) -> some View {
        let isDark = colorScheme == .dark
        let langName = LearningLanguage.from(topic.languageId).name

        return VStack(spacing: 16) {
            Text("Listen carefully and pick the accurate English meaning")
                .scaledFont(size: 14, weight: .semibold, design: .rounded)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                audioTriggerButton(text: ex.spokenTarget, slow: false, label: "Play \(langName) Audio")
                audioTriggerButton(text: ex.spokenTarget, slow: true, label: "0.75× Slow")
            }

            if cardSolvedCorrectly != nil {
                VStack(spacing: 4) {
                    Text(ex.spokenTarget)
                        .scaledFont(size: 17, weight: .bold, design: .rounded)
                        .foregroundStyle(.primary)
                    if !ex.grammarNote.isEmpty {
                        Text(ex.grammarNote)
                            .scaledFont(size: 12.5, weight: .medium, design: .rounded)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.primary.opacity(isDark ? 0.05 : 0.04))
                )
            }

            VStack(spacing: 10) {
                ForEach(ex.options, id: \.self) { option in
                    let isSelected = pickedMeaningOption == option
                    let isCorrectOption = option == ex.correctMeaning
                    let borderColor: Color = {
                        guard cardSolvedCorrectly != nil else {
                            return isSelected ? accentColor : Color.primary.opacity(0.12)
                        }
                        if isCorrectOption { return emerald }
                        if isSelected { return rose }
                        return Color.primary.opacity(0.08)
                    }()

                    Button {
                        guard cardSolvedCorrectly == nil else { return }
                        pickedMeaningOption = option
                        let correct = (option == ex.correctMeaning)
                        recordCardOutcome(
                            isCorrect: correct,
                            feedback: correct ? "Sharp ear! You caught the full meaning." : "Correct meaning: \"\(ex.correctMeaning)\""
                        )
                    } label: {
                        HStack(spacing: 12) {
                            Text(option)
                                .scaledFont(size: 15, weight: .semibold, design: .rounded)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            if cardSolvedCorrectly != nil && isCorrectOption {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(emerald)
                            } else if cardSolvedCorrectly != nil && isSelected && !isCorrectOption {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(rose)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.primary.opacity(isDark ? 0.045 : 0.035))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(borderColor, lineWidth: isSelected || (cardSolvedCorrectly != nil && isCorrectOption) ? 1.8 : 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            cardActionFooter(canCheck: false, onCheck: {})
        }
    }

    // MARK: - 2. Audio Cloze (Listen & Catch Key Words)

    private func audioClozeView(_ ex: AudioClozeExercise) -> some View {
        let isDark = colorScheme == .dark
        let allFilled = !clozeSlots.isEmpty && clozeSlots.allSatisfy { $0 != nil }

        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                audioTriggerButton(text: ex.spokenGerman, slow: false, label: "Listen")
                audioTriggerButton(text: ex.spokenGerman, slow: true, label: "0.75×")
                Spacer()
                Text("Tap the missing word(s)")
                    .scaledFont(size: 12.5, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(Array(ex.tokens.enumerated()), id: \.offset) { idx, tok in
                        if let word = tok {
                            Text(word)
                                .scaledFont(size: 18, weight: .semibold, design: .rounded)
                                .foregroundStyle(.primary)
                                .padding(.vertical, 4)
                        } else {
                            let blankPos = ex.tokens.prefix(idx).filter { $0 == nil }.count
                            let filled = clozeSlots.indices.contains(blankPos) ? clozeSlots[blankPos] : nil
                            Button {
                                guard cardSolvedCorrectly == nil, clozeSlots.indices.contains(blankPos) else { return }
                                clozeSlots[blankPos] = nil
                            } label: {
                                Text(filled ?? "______")
                                    .scaledFont(size: 17, weight: .bold, design: .rounded)
                                    .foregroundStyle(filled == nil ? accentColor : .white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(filled == nil ? accentColor.opacity(0.14) : accentColor)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Text(ex.translation)
                    .scaledFont(size: 13.5, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.primary.opacity(isDark ? 0.04 : 0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                    )
            )

            FlowLayout(spacing: 10, lineSpacing: 8) {
                ForEach(ex.options, id: \.self) { opt in
                    let used = clozeSlots.contains(opt)
                    Button {
                        guard cardSolvedCorrectly == nil, !used else { return }
                        if let openIdx = clozeSlots.firstIndex(where: { $0 == nil }) {
                            clozeSlots[openIdx] = opt
                        }
                    } label: {
                        Text(opt)
                            .scaledFont(size: 15, weight: .semibold, design: .rounded)
                            .foregroundStyle(used ? .secondary : .primary)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 9)
                            .background(
                                Capsule()
                                    .fill(Color.primary.opacity(used ? 0.03 : (isDark ? 0.09 : 0.06)))
                                    .overlay(Capsule().strokeBorder(Color.primary.opacity(used ? 0.05 : 0.14), lineWidth: 1))
                            )
                    }
                    .buttonStyle(.plain)
                    .opacity(used ? 0.42 : 1.0)
                }
            }

            cardActionFooter(canCheck: allFilled) {
                let picked = clozeSlots.compactMap { $0 }
                let expected = ex.answers.map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) }
                let actual = picked.map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) }
                let correct = (actual == expected)
                audio.speak(ex.spokenGerman, languageId: topic.languageId, slow: false)
                recordCardOutcome(
                    isCorrect: correct,
                    feedback: correct ? "Exact match!" : "Expected: \(ex.spokenGerman)"
                )
            }
        }
    }

    // MARK: - 3. Spot the Trap (Contrastive Grammar + Diff)

    private func spotTheTrapView(_ ex: SpotTheTrapExercise) -> some View {
        let isDark = colorScheme == .dark
        let swapOrder = (ex.naturalSentence.count % 2 == 1)
        let choices = swapOrder ? [ex.trapSentence, ex.naturalSentence] : [ex.naturalSentence, ex.trapSentence]

        return VStack(alignment: .leading, spacing: 14) {
            Text(ex.prompt)
                .scaledFont(size: 15.5, weight: .bold, design: .rounded)
                .foregroundStyle(.primary)

            VStack(spacing: 10) {
                ForEach(choices, id: \.self) { sentence in
                    let isSelected = selectedTrapSentence == sentence
                    let isNatural = sentence == ex.naturalSentence
                    let borderColor: Color = {
                        guard cardSolvedCorrectly != nil else {
                            return isSelected ? accentColor : Color.primary.opacity(0.12)
                        }
                        if isNatural { return emerald }
                        if isSelected { return rose }
                        return Color.primary.opacity(0.08)
                    }()

                    Button {
                        guard cardSolvedCorrectly == nil else { return }
                        selectedTrapSentence = sentence
                        let correct = isNatural
                        audio.speak(ex.naturalSentence, languageId: topic.languageId, slow: false)
                        recordCardOutcome(isCorrect: correct, feedback: ex.explanation)
                    } label: {
                        HStack(spacing: 12) {
                            Text(sentence)
                                .scaledFont(size: 15.5, weight: .semibold, design: .rounded)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            if cardSolvedCorrectly != nil && isNatural {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(emerald)
                            } else if cardSolvedCorrectly != nil && isSelected && !isNatural {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(rose)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.primary.opacity(isDark ? 0.045 : 0.035))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(borderColor, lineWidth: isSelected || (cardSolvedCorrectly != nil && isNatural) ? 1.8 : 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            if cardSolvedCorrectly != nil {
                CorrectionDiffView(original: ex.trapSentence, corrected: ex.naturalSentence)
            }

            cardActionFooter(canCheck: false, onCheck: {})
        }
    }

    // MARK: - 4. Sentence Builder (Word-Bank Assembly + Optional Glosses)

    private func sentenceBuilderView(_ ex: SentenceBuilderExercise, showGlosses: Bool) -> some View {
        let isDark = colorScheme == .dark
        let langName = LearningLanguage.from(topic.languageId).name

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Translate into \(langName)")
                    .scaledFont(size: 12, weight: .bold, design: .monospaced)
                    .foregroundStyle(accentColor)
                Text("“\(ex.promptEnglish)”")
                    .scaledFont(size: 18, weight: .bold, design: .rounded)
                    .foregroundStyle(.primary)
                if showGlosses && !ex.grammarTip.isEmpty {
                    Text("Tip: \(ex.grammarTip)")
                        .scaledFont(size: 12.5, weight: .medium, design: .rounded)
                        .foregroundStyle(.secondary)
                }
            }

            // Answer assembly zone
            VStack(alignment: .leading, spacing: 8) {
                if builderSelected.isEmpty {
                    Text("Tap tiles below to assemble the \(langName) sentence...")
                        .scaledFont(size: 13.5, weight: .medium, design: .rounded)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                } else {
                    FlowLayout(spacing: 8, lineSpacing: 8) {
                        ForEach(Array(builderSelected.enumerated()), id: \.offset) { idx, tok in
                            Button {
                                guard cardSolvedCorrectly == nil else { return }
                                builderSelected.remove(at: idx)
                            } label: {
                                Text(tok)
                                    .scaledFont(size: 15, weight: .semibold, design: .rounded)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 8)
                                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(accentColor))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.primary.opacity(isDark ? 0.04 : 0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    )
            )

            // Word Bank
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(Array(builderBank.enumerated()), id: \.offset) { _, tok in
                    let usedCount = builderSelected.filter { $0 == tok }.count
                    let totalCount = builderBank.filter { $0 == tok }.count
                    let isDepleted = usedCount >= totalCount
                    let gloss = showGlosses ? ex.wordGlosses[tok] : nil

                    Button {
                        guard cardSolvedCorrectly == nil, !isDepleted else { return }
                        builderSelected.append(tok)
                        audio.speak(tok, languageId: topic.languageId, slow: false)
                    } label: {
                        VStack(spacing: 2) {
                            Text(tok)
                                .scaledFont(size: 14.5, weight: .semibold, design: .rounded)
                                .foregroundStyle(isDepleted ? .secondary : .primary)
                            if let gloss, !gloss.isEmpty {
                                Text(gloss)
                                    .scaledFont(size: 10.5, weight: .regular, design: .rounded)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(Color.primary.opacity(isDepleted ? 0.025 : (isDark ? 0.085 : 0.06)))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(isDepleted ? 0.04 : 0.14), lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .opacity(isDepleted ? 0.35 : 1.0)
                }
            }

            if cardSolvedCorrectly == false {
                CorrectionDiffView(
                    original: PlayTextTokenizer.join(builderSelected, languageId: topic.languageId),
                    corrected: ex.spokenGerman
                )
            }

            cardActionFooter(canCheck: !builderSelected.isEmpty) {
                let userJoined = PlayTextTokenizer.join(builderSelected, languageId: topic.languageId)
                let normUser = ActiveTypeItExercise.normalize(userJoined, languageId: topic.languageId)
                let normTarget = ActiveTypeItExercise.normalize(ex.spokenGerman, languageId: topic.languageId)
                let correct = (normUser == normTarget)
                audio.speak(ex.spokenGerman, languageId: topic.languageId, slow: false)
                recordCardOutcome(
                    isCorrect: correct,
                    feedback: correct ? "Clean word order! \(ex.grammarTip)" : "Target: \(ex.spokenGerman)"
                )
            }
        }
    }

    // MARK: - 5. Vocab Match (Text or Audio-Only Ear Match)

    private func vocabMatchView(pairs: [MatchBlitzPair], audioOnlyLeft: Bool) -> some View {
        let isDark = colorScheme == .dark
        let langName = LearningLanguage.from(topic.languageId).name

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(audioOnlyLeft ? "Tap a speaker clip on the left, then its English meaning" : "Match each \(langName) phrase with its English meaning")
                    .scaledFont(size: 14, weight: .semibold, design: .rounded)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(matchedIds.count)/\(pairs.count) matched")
                    .scaledFont(size: 12, weight: .bold, design: .monospaced)
                    .foregroundStyle(emerald)
            }

            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 9) {
                    ForEach(matchLeft) { pair in
                        let isMatched = matchedIds.contains(pair.id)
                        let isSelected = selectedLeftId == pair.id
                        Button {
                            guard !isMatched else { return }
                            selectedLeftId = pair.id
                            audio.speak(pair.german, languageId: topic.languageId, slow: false)
                            evaluateMatchSelection(totalCount: pairs.count)
                        } label: {
                            HStack(spacing: 8) {
                                if audioOnlyLeft && !isMatched {
                                    Image(systemName: "speaker.wave.2.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(isSelected ? .white : sky)
                                    Text("Listen")
                                        .scaledFont(size: 14, weight: .semibold, design: .rounded)
                                        .foregroundStyle(isSelected ? .white : .primary)
                                } else {
                                    Text(pair.german)
                                        .scaledFont(size: 14.5, weight: .semibold, design: .rounded)
                                        .foregroundStyle(isMatched ? emerald : (isSelected ? .white : .primary))
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(
                                        isMatched
                                            ? emerald.opacity(0.12)
                                            : (isSelected ? accentColor : Color.primary.opacity(isDark ? 0.06 : 0.04))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(
                                                isMatched ? emerald.opacity(0.45) : (isSelected ? accentColor : Color.primary.opacity(0.12)),
                                                lineWidth: 1
                                            )
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .opacity(isMatched ? 0.65 : 1.0)
                    }
                }

                VStack(spacing: 9) {
                    ForEach(matchRight) { pair in
                        let isMatched = matchedIds.contains(pair.id)
                        let isSelected = selectedRightId == pair.id
                        Button {
                            guard !isMatched else { return }
                            selectedRightId = pair.id
                            evaluateMatchSelection(totalCount: pairs.count)
                        } label: {
                            Text(pair.english)
                                .scaledFont(size: 14.5, weight: .medium, design: .rounded)
                                .foregroundStyle(isMatched ? emerald : (isSelected ? .white : .primary))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .padding(.horizontal, 12)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(
                                            isMatched
                                                ? emerald.opacity(0.12)
                                                : (isSelected ? accentColor : Color.primary.opacity(isDark ? 0.06 : 0.04))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .strokeBorder(
                                                    isMatched ? emerald.opacity(0.45) : (isSelected ? accentColor : Color.primary.opacity(0.12)),
                                                    lineWidth: 1
                                                )
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .opacity(isMatched ? 0.65 : 1.0)
                    }
                }
            }

            if matchWrongPair {
                Text("Not a match — listen closely and try again.")
                    .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                    .foregroundStyle(rose)
            }

            cardActionFooter(canCheck: false, onCheck: {})
        }
    }

    // MARK: - 6. Active Type-It (Production from Memory)

    private func activeTypeItView(_ ex: ActiveTypeItExercise) -> some View {
        let isDark = colorScheme == .dark
        let langName = LearningLanguage.from(topic.languageId).name

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("TYPE IN \(langName.uppercased()) FROM MEMORY")
                    .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(accentColor)
                Text("“\(ex.promptEnglish)”")
                    .scaledFont(size: 18, weight: .bold, design: .rounded)
                    .foregroundStyle(.primary)
            }

            if let hint = ex.hintPrefix, !hint.isEmpty, cardSolvedCorrectly == nil {
                Button {
                    showTypeHint = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "lightbulb.fill").font(.system(size: 11))
                        Text(showTypeHint ? "Starts with: \"\(hint)...\"" : "Show first-word hint")
                            .scaledFont(size: 12, weight: .semibold, design: .rounded)
                    }
                    .foregroundStyle(amber)
                }
                .buttonStyle(.plain)
            }

            TextField("Type the \(langName) sentence here...", text: $typedAnswer)
                .textFieldStyle(.plain)
                .scaledFont(size: 16, weight: .medium, design: .rounded)
                .focused($isTypeFieldFocused)
                .disabled(cardSolvedCorrectly != nil)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.primary.opacity(isDark ? 0.06 : 0.04))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    cardSolvedCorrectly == true ? emerald : (cardSolvedCorrectly == false ? rose : accentColor.opacity(0.45)),
                                    lineWidth: 1.5
                                )
                        )
                )
                .onSubmit {
                    guard cardSolvedCorrectly == nil, !typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                    checkTypedAnswer(ex)
                }

            if cardSolvedCorrectly == false {
                CorrectionDiffView(original: typedAnswer, corrected: ex.expectedTarget)
            }

            cardActionFooter(canCheck: !typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                checkTypedAnswer(ex)
            }
        }
    }

    private func checkTypedAnswer(_ ex: ActiveTypeItExercise) {
        isTypeFieldFocused = false
        let correct = ex.matches(userInput: typedAnswer, languageId: topic.languageId)
        audio.speak(ex.expectedTarget, languageId: topic.languageId, slow: false)
        recordCardOutcome(
            isCorrect: correct,
            feedback: correct ? "Outstanding active recall! \(ex.grammarTip)" : "Target sentence: \(ex.expectedTarget)"
        )
    }

    // MARK: - Shared Audio Button & Card Action Footer

    private func audioTriggerButton(text: String, slow: Bool, label: String) -> some View {
        let isDark = colorScheme == .dark
        return Button {
            audio.speak(text, languageId: topic.languageId, slow: slow)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: slow ? "tortoise.fill" : "waveform")
                    .font(.system(size: 12.5, weight: .bold))
                Text(label)
                    .scaledFont(size: 13, weight: .semibold, design: .rounded)
            }
            .foregroundStyle(slow ? .secondary : sky)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(slow ? Color.primary.opacity(isDark ? 0.07 : 0.05) : sky.opacity(isDark ? 0.16 : 0.12))
            )
        }
        .buttonStyle(.plain)
    }

    private func cardActionFooter(canCheck: Bool, onCheck: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            if let solved = cardSolvedCorrectly, let fb = cardFeedbackText {
                HStack(spacing: 8) {
                    Image(systemName: solved ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(solved ? emerald : rose)
                    Text(fb)
                        .scaledFont(size: 13, weight: .semibold, design: .rounded)
                        .foregroundStyle(solved ? emerald : rose)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            if cardSolvedCorrectly != nil {
                Button {
                    advanceToNextCard()
                } label: {
                    HStack(spacing: 6) {
                        Text(currentIndex + 1 < activeQueue.count ? "Next Card" : (mistakeQueue.isEmpty ? "Finish Session" : "Review Mistakes"))
                        Image(systemName: "arrow.right")
                    }
                    .scaledFont(size: 14, weight: .bold, design: .rounded)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(cardSolvedCorrectly == true ? emerald : accentColor))
                }
                .buttonStyle(.plain)
            } else if canCheck {
                Button {
                    onCheck()
                } label: {
                    Text("Check")
                        .scaledFont(size: 14, weight: .bold, design: .rounded)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(accentColor))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 4)
    }

    // MARK: - Session Summary Card

    private var sessionSummaryView: some View {
        let totalInitial = max(1, deck.cards.count)
        let accuracy = Int((Double(firstTryCorrectCount) / Double(totalInitial)) * 100.0)
        let tier = PlaySubLessonTier(rawValue: deck.subStep) ?? .core

        return VStack(spacing: 18) {
            Image(systemName: deck.subStep >= 3 ? "crown.fill" : "checkmark.seal.fill")
                .font(.system(size: 38, weight: .bold))
                .foregroundStyle(deck.subStep >= 3 ? amber : emerald)

            VStack(spacing: 4) {
                Text("\(tier.shortLabel) Complete!")
                    .scaledFont(size: 22, weight: .bold, design: .rounded)
                Text("You practiced \(deck.cards.count) interleaved activities for \(topic.title).")
                    .scaledFont(size: 13.5, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 12) {
                summaryMetricPill(title: "ACCURACY", value: "\(accuracy)%", tint: accuracy >= 80 ? emerald : amber)
                summaryMetricPill(title: "BEST STREAK", value: "\(bestCombo)", tint: sky)
                summaryMetricPill(title: "XP EARNED", value: "+\(earnedXP)", tint: amber)
            }

            HStack(spacing: 12) {
                if deck.subStep < 3 {
                    let nextStep = deck.subStep + 1
                    let nextTitle = nextStep == 2 ? "Continue to 2/3 Practice" : "Continue to 3/3 Master"
                    Button {
                        onAdvanceSubStep(nextStep)
                    } label: {
                        HStack(spacing: 6) {
                            Text(nextTitle)
                            Image(systemName: "arrow.right")
                        }
                        .scaledFont(size: 14, weight: .bold, design: .rounded)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(emerald))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        onClose()
                    } label: {
                        Text("Done · Back to Play Path")
                            .scaledFont(size: 14, weight: .bold, design: .rounded)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 11)
                            .background(Capsule().fill(amber))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
    }

    private func summaryMetricPill(title: String, value: String, tint: Color) -> some View {
        let isDark = colorScheme == .dark
        return VStack(spacing: 4) {
            Text(title)
                .scaledFont(size: 10, weight: .bold, design: .monospaced)
                .foregroundStyle(.secondary)
            Text(value)
                .scaledFont(size: 18, weight: .bold, design: .rounded)
                .foregroundStyle(tint)
        }
        .frame(minWidth: 100)
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(isDark ? 0.05 : 0.035))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(tint.opacity(0.28), lineWidth: 1))
        )
    }

    // MARK: - State Machine & Checkpoint Persistence Helpers

    private func loadOrResumeSession() {
        if let checkpoint = store.playSessionCheckpoint(lessonId: lesson.id, subStep: deck.subStep),
           !checkpoint.activeQueue.isEmpty {
            activeDeck = checkpoint.deck
            activeQueue = checkpoint.activeQueue
            currentIndex = min(max(0, checkpoint.currentIndex), checkpoint.activeQueue.count - 1)
            mistakeQueue = checkpoint.mistakeQueue
            isReviewingMistakes = checkpoint.isReviewingMistakes
            sessionFinished = false
            firstTryCorrectCount = checkpoint.firstTryCorrectCount
            firstTryAttemptedIds = Set(checkpoint.firstTryAttemptedIds)
            currentCombo = checkpoint.currentCombo
            bestCombo = checkpoint.bestCombo
            earnedXP = 0
            resumedFromCheckpoint = true
            prepareCurrentCard()
            updateTopProgress()
            return
        }
        resetSession(clearSavedCheckpoint: false)
    }

    private func resetSession(clearSavedCheckpoint: Bool = false) {
        if clearSavedCheckpoint {
            store.clearPlaySessionCheckpoint(lessonId: lesson.id, subStep: deck.subStep)
        }
        activeDeck = deck
        activeQueue = deck.cards
        currentIndex = 0
        mistakeQueue = []
        isReviewingMistakes = false
        sessionFinished = false
        resumedFromCheckpoint = false
        firstTryCorrectCount = 0
        firstTryAttemptedIds = []
        currentCombo = 0
        bestCombo = 0
        earnedXP = 0
        prepareCurrentCard()
        updateTopProgress()
    }

    private func persistMidSessionCheckpoint(advancingPastSolvedCard: Bool) {
        guard !sessionFinished, !activeQueue.isEmpty else { return }

        var savedQueue = activeQueue
        var savedIndex = currentIndex
        var savedMistakes = mistakeQueue
        var savedReviewing = isReviewingMistakes

        if advancingPastSolvedCard {
            if savedIndex + 1 < savedQueue.count {
                savedIndex += 1
            } else if !savedMistakes.isEmpty {
                savedQueue = savedMistakes
                savedMistakes = []
                savedIndex = 0
                savedReviewing = true
            }
        }

        let checkpoint = PlaySessionCheckpoint(
            lessonId: lesson.id,
            subStep: resolvedDeck.subStep,
            deck: resolvedDeck,
            activeQueue: savedQueue,
            currentIndex: savedIndex,
            mistakeQueue: savedMistakes,
            isReviewingMistakes: savedReviewing,
            firstTryCorrectCount: firstTryCorrectCount,
            firstTryAttemptedIds: Array(firstTryAttemptedIds),
            currentCombo: currentCombo,
            bestCombo: bestCombo
        )
        guard checkpoint.hasMeaningfulProgress else { return }
        store.savePlaySessionCheckpoint(checkpoint)
    }

    private func prepareCurrentCard() {
        cardSolvedCorrectly = nil
        cardFeedbackText = nil
        pickedMeaningOption = nil
        selectedTrapSentence = nil
        builderSelected = []
        typedAnswer = ""
        showTypeHint = false
        matchedIds = []
        selectedLeftId = nil
        selectedRightId = nil
        matchWrongPair = false
        matchHadError = false

        guard let card = currentCard else { return }
        switch card {
        case .listenPickMeaning(_, let ex):
            audio.speak(ex.spokenTarget, languageId: topic.languageId, slow: false)
        case .audioCloze(_, let ex):
            clozeSlots = Array(repeating: nil, count: max(1, ex.answers.count))
            audio.speak(ex.spokenGerman, languageId: topic.languageId, slow: false)
        case .sentenceBuilder(_, let ex, _):
            builderBank = (ex.targetTokens + ex.distractors).shuffled()
        case .vocabMatch(_, let pairs, _):
            matchLeft = pairs.shuffled()
            matchRight = pairs.shuffled()
        case .activeTypeIt:
            isTypeFieldFocused = true
        case .spotTheTrap:
            break
        }
    }

    private func evaluateMatchSelection(totalCount: Int) {
        guard let leftId = selectedLeftId, let rightId = selectedRightId else { return }
        if leftId == rightId {
            matchedIds.insert(leftId)
            selectedLeftId = nil
            selectedRightId = nil
            matchWrongPair = false
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
            if matchedIds.count >= totalCount {
                recordCardOutcome(
                    isCorrect: !matchHadError,
                    feedback: matchHadError ? "All matched! We'll give this set a quick review." : "Flawless rapid match!"
                )
            }
        } else {
            matchWrongPair = true
            matchHadError = true
            selectedLeftId = nil
            selectedRightId = nil
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
        }
    }

    private func recordCardOutcome(isCorrect: Bool, feedback: String) {
        store.recordLearningInteraction()
        cardSolvedCorrectly = isCorrect
        cardFeedbackText = feedback

        guard let card = currentCard else { return }
        if !isReviewingMistakes && firstTryAttemptedIds.insert(card.id).inserted {
            if isCorrect {
                firstTryCorrectCount += 1
            }
        }

        if isCorrect {
            currentCombo += 1
            bestCombo = max(bestCombo, currentCombo)
            PlaySoundFXEngine.shared.play(.correct, enabled: store.playProfile.soundEffectsEnabled)
        } else {
            currentCombo = 0
            PlaySoundFXEngine.shared.play(.wrong, enabled: store.playProfile.soundEffectsEnabled)
            if !mistakeQueue.contains(where: { $0.id == card.id }) {
                mistakeQueue.append(card)
            }
        }
        store.recordSeenPlayPrompts([card.promptSignature])
        persistMidSessionCheckpoint(advancingPastSolvedCard: true)
        updateTopProgress()
    }

    private func advanceToNextCard() {
        resumedFromCheckpoint = false
        if currentIndex + 1 < activeQueue.count {
            currentIndex += 1
            prepareCurrentCard()
            persistMidSessionCheckpoint(advancingPastSolvedCard: false)
            updateTopProgress()
            return
        }

        if !mistakeQueue.isEmpty {
            activeQueue = mistakeQueue
            mistakeQueue = []
            currentIndex = 0
            isReviewingMistakes = true
            prepareCurrentCard()
            persistMidSessionCheckpoint(advancingPastSolvedCard: false)
            updateTopProgress()
            return
        }

        // Session finished! Record seen prompts, award XP & record sub-lesson completion
        store.recordSeenPlayPrompts(resolvedDeck.cards.map(\.promptSignature))
        let baseXP: Int = {
            switch lesson.kind {
            case .audioCloze: return 25
            case .sentenceBuilder: return 30
            case .vocabBlitz: return 35
            default: return 25
            }
        }()
        let perfectBonus = (firstTryCorrectCount == resolvedDeck.cards.count) ? 10 : 0
        let gained = store.completePlaySubLesson(
            lessonId: lesson.id,
            kind: lesson.kind,
            subStep: resolvedDeck.subStep,
            baseXP: baseXP + perfectBonus
        )
        earnedXP = gained
        sessionFinished = true
        onProgressChanged(1.0)
        onSessionCompleted(gained)
        PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
    }

    private func updateTopProgress() {
        if sessionFinished {
            onProgressChanged(1.0)
            return
        }
        let total = max(1, activeQueue.count)
        let fraction = (Double(currentIndex) + (cardSolvedCorrectly != nil ? 1.0 : 0.2)) / Double(total)
        onProgressChanged(min(0.95, max(0.08, isReviewingMistakes ? 0.85 + fraction * 0.12 : fraction * 0.88)))
    }
}
