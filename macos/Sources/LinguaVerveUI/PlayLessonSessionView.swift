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
            let spoken: String? = {
                switch card {
                case .newWordIntro(_, let ex):
                    return ex.spokenTarget
                case .completeChat(_, let ex):
                    return ex.incomingLine
                case .tapWhatYouHear(_, let ex):
                    return ex.spokenTarget
                case .storyContinuation(_, let ex):
                    return ex.openingTurns.last?.targetText
                case .listenPickMeaning(_, let ex):
                    return ex.spokenTarget
                case .audioCloze(_, let ex):
                    return ex.spokenGerman
                default:
                    return nil
                }
            }()
            if let s = spoken?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                return .replayAudio(s)
            }
            return .ignored
        }

        if key == .return, cardSolvedCorrectly != nil {
            return .advanceToNextCard
        }

        return .ignored
    }
}

/// Pure, testable completion policy for `vocabMatch` cards in `PlayLessonSessionView`.
/// Completing all pairs is always a solved card (green success feedback dock, never a red error banner),
/// while still distinguishing clean sweeps from boards with earlier mismatch slips for accuracy & combo tracking.
public struct PlayVocabMatchOutcome: Equatable, Sendable {
    public let isSolvedCorrectly: Bool
    public let countsAsFirstTryPerfect: Bool
    public let title: String
    public let detail: String

    public init(
        isSolvedCorrectly: Bool,
        countsAsFirstTryPerfect: Bool,
        title: String,
        detail: String
    ) {
        self.isSolvedCorrectly = isSolvedCorrectly
        self.countsAsFirstTryPerfect = countsAsFirstTryPerfect
        self.title = title
        self.detail = detail
    }
}

public enum PlayVocabMatchOutcomePolicy {
    public static func resolve(
        mistakeCount: Int,
        targetLanguageName: String
    ) -> PlayVocabMatchOutcome {
        if mistakeCount <= 0 {
            return PlayVocabMatchOutcome(
                isSolvedCorrectly: true,
                countsAsFirstTryPerfect: true,
                title: "Clean sweep!",
                detail: "Every \(targetLanguageName) pair matched with zero misses."
            )
        }
        let slipLabel = mistakeCount == 1 ? "1 slip" : "\(mistakeCount) slips"
        return PlayVocabMatchOutcome(
            isSolvedCorrectly: true,
            countsAsFirstTryPerfect: false,
            title: "All pairs matched!",
            detail: "Every \(targetLanguageName) pair locked in after \(slipLabel)."
        )
    }
}

/// Hero Spotlight (Layout 4) Multi-Activity Lesson Session Runner.
/// Powers 6/6/8-card deterministic template decks across all 9 activity templates + legacy fallback cards,
/// with 0ms grammar tips, zero heart penalties, Mistakes Bank capture, and interactive Flip Scorecard.
public struct PlayLessonSessionView: View {
    @Bindable var store: CurriculumStore
    public let topic: PlayTopicUnit
    public let lesson: PlayLessonNode
    public let deck: PlayLessonSessionDeck
    public let accentColor: Color
    public let isPracticeMode: Bool
    public let isMistakesBankPractice: Bool
    public var onProgressChanged: (Double) -> Void
    public var onSessionCompleted: (Int) -> Void
    public var onAdvanceSubStep: (Int) -> Void
    public var onClose: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let audio = NativeAudioEngine.shared

    private struct IndexedWordTile: Identifiable, Hashable {
        let id: String
        let text: String
    }

    // Session flow state
    @State private var activeDeck: PlayLessonSessionDeck? = nil
    @State private var activeQueue: [PlayActivityCard] = []
    @State private var currentIndex: Int = 0
    @State private var mistakeQueue: [PlayActivityCard] = []
    @State private var isReviewingMistakes: Bool = false
    @State private var sessionFinished: Bool = false
    @State private var resumedFromCheckpoint: Bool = false
    @State private var scorecardItems: [LVScorecardTileItem] = []

    // Stats & Combo
    @State private var firstTryCorrectCount: Int = 0
    @State private var firstTryAttemptedIds: Set<String> = []
    @State private var currentCombo: Int = 0
    @State private var bestCombo: Int = 0
    @State private var earnedXP: Int = 0
    @State private var comboGuardianUsed: Bool = false
    @State private var lastXPBreakdown: PlayXPAwardBreakdown? = nil

    // Per-card feedback state
    @State private var cardSolvedCorrectly: Bool? = nil
    @State private var cardFeedbackTitle: String = ""
    @State private var cardFeedbackDetail: String = ""

    // Choice & Hover/Tap-to-Peek state
    @State private var selectedChoiceIndex: Int? = nil
    @State private var peekedTokenIndex: Int? = nil
    @State private var hoveredTokenIndex: Int? = nil

    // Tile Assembly state (TapWhatYouHear, TranslateToTarget, SentenceBuilder)
    @State private var bankTiles: [IndexedWordTile] = []
    @State private var selectedTiles: [IndexedWordTile] = []
    @State private var lastAppendedTileID: String? = nil

    // TranslateToTarget keyboard toggle & ActiveTypeIt state
    @State private var useKeyboardForTranslate: Bool = false
    @State private var typedAnswer: String = ""
    @State private var showTypeHint: Bool = false
    @FocusState private var isTypeFieldFocused: Bool

    // Audio Cloze legacy state
    @State private var clozeSlots: [String?] = []

    // Vocab Match state
    @State private var matchLeft: [MatchBlitzPair] = []
    @State private var matchRight: [MatchBlitzPair] = []
    @State private var matchedIds: Set<String> = []
    @State private var selectedLeftId: String? = nil
    @State private var selectedRightId: String? = nil
    @State private var matchWrongPair: Bool = false
    @State private var matchMistakeCount: Int = 0
    @State private var matchResetToken: Int = 0

    // Listening mute notice
    @State private var listeningMutedNotice: Bool = false

    public init(
        store: CurriculumStore,
        topic: PlayTopicUnit,
        lesson: PlayLessonNode,
        deck: PlayLessonSessionDeck,
        accentColor: Color,
        isPracticeMode: Bool = false,
        isMistakesBankPractice: Bool = false,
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
        self.isPracticeMode = isPracticeMode
        self.isMistakesBankPractice = isMistakesBankPractice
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
        guard currentIndex >= 0, currentIndex < activeQueue.count else { return nil }
        return activeQueue[currentIndex]
    }

    private var isGoldSession: Bool {
        resolvedDeck.subStep >= 3
    }

    private var sessionProgress: Double {
        if sessionFinished { return 1.0 }
        let total = max(1, activeQueue.count)
        let base = Double(currentIndex) / Double(total)
        let boost = cardSolvedCorrectly != nil ? (0.5 / Double(total)) : 0
        return max(0.06, min(0.98, base + boost))
    }

    private var targetLanguageName: String {
        LearningLanguage.from(topic.languageId).name
    }

    private var isJapanese: Bool {
        LearningLanguage.normalize(topic.languageId) == "japanese"
    }

    private var liquidSpring: Animation {
        reduceMotion ? .default : LVMotion.liquidMorph
    }

    private var snappySpring: Animation {
        reduceMotion ? .default : LVMotion.snappyPill
    }

    public var body: some View {
        VStack(spacing: 0) {
            LVEdgeProgressBeam(progress: sessionProgress, isGold: isGoldSession)

            if sessionFinished {
                completionScorecardStage
                    .transition(LVMotion.cardTransition(reduceMotion: reduceMotion))
            } else if let card = currentCard {
                activeCardStage(for: card)
                    .id(card.id)
                    .transition(LVMotion.cardTransition(reduceMotion: reduceMotion))
            } else {
                ProgressView()
                    .padding(48)
            }
        }
        .onAppear {
            loadOrResumeSession()
        }
        .onChange(of: deck.id) { _, _ in
            if isPracticeMode {
                startSession(with: deck, clearSavedCheckpoint: false)
                return
            }
            let currentStep = activeDeck?.subStep ?? deck.subStep
            if deck.subStep != currentStep {
                persistMidSessionCheckpoint(advancingPastSolvedCard: cardSolvedCorrectly != nil)
                loadOrResumeSession()
            } else if !hasMidSessionProgress || store.playSessionCheckpoint(lessonId: lesson.id, subStep: deck.subStep) == nil {
                startSession(with: deck, clearSavedCheckpoint: false)
            }
        }
        .onChange(of: sessionProgress) { _, val in
            onProgressChanged(val)
        }
        .onDisappear {
            if !sessionFinished && !isPracticeMode {
                persistMidSessionCheckpoint(advancingPastSolvedCard: cardSolvedCorrectly != nil)
            }
        }
        .onKeyPress { press in
            handleKeyPress(press)
        }
    }

    // MARK: - Active Card Stage (Hero Spotlight Layout 4)

    @ViewBuilder
    private func activeCardStage(for card: PlayActivityCard) -> some View {
        let meta = cardMeta(for: card)

        VStack(spacing: 0) {
            LVHeroSpotlightDome(isGold: isGoldSession) {
                HStack(alignment: .center, spacing: 12) {
                    LVEyebrowPill(
                        systemImage: meta.icon,
                        title: meta.title,
                        subtitle: meta.subtitle,
                        isGold: isGoldSession
                    )
                    Spacer(minLength: 8)
                    if resumedFromCheckpoint && !isPracticeMode {
                        let emerald = LVPalette.emerald(for: colorScheme)
                        HStack(spacing: 6) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 11, weight: .bold))
                            Text("Resumed")
                                .lvFont(12, weight: .bold)
                            Button("Restart") {
                                startSession(with: deck, clearSavedCheckpoint: true)
                            }
                            .buttonStyle(.plain)
                            .lvFont(12, weight: .bold)
                            .underline()
                        }
                        .foregroundStyle(emerald)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(emerald.opacity(colorScheme == .dark ? 0.16 : 0.11))
                                .overlay(Capsule(style: .continuous).strokeBorder(emerald.opacity(0.30), lineWidth: 1))
                        )
                    }
                    if isReviewingMistakes {
                        LVEyebrowPill(
                            systemImage: "arrow.triangle.2.circlepath",
                            title: "Review",
                            subtitle: "\(currentIndex + 1)/\(activeQueue.count)",
                            isGold: true
                        )
                    } else if currentCombo >= 2 {
                        LVJewelFlamePill(primaryValue: "\(currentCombo)", primaryLabel: "in a row")
                            .transition(.scale(scale: 0.85).combined(with: .opacity))
                    }
                }
            } hero: {
                cardHeroHeader(for: card, accent: meta.accent)
            }

            VStack(spacing: 16) {
                if listeningMutedNotice {
                    HStack(spacing: 8) {
                        Image(systemName: "speaker.slash.fill")
                            .foregroundStyle(LVPalette.flameAmber(for: colorScheme))
                        Text("Listening exercises paused for 15 min. Switched to reading & writing.")
                            .lvFont(13.5, weight: .medium)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                            .fill(LVPalette.flameAmber(for: colorScheme).opacity(0.10))
                    )
                }

                cardInteractiveBody(for: card, accent: meta.accent)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 22)

            sessionFeedbackDock(for: card)
        }
    }

    private func sessionFeedbackDock(for card: PlayActivityCard) -> some View {
        let dockState: LVFeedbackDockState = {
            guard let solved = cardSolvedCorrectly else { return .neutral }
            return solved ? .correct : .wrong
        }()
        let isDisabled = cardSolvedCorrectly == nil && !canCheckCurrentCard(card)
        let ctaTitle: String = {
            if cardSolvedCorrectly == nil { return "Check" }
            if isLastCardInPhase {
                return (mistakeQueue.isEmpty || isReviewingMistakes) ? "See Scorecard" : "Review Mistakes"
            }
            return "Continue"
        }()

        return LVFeedbackDock(state: dockState) {
            if let solved = cardSolvedCorrectly {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: solved ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(solved ? LVPalette.emerald(for: colorScheme) : LVPalette.danger(for: colorScheme))
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(cardFeedbackTitle)
                            .lvFont(LVTypography.bodyAndDock, weight: .bold)
                            .foregroundStyle(.primary)
                        if !cardFeedbackDetail.isEmpty {
                            Text(cardFeedbackDetail)
                                .lvFont(13.5, weight: .regular)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else {
                HStack(spacing: 14) {
                    Text("Card \(currentIndex + 1) of \(max(1, activeQueue.count)) · \(topic.title)")
                        .lvFont(13.5, weight: .medium, monospacedDigits: true)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    if card.requiresListeningAudio {
                        Button("Can't listen now") {
                            muteListeningAndSwapRemaining()
                        }
                        .buttonStyle(.plain)
                        .lvFont(13, weight: .semibold)
                        .foregroundStyle(LVPalette.sapphire(for: colorScheme))
                    }
                }
            }
        } trailing: {
            Button(ctaTitle) {
                if cardSolvedCorrectly == nil {
                    checkCurrentCard(card)
                } else {
                    advanceCard()
                }
            }
            .buttonStyle(LVPrimaryPillButtonStyle(isGold: isGoldSession && cardSolvedCorrectly != nil))
            .disabled(isDisabled)
            .opacity(isDisabled ? 0.45 : 1.0)
            .keyboardShortcut(.defaultAction)
        }
    }

    private var isLastCardInPhase: Bool {
        currentIndex + 1 >= activeQueue.count
    }

    // MARK: - Card Metadata

    private struct CardMeta {
        let icon: String
        let title: String
        let subtitle: String
        let accent: Color
    }

    private func cardMeta(for card: PlayActivityCard) -> CardMeta {
        let sky = LVPalette.sapphire(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)
        let amber = LVPalette.flameAmber(for: colorScheme)

        switch card {
        case .newWordIntro:
            #if os(macOS)
            return CardMeta(icon: "sparkles", title: "New Phrase", subtitle: "Hover or click words", accent: sky)
            #else
            return CardMeta(icon: "sparkles", title: "New Phrase", subtitle: "Tap words to peek", accent: sky)
            #endif
        case .completeChat:
            return CardMeta(icon: "bubble.left.and.bubble.right.fill", title: "Complete Chat", subtitle: "Natural reply", accent: emerald)
        case .tapWhatYouHear:
            return CardMeta(icon: "waveform", title: "Tap What You Hear", subtitle: "Audio assembly", accent: sky)
        case .fillInTheBlank:
            return CardMeta(icon: "text.insert", title: "Fill the Blank", subtitle: "Grammar slot", accent: sky)
        case .spotTheTrap:
            return CardMeta(icon: "exclamationmark.shield.fill", title: "Spot the Trap", subtitle: "Word order", accent: amber)
        case .vocabMatch(_, _, let audioOnly):
            return CardMeta(icon: audioOnly ? "headphones" : "square.grid.2x2.fill", title: audioOnly ? "Audio Match" : "Match Pairs", subtitle: "Tap pairs", accent: amber)
        case .translateToTarget:
            return CardMeta(icon: "character.bubble.fill", title: "Write in \(targetLanguageName)", subtitle: useKeyboardForTranslate ? "Keyboard" : "Word bank", accent: sky)
        case .activeTypeIt:
            return CardMeta(icon: "keyboard.fill", title: "Active Recall", subtitle: "Type from memory", accent: emerald)
        case .storyContinuation(_, let ex):
            return CardMeta(icon: "book.pages.fill", title: "Story Episode", subtitle: ex.cityLabel, accent: amber)
        case .listenPickMeaning:
            return CardMeta(icon: "ear.fill", title: "Listen & Pick", subtitle: "Comprehension", accent: sky)
        case .audioCloze:
            return CardMeta(icon: "waveform.badge.magnifyingglass", title: "Listen & Complete", subtitle: "Audio cloze", accent: sky)
        case .sentenceBuilder:
            return CardMeta(icon: "text.word.spacing", title: "Build Sentence", subtitle: "Word order", accent: sky)
        }
    }

    // MARK: - Audio Helpers

    private func speakerControls(text: String) -> some View {
        let isSpeaking = audio.currentlySpeakingText == text
        return HStack(spacing: 12) {
            LVSpeakerButton(style: .heroOrb, isSpeaking: isSpeaking) {
                audio.speak(text, languageId: topic.languageId)
            }
            Button {
                audio.speak(text, languageId: topic.languageId, slow: true)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "tortoise.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Slow")
                        .lvFont(13, weight: .semibold)
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(LVPalette.surfaceSubtle(for: colorScheme))
                        .overlay(Capsule(style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                )
            }
            .buttonStyle(.plain)
            .help("Play slowly")
        }
    }

    // MARK: - Hero Header per Template

    @ViewBuilder
    private func cardHeroHeader(for card: PlayActivityCard, accent: Color) -> some View {
        switch card {
        case .newWordIntro(_, let ex):
            let activePeekIdx = hoveredTokenIndex ?? peekedTokenIndex
            VStack(spacing: 16) {
                speakerControls(text: ex.spokenTarget)

                // Polished interactive phrase tokens (hover OR click to peek meaning + click to hear pronunciation)
                FlowLayout(spacing: 4, lineSpacing: 10) {
                    ForEach(Array(ex.tokens.enumerated()), id: \.offset) { idx, token in
                        if token.attachesToPrevious {
                            EmptyView()
                        } else {
                            let attachedPunct: String = {
                                let nextIdx = idx + 1
                                if ex.tokens.indices.contains(nextIdx), ex.tokens[nextIdx].attachesToPrevious {
                                    return ex.tokens[nextIdx].text
                                }
                                return ""
                            }()
                            let hasGloss = !(token.gloss ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            let isActive = activePeekIdx == idx

                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                Button {
                                    withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                                        peekedTokenIndex = (peekedTokenIndex == idx) ? nil : idx
                                    }
                                    audio.speak(token.text, languageId: topic.languageId)
                                } label: {
                                    Text(token.text)
                                        .lvFont(28, weight: .semibold)
                                        .foregroundStyle(isActive ? LVPalette.skyGlow(for: colorScheme) : Color.primary)
                                        .padding(.horizontal, 7)
                                        .padding(.top, 3)
                                        .padding(.bottom, 6)
                                        .overlay(alignment: .bottom) {
                                            if hasGloss {
                                                LVTokenUnderline(
                                                    color: isActive
                                                        ? LVPalette.skyGlow(for: colorScheme)
                                                        : Color.primary.opacity(colorScheme == .dark ? 0.30 : 0.24),
                                                    isSolid: isActive
                                                )
                                                .padding(.horizontal, 7)
                                                .padding(.bottom, 2)
                                            }
                                        }
                                        .background(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .fill(isActive ? accent.opacity(colorScheme == .dark ? 0.20 : 0.12) : Color.clear)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                        .strokeBorder(isActive ? accent.opacity(0.45) : Color.clear, lineWidth: 1)
                                                )
                                        )
                                }
                                .buttonStyle(.plain)
                                #if os(macOS)
                                .onHover { hovering in
                                    withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                                        if hovering {
                                            hoveredTokenIndex = idx
                                        } else if hoveredTokenIndex == idx {
                                            hoveredTokenIndex = nil
                                        }
                                    }
                                    if hovering {
                                        NSCursor.pointingHand.push()
                                    } else {
                                        NSCursor.pop()
                                    }
                                }
                                #endif

                                if !attachedPunct.isEmpty {
                                    Text(attachedPunct)
                                        .lvFont(28, weight: .semibold)
                                        .foregroundStyle(.primary.opacity(0.85))
                                        .padding(.leading, -4)
                                        .padding(.trailing, 2)
                                }
                            }
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                // Fixed-height 38pt Meaning Peek Dock (zero layout jump when hovering across words)
                ZStack {
                    if let pIdx = activePeekIdx,
                       ex.tokens.indices.contains(pIdx) {
                        let peek = ex.tokens[pIdx]
                        let glossText = (peek.gloss ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        HStack(spacing: 8) {
                            Text(peek.text)
                                .lvFont(14.5, weight: .bold)
                                .foregroundStyle(.primary)
                            if !glossText.isEmpty {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(LVPalette.skyGlow(for: colorScheme))
                                Text(glossText)
                                    .lvFont(14.5, weight: .semibold)
                                    .foregroundStyle(LVPalette.skyGlow(for: colorScheme))
                            } else {
                                Text("Click to hear pronunciation")
                                    .lvFont(13.5, weight: .medium)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                        .background(
                            Capsule(style: .continuous)
                                .fill(LVPalette.surfaceElevated(for: colorScheme))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(LVPalette.skyGlow(for: colorScheme).opacity(0.40), lineWidth: 1)
                                )
                                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.30 : 0.08), radius: 10, y: 4)
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    } else {
                        #if os(macOS)
                        Text("Hover any word for meaning · Click to hear pronunciation")
                            .lvFont(LVTypography.directive, weight: .medium)
                            .foregroundStyle(.secondary)
                        #else
                        Text("Tap any word to peek meaning & hear pronunciation")
                            .lvFont(LVTypography.directive, weight: .medium)
                            .foregroundStyle(.secondary)
                        #endif
                    }
                }
                .frame(minHeight: 38)
            }

        case .completeChat(_, let ex):
            VStack(spacing: 14) {
                Text("Complete the conversation")
                    .lvFont(LVTypography.sectionTitle, weight: .bold)
                    .multilineTextAlignment(.center)

                VStack(spacing: 10) {
                    HStack(alignment: .center, spacing: 12) {
                        LVSpeakerButton(style: .inline, isSpeaking: audio.currentlySpeakingText == ex.incomingLine) {
                            audio.speak(ex.incomingLine, languageId: topic.languageId)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(ex.speakerName)
                                .lvFont(12, weight: .bold)
                                .foregroundStyle(.secondary)
                            Text(ex.incomingLine)
                                .lvFont(18, weight: .semibold)
                                .foregroundStyle(.primary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: LVRadius.domeInner, style: .continuous)
                            .fill(LVPalette.surfaceSubtle(for: colorScheme))
                            .overlay(
                                RoundedRectangle(cornerRadius: LVRadius.domeInner, style: .continuous)
                                    .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                            )
                    )

                    HStack {
                        Spacer(minLength: 44)
                        let previewText: String = {
                            if let idx = selectedChoiceIndex, ex.choices.indices.contains(idx) {
                                return ex.choices[idx]
                            }
                            return "Your reply..."
                        }()
                        Text(previewText)
                            .lvFont(16.5, weight: selectedChoiceIndex == nil ? .medium : .semibold)
                            .foregroundStyle(selectedChoiceIndex == nil ? Color.secondary : accent)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                            .background(
                                RoundedRectangle(cornerRadius: LVRadius.domeInner, style: .continuous)
                                    .fill(accent.opacity(selectedChoiceIndex == nil ? 0.06 : 0.14))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: LVRadius.domeInner, style: .continuous)
                                            .strokeBorder(accent.opacity(selectedChoiceIndex == nil ? 0.25 : 0.50), style: StrokeStyle(lineWidth: 1.2, dash: selectedChoiceIndex == nil ? [5, 4] : []))
                                    )
                            )
                    }
                }
                .frame(maxWidth: 640)
            }

        case .tapWhatYouHear(_, let ex):
            VStack(spacing: 14) {
                Text("Tap what you hear")
                    .lvFont(LVTypography.heroPhrase, weight: .bold)
                    .multilineTextAlignment(.center)
                speakerControls(text: ex.spokenTarget)
                Text("Press Space to replay · Tap words in exact order")
                    .lvFont(14, weight: .medium)
                    .foregroundStyle(.secondary)
            }

        case .fillInTheBlank(_, let ex):
            VStack(spacing: 14) {
                Text("Fill in the missing word")
                    .lvFont(LVTypography.directive, weight: .semibold)
                    .foregroundStyle(.secondary)

                let selectedWord: String = {
                    if let idx = selectedChoiceIndex, ex.choices.indices.contains(idx) {
                        return ex.choices[idx]
                    }
                    return "______"
                }()

                HStack(spacing: isJapanese ? 4 : 8) {
                    if !ex.beforeBlank.isEmpty {
                        Text(ex.beforeBlank)
                            .lvFont(LVTypography.storyHeading, weight: .bold)
                    }
                    Text(selectedWord)
                        .lvFont(24, weight: .bold)
                        .foregroundStyle(accent)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(accent.opacity(0.14))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(accent.opacity(0.45), lineWidth: 1.2)
                                )
                        )
                    if !ex.afterBlank.isEmpty {
                        Text(ex.afterBlank)
                            .lvFont(LVTypography.storyHeading, weight: .bold)
                    }
                }
                .multilineTextAlignment(.center)

                Text(ex.meaning)
                    .lvFont(LVTypography.directive, weight: .medium)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

        case .spotTheTrap(_, let ex):
            VStack(spacing: 10) {
                Text("Spot the natural \(targetLanguageName) sentence")
                    .lvFont(LVTypography.heroPhrase, weight: .bold)
                    .multilineTextAlignment(.center)
                Text(ex.prompt.isEmpty ? "Watch out for direct-translation traps" : ex.prompt)
                    .lvFont(LVTypography.directive, weight: .medium)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

        case .vocabMatch(_, _, let audioOnly):
            VStack(spacing: 8) {
                Text(audioOnly ? "Listen and match each pair" : "Match the \(targetLanguageName) pairs")
                    .lvFont(LVTypography.heroPhrase, weight: .bold)
                    .multilineTextAlignment(.center)
                Text("\(matchedIds.count) of \(matchLeft.count) matched")
                    .lvFont(LVTypography.directive, weight: .semibold, monospacedDigits: true)
                    .foregroundStyle(.secondary)
            }

        case .translateToTarget(_, let ex, _):
            VStack(spacing: 12) {
                Text(ex.promptEnglish)
                    .lvFont(LVTypography.heroPhrase, weight: .bold)
                    .multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    Text("Translate into \(targetLanguageName)")
                        .lvFont(LVTypography.directive, weight: .medium)
                        .foregroundStyle(.secondary)
                    Button {
                        withAnimation(snappySpring) {
                            useKeyboardForTranslate.toggle()
                        }
                        if useKeyboardForTranslate {
                            isTypeFieldFocused = true
                        }
                    } label: {
                        Label(useKeyboardForTranslate ? "Use Word Bank" : "Use Keyboard", systemImage: useKeyboardForTranslate ? "square.grid.2x2" : "keyboard")
                            .lvFont(13, weight: .semibold)
                            .foregroundStyle(accent)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(accent.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .disabled(cardSolvedCorrectly != nil)
                }
            }

        case .activeTypeIt(_, let ex):
            VStack(spacing: 12) {
                Text(ex.promptEnglish)
                    .lvFont(LVTypography.heroPhrase, weight: .bold)
                    .multilineTextAlignment(.center)
                Text("Type the exact \(targetLanguageName) sentence from memory")
                    .lvFont(LVTypography.directive, weight: .medium)
                    .foregroundStyle(.secondary)
            }

        case .storyContinuation(_, let ex):
            VStack(spacing: 14) {
                Text(ex.episodeTitle)
                    .lvFont(LVTypography.sectionTitle, weight: .bold)
                    .multilineTextAlignment(.center)

                VStack(spacing: 8) {
                    ForEach(ex.openingTurns) { line in
                        storyMiniBubble(line, accent: accent)
                    }
                    if cardSolvedCorrectly != nil, let closing = ex.closingTurn {
                        storyMiniBubble(closing, accent: LVPalette.emerald(for: colorScheme))
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .frame(maxWidth: 640)

                Text(ex.question)
                    .lvFont(LVTypography.directive, weight: .semibold)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

        case .listenPickMeaning(_, let ex):
            VStack(spacing: 14) {
                Text("Listen and choose the meaning")
                    .lvFont(LVTypography.heroPhrase, weight: .bold)
                speakerControls(text: ex.spokenTarget)
            }

        case .audioCloze(_, let ex):
            VStack(spacing: 14) {
                speakerControls(text: ex.spokenGerman)
                Text(ex.translation)
                    .lvFont(LVTypography.directive, weight: .medium)
                    .foregroundStyle(.secondary)
            }

        case .sentenceBuilder(_, let ex, _):
            VStack(spacing: 10) {
                Text(ex.promptEnglish)
                    .lvFont(LVTypography.heroPhrase, weight: .bold)
                    .multilineTextAlignment(.center)
                Text("Arrange the words in natural \(targetLanguageName) order")
                    .lvFont(LVTypography.directive, weight: .medium)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func storyMiniBubble(_ line: StoryDialogueLine, accent: Color) -> some View {
        HStack(spacing: 10) {
            if line.isRightSide { Spacer(minLength: 40) }
            if !line.isRightSide {
                LVSpeakerButton(style: .inline, isSpeaking: audio.currentlySpeakingText == line.targetText) {
                    audio.speak(line.targetText, languageId: topic.languageId)
                }
            }
            VStack(alignment: line.isRightSide ? .trailing : .leading, spacing: 2) {
                Text(line.speaker)
                    .lvFont(11.5, weight: .bold)
                    .foregroundStyle(.secondary)
                Text(line.targetText)
                    .lvFont(16.5, weight: .semibold)
                if !line.englishGloss.isEmpty {
                    Text(line.englishGloss)
                        .lvFont(13, weight: .regular)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(line.isRightSide ? accent.opacity(0.14) : LVPalette.surfaceSubtle(for: colorScheme))
            )
            if !line.isRightSide { Spacer(minLength: 40) }
        }
    }

    // MARK: - Interactive Body per Template

    @ViewBuilder
    private func cardInteractiveBody(for card: PlayActivityCard, accent: Color) -> some View {
        switch card {
        case .newWordIntro:
            // Word-bank tiles on Card 1 are English meaning tokens, so only speak them when learning English.
            tileAssemblyBody(speakTiles: LearningLanguage.normalize(topic.languageId) == "english")

        case .completeChat(_, let ex):
            indexedChoiceList(choices: ex.choices, correctIndex: ex.correctIndex, speakOnTap: true)

        case .tapWhatYouHear:
            tileAssemblyBody()

        case .fillInTheBlank(_, let ex):
            indexedChoiceList(choices: ex.choices, correctIndex: ex.correctIndex, speakOnTap: true)

        case .spotTheTrap(_, let ex):
            let options = orderedTrapOptions(for: ex)
            let correctIdx = options.firstIndex(of: ex.naturalSentence) ?? 0
            indexedChoiceList(choices: options, correctIndex: correctIdx, speakOnTap: true)

        case .vocabMatch(_, _, let audioOnly):
            vocabMatchGrid(audioOnlyLeft: audioOnly, accent: accent)

        case .translateToTarget(_, let ex, _):
            if useKeyboardForTranslate {
                typingInputBody(
                    placeholder: "Type in \(targetLanguageName)...",
                    expectedTarget: ex.expectedTarget,
                    hintPrefix: ex.expectedTargetTokens.first,
                    accent: accent
                )
            } else {
                tileAssemblyBody()
            }

        case .activeTypeIt(_, let ex):
            typingInputBody(
                placeholder: "Type in \(targetLanguageName)...",
                expectedTarget: ex.expectedTarget,
                hintPrefix: ex.hintPrefix,
                accent: accent
            )

        case .storyContinuation(_, let ex):
            indexedChoiceList(choices: ex.choices, correctIndex: ex.correctIndex, speakOnTap: true)

        case .listenPickMeaning(_, let ex):
            let correctIdx = ex.options.firstIndex(of: ex.correctMeaning) ?? 0
            indexedChoiceList(choices: ex.options, correctIndex: correctIdx)

        case .audioCloze(_, let ex):
            audioClozeBody(ex: ex, accent: accent)

        case .sentenceBuilder:
            tileAssemblyBody()
        }
    }

    // MARK: - Reusable Choice List (1-4 Keyboard Shortcuts)

    private func indexedChoiceList(
        choices: [String],
        correctIndex: Int,
        speakOnTap: Bool = false
    ) -> some View {
        VStack(spacing: 10) {
            ForEach(Array(choices.enumerated()), id: \.offset) { idx, option in
                let state: LVChoiceState = {
                    if cardSolvedCorrectly != nil {
                        if idx == correctIndex { return .correct }
                        if selectedChoiceIndex == idx { return .wrong }
                        return .idle
                    }
                    return selectedChoiceIndex == idx ? .selected : .idle
                }()

                let row = LVChoiceRow(
                    indexLabel: "\(idx + 1)",
                    title: option,
                    state: state
                ) {
                    guard cardSolvedCorrectly == nil else { return }
                    withAnimation(snappySpring) {
                        selectedChoiceIndex = idx
                    }
                    if speakOnTap {
                        audio.speak(option, languageId: topic.languageId)
                    }
                }
                .disabled(cardSolvedCorrectly != nil)

                if !isTypeFieldFocused && cardSolvedCorrectly == nil && idx < 9 {
                    row.keyboardShortcut(KeyEquivalent(Character("\(idx + 1)")), modifiers: [])
                } else {
                    row
                }
            }
        }
        .frame(maxWidth: 660)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Tile Assembly Body (Single-Tile Pop Animation)

    private func tileAssemblyBody(speakTiles: Bool = true) -> some View {
        VStack(spacing: 18) {
            LVAnswerShelf(hasSelection: !selectedTiles.isEmpty) {
                if selectedTiles.isEmpty {
                    Text("Tap words below to build your answer")
                        .lvFont(LVTypography.bodyAndDock, weight: .medium)
                        .foregroundStyle(.tertiary)
                } else {
                    FlowLayout(spacing: 8) {
                        ForEach(selectedTiles) { tile in
                            LVWordTile(text: tile.text, isSelected: true) {
                                guard cardSolvedCorrectly == nil else { return }
                                withAnimation(reduceMotion ? .default : LVMotion.tilePop) {
                                    selectedTiles.removeAll { $0.id == tile.id }
                                    bankTiles.append(tile)
                                    lastAppendedTileID = nil
                                }
                            }
                            .scaleEffect(tile.id == lastAppendedTileID ? 1.0 : 1.0)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.90).combined(with: .opacity))
                            .disabled(cardSolvedCorrectly != nil)
                        }
                    }
                }
            }

            FlowLayout(spacing: 10) {
                ForEach(bankTiles) { tile in
                    LVWordTile(text: tile.text, isSelected: false) {
                        guard cardSolvedCorrectly == nil else { return }
                        withAnimation(reduceMotion ? .default : LVMotion.tilePop) {
                            bankTiles.removeAll { $0.id == tile.id }
                            selectedTiles.append(tile)
                            lastAppendedTileID = tile.id
                        }
                        if speakTiles {
                            audio.speak(tile.text, languageId: topic.languageId)
                        }
                    }
                    .disabled(cardSolvedCorrectly != nil)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Typing Input Body

    private func typingInputBody(
        placeholder: String,
        expectedTarget: String,
        hintPrefix: String?,
        accent: Color
    ) -> some View {
        let isDark = colorScheme == .dark
        return VStack(spacing: 14) {
            TextField(placeholder, text: $typedAnswer)
                .textFieldStyle(.plain)
                .lvFont(19, weight: .semibold)
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                        .fill(isDark ? Color.black.opacity(0.24) : Color.black.opacity(0.035))
                        .overlay(
                            RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                .strokeBorder(
                                    isTypeFieldFocused ? accent.opacity(0.65) : LVPalette.hairline(for: colorScheme),
                                    lineWidth: isTypeFieldFocused ? 1.5 : 1
                                )
                        )
                )
                .focused($isTypeFieldFocused)
                .disabled(cardSolvedCorrectly != nil)
                .onSubmit {
                    if cardSolvedCorrectly == nil, let card = currentCard, canCheckCurrentCard(card) {
                        checkCurrentCard(card)
                    }
                }

            if cardSolvedCorrectly == nil, let prefix = hintPrefix, !prefix.isEmpty {
                let hasScholarsEye = store.playProfile.avatarId == .berlinOwl
                let hintVisible = showTypeHint || hasScholarsEye
                HStack {
                    Button {
                        withAnimation(snappySpring) {
                            showTypeHint = true
                            if typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                typedAnswer = prefix + (isJapanese ? "" : " ")
                            }
                        }
                    } label: {
                        Label(
                            hintVisible
                                ? (hasScholarsEye ? "Scholar's Eye: Starts with \"\(prefix)\"" : "Starts with: \"\(prefix)\"")
                                : "Show first word hint",
                            systemImage: hasScholarsEye ? "eye.fill" : "lightbulb.fill"
                        )
                        .lvFont(13.5, weight: .semibold)
                        .foregroundStyle(hasScholarsEye ? LVPalette.skyGlow(for: colorScheme) : LVPalette.flameAmber(for: colorScheme))
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
            }

            if cardSolvedCorrectly == false {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Expected \(targetLanguageName):")
                        .lvFont(12.5, weight: .bold)
                        .foregroundStyle(.secondary)
                    Text(expectedTarget)
                        .lvFont(17, weight: .bold)
                        .foregroundStyle(LVPalette.emerald(for: colorScheme))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                        .fill(LVPalette.emerald(for: colorScheme).opacity(isDark ? 0.10 : 0.08))
                )
            }
        }
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Vocab Match Grid

    private func vocabMatchGrid(audioOnlyLeft: Bool, accent: Color) -> some View {
        let emerald = LVPalette.emerald(for: colorScheme)
        let danger = LVPalette.danger(for: colorScheme)

        return HStack(alignment: .top, spacing: 18) {
            VStack(spacing: 10) {
                ForEach(matchLeft) { pair in
                    let isMatched = matchedIds.contains(pair.id)
                    let isSelected = selectedLeftId == pair.id
                    let isWrong = matchWrongPair && isSelected
                    Button {
                        guard !isMatched else { return }
                        if matchWrongPair {
                            matchResetToken += 1
                            matchWrongPair = false
                            selectedRightId = nil
                        }
                        audio.speak(pair.german, languageId: topic.languageId)
                        selectedLeftId = pair.id
                        evaluateMatchPair()
                    } label: {
                        HStack(spacing: 8) {
                            if audioOnlyLeft {
                                Image(systemName: isMatched ? "checkmark.circle.fill" : "speaker.wave.2.fill")
                                    .foregroundStyle(isMatched ? emerald : accent)
                                Text(isMatched ? pair.german : "Tap to listen")
                                    .lvFont(LVTypography.tileAndChoice, weight: .semibold)
                            } else {
                                Text(pair.german)
                                    .lvFont(LVTypography.tileAndChoice, weight: .semibold)
                                Spacer(minLength: 4)
                                Image(systemName: isMatched ? "checkmark.circle.fill" : "speaker.wave.2")
                                    .font(.system(size: 13))
                                    .foregroundStyle(isMatched ? emerald : .secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .background(
                            RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                .fill(isMatched ? emerald.opacity(0.10) : (isWrong ? danger.opacity(0.14) : (isSelected ? accent.opacity(0.14) : LVPalette.surfaceSubtle(for: colorScheme))))
                                .overlay(
                                    RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                        .strokeBorder(isMatched ? emerald.opacity(0.40) : (isWrong ? danger : (isSelected ? accent : LVPalette.hairline(for: colorScheme))), lineWidth: isSelected ? 1.5 : 1)
                                )
                        )
                        .opacity(isMatched ? 0.55 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .disabled(isMatched)
                }
            }

            VStack(spacing: 10) {
                ForEach(matchRight) { pair in
                    let isMatched = matchedIds.contains(pair.id)
                    let isSelected = selectedRightId == pair.id
                    let isWrong = matchWrongPair && isSelected
                    Button {
                        guard !isMatched else { return }
                        if matchWrongPair {
                            matchResetToken += 1
                            matchWrongPair = false
                            selectedLeftId = nil
                        }
                        selectedRightId = pair.id
                        evaluateMatchPair()
                    } label: {
                        HStack {
                            Text(pair.english)
                                .lvFont(LVTypography.tileAndChoice, weight: .semibold)
                            Spacer(minLength: 4)
                            if isMatched {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(emerald)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .background(
                            RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                .fill(isMatched ? emerald.opacity(0.10) : (isWrong ? danger.opacity(0.14) : (isSelected ? accent.opacity(0.14) : LVPalette.surfaceSubtle(for: colorScheme))))
                                .overlay(
                                    RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                        .strokeBorder(isMatched ? emerald.opacity(0.40) : (isWrong ? danger : (isSelected ? accent : LVPalette.hairline(for: colorScheme))), lineWidth: isSelected ? 1.5 : 1)
                                )
                        )
                        .opacity(isMatched ? 0.55 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .disabled(isMatched)
                }
            }
        }
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Legacy Audio Cloze Body

    private func audioClozeBody(ex: AudioClozeExercise, accent: Color) -> some View {
        let blankSlotMap: [Int: Int] = {
            var map: [Int: Int] = [:]
            var slot = 0
            for (i, tok) in ex.tokens.enumerated() where tok == nil {
                map[i] = slot
                slot += 1
            }
            return map
        }()

        return VStack(spacing: 16) {
            FlowLayout(spacing: 8) {
                ForEach(Array(ex.tokens.enumerated()), id: \.offset) { idx, tok in
                    if let word = tok {
                        Text(word)
                            .lvFont(20, weight: .semibold)
                    } else if let slotIdx = blankSlotMap[idx] {
                        let filled = slotIdx < clozeSlots.count ? clozeSlots[slotIdx] : nil
                        Button {
                            guard cardSolvedCorrectly == nil, slotIdx < clozeSlots.count else { return }
                            withAnimation(liquidSpring) {
                                clozeSlots[slotIdx] = nil
                            }
                        } label: {
                            Text(filled ?? "____")
                                .lvFont(19, weight: .bold)
                                .foregroundStyle(filled == nil ? Color.secondary : accent)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(accent.opacity(filled == nil ? 0.08 : 0.16))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            FlowLayout(spacing: 10) {
                ForEach(ex.options, id: \.self) { word in
                    let used = clozeSlots.contains(word)
                    LVWordTile(text: word, isSelected: false, isUsed: used) {
                        guard cardSolvedCorrectly == nil, !used else { return }
                        audio.speak(word, languageId: topic.languageId)
                        if let emptyIdx = clozeSlots.firstIndex(where: { $0 == nil }) {
                            withAnimation(liquidSpring) {
                                clozeSlots[emptyIdx] = word
                            }
                        }
                    }
                    .disabled(used || cardSolvedCorrectly != nil)
                }
            }
        }
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Interactive Flip-to-Reveal Scorecard

    private var completionScorecardStage: some View {
        let emerald = LVPalette.emerald(for: colorScheme)
        let total = max(1, resolvedDeck.cards.count)
        let accuracy = Int((Double(firstTryCorrectCount) / Double(total)) * 100.0)
        let nextStep = resolvedDeck.subStep < 3 ? resolvedDeck.subStep + 1 : nil

        return VStack(spacing: 22) {
            LVHeroSpotlightDome(isGold: isGoldSession) {
                HStack {
                    LVEyebrowPill(
                        systemImage: isGoldSession ? "crown.fill" : "checkmark.seal.fill",
                        title: isPracticeMode ? "Practice Complete" : "Step \(resolvedDeck.subStep)/3 Complete",
                        subtitle: topic.title,
                        isGold: isGoldSession
                    )
                    Spacer()
                }
            } hero: {
                VStack(spacing: 12) {
                    Image(systemName: isGoldSession ? "crown.fill" : "checkmark.seal.fill")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(isGoldSession ? LVPalette.gold(for: colorScheme) : emerald)

                    Text(isPracticeMode ? "Workout Complete!" : (isGoldSession ? "Gold Mastery Unlocked!" : "Great Momentum!"))
                        .lvFont(LVTypography.heroPhrase, weight: .bold)

                    HStack(spacing: 12) {
                        LVJewelFlamePill(primaryValue: "+\(earnedXP)", primaryLabel: "XP")
                        LVEyebrowPill(systemImage: "target", title: "\(accuracy)%", subtitle: "Accuracy")
                        if let br = lastXPBreakdown, br.perkBonusXP > 0, let perk = store.playProfile.avatarId.perk {
                            LVEyebrowPill(systemImage: "sparkles", title: "+\(br.perkBonusXP) XP", subtitle: perk.title, isGold: true)
                        } else if bestCombo >= 2 {
                            LVEyebrowPill(systemImage: "bolt.fill", title: "\(bestCombo)x", subtitle: "Best Streak", isGold: true)
                        }
                    }
                }
            }

            if !scorecardItems.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("TAP ANY CARD TO REVEAL SOLUTION")
                        .lvFont(12, weight: .bold)
                        .tracking(1.1)
                        .foregroundStyle(.secondary)

                    LVScorecardGrid(items: scorecardItems)
                }
                .padding(.horizontal, 28)
            }

            HStack(spacing: 14) {
                Button("Back to Path") {
                    onClose()
                }
                .buttonStyle(.plain)
                .lvFont(LVTypography.bodyAndDock, weight: .semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
                .padding(.vertical, 11)
                .background(Capsule().fill(LVPalette.surfaceSubtle(for: colorScheme)))

                if !isPracticeMode, let next = nextStep {
                    Button("Continue to \(next)/3") {
                        onAdvanceSubStep(next)
                    }
                    .buttonStyle(LVPrimaryPillButtonStyle(isGold: next >= 3))
                    .keyboardShortcut(.defaultAction)
                } else {
                    Button("Done") {
                        onClose()
                    }
                    .buttonStyle(LVPrimaryPillButtonStyle(isGold: isGoldSession))
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.bottom, 26)
        }
    }

    // MARK: - Listening Mute Swap

    private func muteListeningAndSwapRemaining() {
        store.mutePlayListeningFor15Minutes()
        withAnimation(liquidSpring) {
            listeningMutedNotice = true
            for idx in currentIndex..<activeQueue.count where activeQueue[idx].requiresListeningAudio {
                let replacement = PlayTemplateEngine.buildFillInTheBlank(
                    topic: topic,
                    builder: topic.builder,
                    seedOffset: idx + 31
                )
                activeQueue[idx] = .fillInTheBlank(id: "\(activeQueue[idx].id)-muted", exercise: replacement)
            }
            prepareCurrentCardState()
        }
        if !isPracticeMode {
            persistMidSessionCheckpoint(advancingPastSolvedCard: false)
        }
    }

    // MARK: - Session Engine & Checkpoint Persistence

    private func loadOrResumeSession() {
        if !isPracticeMode,
           let checkpoint = store.playSessionCheckpoint(lessonId: lesson.id, subStep: deck.subStep),
           !checkpoint.activeQueue.isEmpty {
            activeDeck = checkpoint.deck
            activeQueue = checkpoint.activeQueue
            currentIndex = min(max(0, checkpoint.currentIndex), checkpoint.activeQueue.count - 1)
            mistakeQueue = checkpoint.mistakeQueue
            isReviewingMistakes = checkpoint.isReviewingMistakes
            sessionFinished = false
            resumedFromCheckpoint = true
            scorecardItems = []
            firstTryCorrectCount = checkpoint.firstTryCorrectCount
            firstTryAttemptedIds = Set(checkpoint.firstTryAttemptedIds)
            currentCombo = checkpoint.currentCombo
            bestCombo = checkpoint.bestCombo
            earnedXP = 0
            listeningMutedNotice = false
            prepareCurrentCardState(autoSpeak: true)
            onProgressChanged(sessionProgress)
            return
        }
        startSession(with: deck, clearSavedCheckpoint: false)
    }

    private func startSession(with newDeck: PlayLessonSessionDeck, clearSavedCheckpoint: Bool = false) {
        if clearSavedCheckpoint && !isPracticeMode {
            store.clearPlaySessionCheckpoint(lessonId: lesson.id, subStep: newDeck.subStep)
        }
        activeDeck = newDeck
        activeQueue = newDeck.cards
        currentIndex = 0
        mistakeQueue = []
        isReviewingMistakes = false
        sessionFinished = false
        resumedFromCheckpoint = false
        scorecardItems = []
        firstTryCorrectCount = 0
        firstTryAttemptedIds = []
        currentCombo = 0
        bestCombo = 0
        earnedXP = 0
        comboGuardianUsed = false
        lastXPBreakdown = nil
        listeningMutedNotice = false
        prepareCurrentCardState(autoSpeak: true)
        onProgressChanged(sessionProgress)
    }

    private func makeCheckpointSnapshot(advancingPastSolvedCard: Bool) -> PlaySessionCheckpoint? {
        guard !isPracticeMode, !sessionFinished, !activeQueue.isEmpty else { return nil }

        var savedQueue = activeQueue
        var savedIndex = currentIndex
        var savedMistakes = mistakeQueue
        var savedReviewing = isReviewingMistakes

        if advancingPastSolvedCard {
            if savedIndex + 1 < savedQueue.count {
                savedIndex += 1
            } else if !savedReviewing && !savedMistakes.isEmpty {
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
        return checkpoint.hasMeaningfulProgress ? checkpoint : nil
    }

    private func persistMidSessionCheckpoint(advancingPastSolvedCard: Bool) {
        guard let checkpoint = makeCheckpointSnapshot(advancingPastSolvedCard: advancingPastSolvedCard) else { return }
        store.savePlaySessionCheckpoint(checkpoint)
    }

    private func autoSpeakText(for card: PlayActivityCard) -> String? {
        switch card {
        case .newWordIntro(_, let ex): return ex.spokenTarget
        case .completeChat(_, let ex): return ex.incomingLine
        case .tapWhatYouHear(_, let ex): return ex.spokenTarget
        case .audioCloze(_, let ex): return ex.spokenGerman
        case .listenPickMeaning(_, let ex): return ex.spokenTarget
        case .storyContinuation(_, let ex): return ex.openingTurns.last?.targetText
        default: return nil
        }
    }

    private func scheduleAutoSpeakIfNeeded(for card: PlayActivityCard?) {
        guard let card, let spoken = autoSpeakText(for: card), !spoken.isEmpty else { return }
        let lang = topic.languageId
        DispatchQueue.main.async {
            audio.speak(spoken, languageId: lang)
        }
    }

    private func prepareCurrentCardState(autoSpeak: Bool = false) {
        cardSolvedCorrectly = nil
        cardFeedbackTitle = ""
        cardFeedbackDetail = ""
        selectedChoiceIndex = nil
        peekedTokenIndex = nil
        hoveredTokenIndex = nil
        bankTiles = []
        selectedTiles = []
        lastAppendedTileID = nil
        useKeyboardForTranslate = false
        typedAnswer = ""
        showTypeHint = false
        clozeSlots = []
        matchLeft = []
        matchRight = []
        matchedIds = []
        selectedLeftId = nil
        selectedRightId = nil
        matchWrongPair = false
        matchMistakeCount = 0
        matchResetToken += 1

        guard let card = currentCard else { return }

        switch card {
        case .newWordIntro(_, let ex):
            bankTiles = ex.wordBank.enumerated().map { IndexedWordTile(id: "nw\($0.offset)-\($0.element)", text: $0.element) }
        case .completeChat:
            break
        case .tapWhatYouHear(_, let ex):
            bankTiles = ex.wordBank.enumerated().map { IndexedWordTile(id: "t\($0.offset)-\($0.element)", text: $0.element) }
        case .translateToTarget(_, let ex, let preferKeyboard):
            bankTiles = ex.wordBank.enumerated().map { IndexedWordTile(id: "tr\($0.offset)-\($0.element)", text: $0.element) }
            useKeyboardForTranslate = preferKeyboard
            if preferKeyboard {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                    isTypeFieldFocused = true
                }
            }
        case .sentenceBuilder(_, let ex, _):
            let raw = (ex.targetTokens + ex.distractors)
            let shuffled = PlayTemplateEngine.deterministicShuffle(raw, seed: card.id)
            bankTiles = shuffled.enumerated().map { IndexedWordTile(id: "sb\($0.offset)-\($0.element)", text: $0.element) }
        case .vocabMatch(_, let pairs, _):
            matchLeft = pairs
            matchRight = PlayTemplateEngine.deterministicShuffle(pairs.map(\.id), seed: "\(card.id)-r").compactMap { id in
                pairs.first(where: { $0.id == id })
            }
        case .audioCloze(_, let ex):
            clozeSlots = Array(repeating: nil, count: ex.answers.count)
        case .listenPickMeaning, .storyContinuation, .fillInTheBlank, .spotTheTrap:
            break
        case .activeTypeIt:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                isTypeFieldFocused = true
            }
        }

        if autoSpeak {
            scheduleAutoSpeakIfNeeded(for: card)
        }
    }

    private func canCheckCurrentCard(_ card: PlayActivityCard) -> Bool {
        switch card {
        case .completeChat, .fillInTheBlank, .spotTheTrap, .storyContinuation, .listenPickMeaning:
            return selectedChoiceIndex != nil
        case .newWordIntro, .tapWhatYouHear, .sentenceBuilder:
            return !selectedTiles.isEmpty
        case .translateToTarget:
            return useKeyboardForTranslate
                ? !typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                : !selectedTiles.isEmpty
        case .activeTypeIt:
            return !typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .audioCloze:
            return !clozeSlots.contains(where: { $0 == nil })
        case .vocabMatch:
            return matchedIds.count == matchLeft.count && !matchLeft.isEmpty
        }
    }

    private func evaluateMatchPair() {
        guard let leftId = selectedLeftId, let rightId = selectedRightId else { return }
        if leftId == rightId {
            matchResetToken += 1
            withAnimation(snappySpring) {
                matchedIds.insert(leftId)
                selectedLeftId = nil
                selectedRightId = nil
                matchWrongPair = false
            }
            if matchedIds.count == matchLeft.count, let card = currentCard {
                let outcome = PlayVocabMatchOutcomePolicy.resolve(
                    mistakeCount: matchMistakeCount,
                    targetLanguageName: targetLanguageName
                )
                recordCardOutcome(
                    card: card,
                    isCorrect: outcome.isSolvedCorrectly,
                    countsAsFirstTryPerfect: outcome.countsAsFirstTryPerfect,
                    title: outcome.title,
                    detail: outcome.detail,
                    scorecardTarget: matchLeft.first?.german ?? "",
                    scorecardEnglish: matchLeft.first?.english ?? ""
                )
            }
        } else {
            matchMistakeCount += 1
            matchResetToken += 1
            let token = matchResetToken
            withAnimation(snappySpring) {
                matchWrongPair = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) {
                guard matchResetToken == token else { return }
                withAnimation(snappySpring) {
                    selectedLeftId = nil
                    selectedRightId = nil
                    matchWrongPair = false
                }
            }
        }
    }

    private func checkCurrentCard(_ card: PlayActivityCard) {
        isTypeFieldFocused = false
        switch card {
        case .newWordIntro(_, let ex):
            let built = selectedTiles.map(\.text).joined(separator: " ")
            let expected = ex.expectedEnglishTokens.joined(separator: " ")
            let ok = normalizeCompare(built) == normalizeCompare(expected) || normalizeCompare(built) == normalizeCompare(ex.meaning)
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Spot on!" : "Meaning: \(ex.meaning)",
                detail: ex.grammarTip,
                scorecardTarget: ex.spokenTarget,
                scorecardEnglish: ex.meaning
            )

        case .completeChat(_, let ex):
            let ok = selectedChoiceIndex == ex.correctIndex
            let best = ex.choices[safe: ex.correctIndex] ?? ""
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Natural reply!" : "Best reply: \(best)",
                detail: "\(ex.meaning) · \(ex.grammarTip)",
                scorecardTarget: best,
                scorecardEnglish: ex.meaning
            )

        case .tapWhatYouHear(_, let ex):
            let built = selectedTiles.map(\.text)
            let ok = normalizeCompare(built.joined(separator: isJapanese ? "" : " ")) == normalizeCompare(ex.expectedTargetTokens.joined(separator: isJapanese ? "" : " "))
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Sharp listening!" : "Answer: \(ex.spokenTarget)",
                detail: "\(ex.meaning) · \(ex.grammarTip)",
                scorecardTarget: ex.spokenTarget,
                scorecardEnglish: ex.meaning
            )

        case .fillInTheBlank(_, let ex):
            let ok = selectedChoiceIndex == ex.correctIndex
            let answer = ex.choices[safe: ex.correctIndex] ?? ""
            let sep = isJapanese ? "" : " "
            let full = [ex.beforeBlank, answer, ex.afterBlank].filter { !$0.isEmpty }.joined(separator: sep)
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Grammar locked in!" : "Correct word: \(answer)",
                detail: ex.grammarTip,
                scorecardTarget: full,
                scorecardEnglish: ex.meaning
            )

        case .spotTheTrap(_, let ex):
            let options = orderedTrapOptions(for: ex)
            let ok = selectedChoiceIndex.flatMap { options[safe: $0] } == ex.naturalSentence
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Trap avoided!" : "Natural form: \(ex.naturalSentence)",
                detail: ex.explanation,
                scorecardTarget: ex.naturalSentence,
                scorecardEnglish: topic.title
            )

        case .translateToTarget(_, let ex, _):
            let ok: Bool
            if useKeyboardForTranslate {
                ok = normalizeCompare(typedAnswer) == normalizeCompare(ex.expectedTarget)
            } else {
                let built = selectedTiles.map(\.text).joined(separator: isJapanese ? "" : " ")
                let expected = ex.expectedTargetTokens.joined(separator: isJapanese ? "" : " ")
                ok = normalizeCompare(built) == normalizeCompare(expected) || normalizeCompare(built) == normalizeCompare(ex.expectedTarget)
            }
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Clean translation!" : "Model answer: \(ex.expectedTarget)",
                detail: ex.grammarTip,
                scorecardTarget: ex.expectedTarget,
                scorecardEnglish: ex.promptEnglish
            )

        case .activeTypeIt(_, let ex):
            let ok = normalizeCompare(typedAnswer) == normalizeCompare(ex.expectedTarget)
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Mastered from memory!" : "Almost there!",
                detail: ex.grammarTip,
                scorecardTarget: ex.expectedTarget,
                scorecardEnglish: ex.promptEnglish
            )

        case .storyContinuation(_, let ex):
            let ok = selectedChoiceIndex == ex.correctIndex
            let best = ex.choices[safe: ex.correctIndex] ?? ""
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Story flows naturally!" : "Best continuation: \(best)",
                detail: ex.meaning,
                scorecardTarget: best,
                scorecardEnglish: ex.episodeTitle
            )

        case .listenPickMeaning(_, let ex):
            let ok = selectedChoiceIndex.flatMap { ex.options[safe: $0] } == ex.correctMeaning
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Got it!" : "Meaning: \(ex.correctMeaning)",
                detail: ex.grammarNote,
                scorecardTarget: ex.spokenTarget,
                scorecardEnglish: ex.correctMeaning
            )

        case .audioCloze(_, let ex):
            let ok = zip(clozeSlots, ex.answers).allSatisfy { slot, blank in
                normalizeCompare(slot ?? "") == normalizeCompare(blank)
            }
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Exact match!" : "Full sentence: \(ex.spokenGerman)",
                detail: ex.translation,
                scorecardTarget: ex.spokenGerman,
                scorecardEnglish: ex.translation
            )

        case .sentenceBuilder(_, let ex, _):
            let built = selectedTiles.map(\.text).joined(separator: isJapanese ? "" : " ")
            let expected = ex.targetTokens.joined(separator: isJapanese ? "" : " ")
            let ok = normalizeCompare(built) == normalizeCompare(expected) || normalizeCompare(built) == normalizeCompare(ex.spokenGerman)
            recordCardOutcome(
                card: card,
                isCorrect: ok,
                title: ok ? "Perfect word order!" : "Natural order: \(ex.spokenGerman)",
                detail: ex.grammarTip,
                scorecardTarget: ex.spokenGerman,
                scorecardEnglish: ex.promptEnglish
            )

        case .vocabMatch:
            break
        }
    }

    private func recordCardOutcome(
        card: PlayActivityCard,
        isCorrect: Bool,
        countsAsFirstTryPerfect: Bool? = nil,
        title: String,
        detail: String,
        scorecardTarget: String,
        scorecardEnglish: String
    ) {
        let isFirstTry = firstTryAttemptedIds.insert(card.id).inserted
        let isCleanFirstTry = isFirstTry && (countsAsFirstTryPerfect ?? isCorrect)
        if isCleanFirstTry {
            firstTryCorrectCount += 1
        }

        if isCorrect {
            if countsAsFirstTryPerfect ?? true {
                currentCombo += 1
                bestCombo = max(bestCombo, currentCombo)
            }
            if !scorecardTarget.isEmpty {
                for existing in store.playMistakes(for: topic.languageId)
                where existing.solution.caseInsensitiveCompare(scorecardTarget) == .orderedSame {
                    store.resolvePlayMistake(id: existing.id)
                }
            }
        } else {
            if store.playProfile.avatarId == .silverSentinel && !comboGuardianUsed && currentCombo > 0 {
                // Silver Sentinel Combo Guardian absorbs the first slip once per lesson
                comboGuardianUsed = true
            } else {
                currentCombo = 0
            }
            if !isReviewingMistakes, !mistakeQueue.contains(where: { $0.id == card.id }) {
                mistakeQueue.append(card)
            }
            if !scorecardTarget.isEmpty {
                store.recordPlayMistake(
                    PlayMistakeRecord(
                        languageId: topic.languageId,
                        topicId: topic.id,
                        cefrLevel: topic.level,
                        templateKind: card.templateKindKey,
                        prompt: scorecardEnglish.isEmpty ? topic.title : scorecardEnglish,
                        solution: scorecardTarget,
                        meaning: scorecardEnglish.isEmpty ? topic.title : scorecardEnglish,
                        grammarTip: detail
                    )
                )
            }
        }

        if !scorecardTarget.isEmpty,
           !scorecardItems.contains(where: { $0.solution.caseInsensitiveCompare(scorecardTarget) == .orderedSame }) {
            let meta = cardMeta(for: card)
            scorecardItems.append(
                LVScorecardTileItem(
                    id: card.id,
                    templateTitle: meta.title,
                    promptSummary: scorecardEnglish.isEmpty ? topic.title : scorecardEnglish,
                    solution: scorecardTarget,
                    meaning: scorecardEnglish,
                    wasFirstTryCorrect: isCleanFirstTry
                )
            )
        }

        withAnimation(snappySpring) {
            cardSolvedCorrectly = isCorrect
            cardFeedbackTitle = title
            cardFeedbackDetail = detail
        }
        if !isPracticeMode {
            let checkpoint = makeCheckpointSnapshot(advancingPastSolvedCard: true)
            let signature = card.promptSignature
            DispatchQueue.main.async {
                store.recordPlayCardProgress(checkpoint: checkpoint, seenPrompt: signature)
            }
        }
    }

    private func advanceCard() {
        resumedFromCheckpoint = false
        if currentIndex + 1 < activeQueue.count {
            withAnimation(liquidSpring) {
                currentIndex += 1
                prepareCurrentCardState(autoSpeak: false)
            }
            scheduleAutoSpeakIfNeeded(for: currentCard)
            if !isPracticeMode {
                let checkpoint = makeCheckpointSnapshot(advancingPastSolvedCard: false)
                DispatchQueue.main.async {
                    if let checkpoint {
                        store.savePlaySessionCheckpoint(checkpoint)
                    }
                }
            }
            return
        }

        if !isReviewingMistakes && !mistakeQueue.isEmpty {
            withAnimation(liquidSpring) {
                isReviewingMistakes = true
                activeQueue = mistakeQueue
                mistakeQueue = []
                currentIndex = 0
                prepareCurrentCardState(autoSpeak: false)
            }
            scheduleAutoSpeakIfNeeded(for: currentCard)
            if !isPracticeMode {
                let checkpoint = makeCheckpointSnapshot(advancingPastSolvedCard: false)
                DispatchQueue.main.async {
                    if let checkpoint {
                        store.savePlaySessionCheckpoint(checkpoint)
                    }
                }
            }
            return
        }

        let totalCards = max(1, resolvedDeck.cards.count)
        let accuracy = Int((Double(firstTryCorrectCount) / Double(totalCards)) * 100.0)
        let breakdown: PlayXPAwardBreakdown
        if isPracticeMode {
            breakdown = store.completePracticeSession(
                languageId: topic.languageId,
                cefrLevel: topic.level,
                accuracyPercent: accuracy,
                isMistakesBank: isMistakesBankPractice
            )
        } else {
            store.recordSeenPlayPrompts(resolvedDeck.cards.map(\.promptSignature))
            breakdown = store.completePlaySubLessonWithEconomy(
                lessonId: lesson.id,
                kind: resolvedDeck.lessonKind,
                subStep: resolvedDeck.subStep,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                accuracyPercent: accuracy
            )
        }
        lastXPBreakdown = breakdown
        earnedXP = breakdown.totalXP

        withAnimation(liquidSpring) {
            sessionFinished = true
        }
        onProgressChanged(1.0)
        onSessionCompleted(breakdown.totalXP)
    }

    // MARK: - Keyboard Policy Routing

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        let action = PlaySessionKeyboardPolicy.resolve(
            key: press.key,
            modifiers: press.modifiers,
            card: currentCard,
            sessionFinished: sessionFinished,
            cardSolvedCorrectly: cardSolvedCorrectly,
            isTextInputFocused: isTypeFieldFocused
        )
        switch action {
        case .ignored:
            return .ignored
        case .replayAudio(let spoken):
            audio.speak(spoken, languageId: topic.languageId)
            return .handled
        case .advanceToNextCard:
            advanceCard()
            return .handled
        }
    }

    // MARK: - Helpers

    private func orderedTrapOptions(for ex: SpotTheTrapExercise) -> [String] {
        let pair = [ex.naturalSentence, ex.trapSentence]
        return PlayTemplateEngine.deterministicShuffle(pair, seed: "\(ex.naturalSentence)-\(currentIndex)")
    }

    private func normalizeCompare(_ text: String) -> String {
        let lowered = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "。", with: "")
            .replacingOccurrences(of: "、", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "!", with: "")
            .replacingOccurrences(of: "?", with: "")
            .replacingOccurrences(of: "？", with: "")
            .replacingOccurrences(of: "！", with: "")
        return lowered
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: isJapanese ? "" : " ")
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

private extension PlayActivityCard {
    var templateKindKey: String {
        switch self {
        case .newWordIntro: return "newWordIntro"
        case .completeChat: return "completeChat"
        case .tapWhatYouHear: return "tapWhatYouHear"
        case .fillInTheBlank: return "fillInTheBlank"
        case .spotTheTrap: return "spotTheTrap"
        case .vocabMatch: return "vocabMatch"
        case .translateToTarget: return "translateToTarget"
        case .activeTypeIt: return "activeTypeIt"
        case .storyContinuation: return "storyContinuation"
        case .listenPickMeaning: return "listenPickMeaning"
        case .audioCloze: return "audioCloze"
        case .sentenceBuilder: return "sentenceBuilder"
        }
    }
}

/// Crisp 1.5pt dotted/solid underline scoped strictly to its overlay's width (zero FlowLayout expansion).
private struct LVTokenUnderline: View {
    let color: Color
    let isSolid: Bool

    var body: some View {
        GeometryReader { geo in
            Path { path in
                let y = geo.size.height / 2
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: geo.size.width, y: y))
            }
            .stroke(
                color,
                style: StrokeStyle(
                    lineWidth: isSolid ? 2.0 : 1.5,
                    lineCap: .round,
                    dash: isSolid ? [] : [2.5, 4.0]
                )
            )
        }
        .frame(height: 2)
    }
}
