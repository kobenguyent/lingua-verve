import SwiftUI
import LinguaVerveCore

/// 100% Free Practice Hub (Mistakes Bank, Listen-Only Workout, Searchable Words Bank, Stories Library).
/// Built exclusively with `LVDesignSystem` Liquid Glass primitives.
public struct PlayPracticeHubView: View {
    @Bindable var store: CurriculumStore
    @Binding public var isFocusSessionActive: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let audio = NativeAudioEngine.shared

    @State private var searchQuery: String = ""
    @State private var activePracticeSheet: PracticeSessionLaunch? = nil
    @State private var activeStoryLaunch: PlayActivitySelection? = nil
    @State private var toastMessage: String? = nil

    private struct PracticeSessionLaunch: Identifiable {
        let id = UUID()
        let title: String
        let topic: PlayTopicUnit
        let deck: PlayLessonSessionDeck
    }

    public init(store: CurriculumStore, isFocusSessionActive: Binding<Bool> = .constant(false)) {
        self.store = store
        self._isFocusSessionActive = isFocusSessionActive
    }

    private var mistakes: [PlayMistakeRecord] {
        store.playMistakes(for: store.courseLanguageId)
    }

    private var levelTopics: [PlayTopicUnit] {
        store.playTopics(for: store.courseLevel)
    }

    private var activeTopic: PlayTopicUnit? {
        let activeNum = store.activePlayTopicNumber(for: store.courseLevel)
        return levelTopics.first(where: { $0.topicNumber == activeNum }) ?? levelTopics.first
    }

    private var vocabularyItems: [(id: String, target: String, english: String, topicTitle: String)] {
        var results: [(id: String, target: String, english: String, topicTitle: String)] = []
        var seen: Set<String> = []
        for topic in levelTopics {
            for pair in topic.matchPairs {
                let key = pair.german.lowercased()
                guard seen.insert(key).inserted else { continue }
                results.append((id: "\(topic.id)-\(pair.id)", target: pair.german, english: pair.english, topicTitle: topic.title))
            }
        }
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return Array(results.prefix(40)) }
        return results.filter {
            $0.target.lowercased().contains(q) || $0.english.lowercased().contains(q) || $0.topicTitle.lowercased().contains(q)
        }
    }

    public var body: some View {
        ZStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    headerBanner

                    if let toastMessage {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(LVPalette.emerald(for: colorScheme))
                            Text(toastMessage)
                                .lvFont(14, weight: .semibold)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                .fill(LVPalette.emerald(for: colorScheme).opacity(0.12))
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    // 2-Column Primary Workout Cards (Mistakes Bank + Listen-Only Workout)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 18)], spacing: 18) {
                        mistakesBankCard
                        listenOnlyWorkoutCard
                    }

                    // Stories Library Strip
                    storiesLibrarySection

                    // Searchable Words Bank
                    wordsBankSection
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 28)
                .frame(maxWidth: 1200, alignment: .topLeading)
                .frame(maxWidth: .infinity)
            }

            // Full-bleed Focus Mode for Practice Drills
            if let launch = activePracticeSheet {
                practiceFocusView(launch)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
                    .zIndex(100)
            }

            // Full-bleed Focus Mode for Stories Library
            if let selection = activeStoryLaunch {
                PlayStoryAndQuestView(
                    store: store,
                    topic: selection.topic,
                    lesson: selection.lesson,
                    initialSubStep: 1,
                    onEarnedXP: { gained in
                        flashToast("+\(gained) XP · Story episode completed!")
                    },
                    onDismiss: {
                        withAnimation(reduceMotion ? .none : LVMotion.popoverClose) {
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
        .onChange(of: activePracticeSheet != nil || activeStoryLaunch != nil) { _, active in
            isFocusSessionActive = active
        }
        .onDisappear {
            isFocusSessionActive = false
        }
    }

    // MARK: - Header

    private var headerBanner: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Free Unlimited Review & Audio Drills")
                .lvFont(LVTypography.storyHeading, weight: .bold)
            Text("Drill saved mistakes, sharpen listening comprehension, and explore stories across \(LearningLanguage.from(store.courseLanguageId).name) \(store.courseLevel.rawValue).")
                .lvFont(14.5, weight: .regular)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Mistakes Bank Card

    private var mistakesBankCard: some View {
        let danger = LVPalette.danger(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)

        return LVGlassCard(cornerRadius: LVRadius.panel, contentPadding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    LVEyebrowPill(
                        systemImage: "arrow.triangle.2.circlepath",
                        title: "Mistakes Bank",
                        subtitle: mistakes.isEmpty ? "All clear" : "\(mistakes.count) saved"
                    )
                    Spacer()
                    if !mistakes.isEmpty {
                        Button("Clear") {
                            withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                                store.clearPlayMistakes(for: store.courseLanguageId)
                            }
                        }
                        .buttonStyle(.plain)
                        .lvFont(13, weight: .semibold)
                        .foregroundStyle(.secondary)
                    }
                }

                if mistakes.isEmpty {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(emerald)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Zero active mistakes")
                                .lvFont(LVTypography.tileAndChoice, weight: .semibold)
                            Text("Any missed card from Play Path lessons is automatically saved here for instant targeted review.")
                                .lvFont(13.5, weight: .regular)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 8)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(mistakes.prefix(3)) { item in
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(danger.opacity(0.75))
                                    .frame(width: 6, height: 6)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.solution)
                                        .lvFont(15, weight: .semibold)
                                    Text(item.meaning)
                                        .lvFont(13, weight: .regular)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                LVSpeakerButton(style: .inline, isSpeaking: audio.currentlySpeakingText == item.solution) {
                                    audio.speak(item.solution, languageId: store.courseLanguageId)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(LVPalette.surfaceSubtle(for: colorScheme))
                            )
                        }
                    }
                }

                Spacer(minLength: 4)

                Button {
                    launchMistakesDrill()
                } label: {
                    Label(mistakes.isEmpty ? "No Mistakes to Drill" : "Review \(min(8, mistakes.count)) Mistakes", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LVPrimaryPillButtonStyle(isGold: false))
                .disabled(mistakes.isEmpty)
                .opacity(mistakes.isEmpty ? 0.45 : 1.0)
            }
        }
    }

    // MARK: - Listen-Only Workout Card

    private var listenOnlyWorkoutCard: some View {
        let sky = LVPalette.sapphire(for: colorScheme)

        return LVGlassCard(cornerRadius: LVRadius.panel, contentPadding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    LVEyebrowPill(
                        systemImage: "headphones",
                        title: "Listen-Only Workout",
                        subtitle: "6 audio cards"
                    )
                    Spacer()
                    if store.isPlayListeningMuted() {
                        Button("Unmute Audio") {
                            store.unmutePlayListening()
                            flashToast("Listening exercises re-enabled.")
                        }
                        .buttonStyle(.plain)
                        .lvFont(12.5, weight: .semibold)
                        .foregroundStyle(sky)
                    }
                }

                Text("Train your ear with 6 rapid audio-first cards drawn directly from your current \(store.courseLevel.rawValue) topics.")
                    .lvFont(14.5, weight: .regular)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let topic = activeTopic {
                    HStack(spacing: 8) {
                        Image(systemName: "waveform")
                            .foregroundStyle(sky)
                        Text("Focus: \(topic.subStage) · \(topic.title)")
                            .lvFont(13.5, weight: .semibold)
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(sky.opacity(0.10))
                    )
                }

                Spacer(minLength: 4)

                Button {
                    launchListenOnlyWorkout()
                } label: {
                    Label("Start Listen Workout", systemImage: "speaker.wave.2.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LVPrimaryPillButtonStyle(isGold: false))
                .disabled(levelTopics.isEmpty)
            }
        }
    }

    // MARK: - Stories Library

    private var storiesLibrarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Stories Library · \(store.courseLevel.rawValue)")
                    .lvFont(LVTypography.sectionTitle, weight: .bold)
                Spacer()
                Text("\(levelTopics.count) episodes")
                    .lvFont(13.5, weight: .medium, monospacedDigits: true)
                    .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(levelTopics.prefix(8)) { topic in
                        if let storyLesson = topic.lessons.first(where: { $0.kind == .storyEpisode }) {
                            Button {
                                activeStoryLaunch = PlayActivitySelection(topic: topic, lesson: storyLesson, initialSubStep: 1)
                            } label: {
                                LVGlassCard(cornerRadius: LVRadius.domeInner, contentPadding: 16) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack {
                                            Text(topic.subStage)
                                                .lvFont(11.5, weight: .bold, monospacedDigits: true)
                                                .foregroundStyle(LVPalette.flameAmber(for: colorScheme))
                                            Spacer()
                                            Image(systemName: "book.pages.fill")
                                                .font(.system(size: 13))
                                                .foregroundStyle(LVPalette.flameAmber(for: colorScheme))
                                        }
                                        Text(topic.story.title)
                                            .lvFont(16, weight: .bold)
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                        Text(topic.story.locationTag)
                                            .lvFont(13, weight: .medium)
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(width: 210, alignment: .leading)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - Searchable Words Bank

    private var wordsBankSection: some View {
        LVGlassCard(cornerRadius: LVRadius.panel, contentPadding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Text("Words Bank")
                        .lvFont(LVTypography.sectionTitle, weight: .bold)
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Search \(LearningLanguage.from(store.courseLanguageId).name) or English...", text: $searchQuery)
                            .textFieldStyle(.plain)
                            .lvFont(14, weight: .medium)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .frame(maxWidth: 280)
                    .background(
                        Capsule(style: .continuous)
                            .fill(LVPalette.surfaceSubtle(for: colorScheme))
                            .overlay(Capsule(style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                    )
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 10)], spacing: 10) {
                    ForEach(vocabularyItems, id: \.id) { entry in
                        HStack(spacing: 10) {
                            LVSpeakerButton(style: .inline, isSpeaking: audio.currentlySpeakingText == entry.target) {
                                audio.speak(entry.target, languageId: store.courseLanguageId)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.target)
                                    .lvFont(15.5, weight: .semibold)
                                    .foregroundStyle(.primary)
                                Text(entry.english)
                                    .lvFont(13.5, weight: .regular)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: LVRadius.tile, style: .continuous)
                                .fill(LVPalette.surfaceSubtle(for: colorScheme))
                        )
                    }
                }
            }
        }
    }

    // MARK: - Sheet Launchers

    private func launchMistakesDrill() {
        guard let topic = activeTopic else { return }
        let deck = PlayTemplateEngine.buildMistakesDrillDeck(
            mistakes: mistakes,
            languageId: store.courseLanguageId,
            cefrLevel: store.courseLevel
        )
        guard !deck.cards.isEmpty else { return }
        activePracticeSheet = PracticeSessionLaunch(title: "Mistakes Drill", topic: topic, deck: deck)
    }

    private func launchListenOnlyWorkout() {
        guard let topic = activeTopic else { return }
        let deck = PlayTemplateEngine.buildListenOnlyDeck(
            topics: levelTopics,
            languageId: store.courseLanguageId,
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
            subtitle: "Practice Hub",
            kind: .audioCloze
        )
        let closePractice = {
            withAnimation(reduceMotion ? .none : LVMotion.popoverClose) {
                activePracticeSheet = nil
            }
        }
        return VStack(spacing: 0) {
            HStack {
                Button {
                    closePractice()
                } label: {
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
                                flashToast("+\(gained) XP · \(launch.title) completed!")
                            },
                            onAdvanceSubStep: { _ in },
                            onClose: {
                                closePractice()
                            }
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
        .background(practiceFocusBackdropColor)
        .trackLearningSession(
            store: store,
            activity: .playPath,
            languageId: launch.topic.languageId,
            cefrLevel: launch.topic.level
        )
        #if os(macOS)
        .onExitCommand {
            closePractice()
        }
        #endif
    }

    private var practiceFocusBackdropColor: Color {
        if colorScheme == .dark {
            return Color(red: 0.11, green: 0.115, blue: 0.125)
        }
        #if os(macOS)
        return Color(nsColor: .windowBackgroundColor)
        #else
        return Color(uiColor: .systemGroupedBackground)
        #endif
    }

    private func flashToast(_ message: String) {
        withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
            toastMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
            withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                if toastMessage == message { toastMessage = nil }
            }
        }
    }
}
