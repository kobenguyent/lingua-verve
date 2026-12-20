import SwiftUI
import LinguaVerveCore

/// Active lesson launch target for the playful learning sheets.
public struct PlayActivitySelection: Identifiable, Hashable {
    public let id: String
    public let topic: PlayTopicUnit
    public let lesson: PlayLessonNode
    public let initialSubStep: Int

    public init(topic: PlayTopicUnit, lesson: PlayLessonNode, initialSubStep: Int = 1) {
        self.id = "\(topic.id)::\(lesson.id)::\(initialSubStep)"
        self.topic = topic
        self.lesson = lesson
        self.initialSubStep = min(3, max(1, initialSubStep))
    }
}

/// Multi-Topic German A1–C2 Stepping-Stone Journey Path (12 Topics × 6 Lessons per Level).
public struct PlayfulPathNativeView: View {
    @Bindable var store: CurriculumStore
    @Binding public var workspaceMode: CourseWorkspaceMode
    public var showEmbeddedHud: Bool
    public var onOpenProfile: () -> Void
    public var onOpenLeague: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedTopicFilter: Int? = nil // nil = All 12 Topics
    @State private var expandedTopicId: String? = nil
    @State private var visibleTopicNumber: Int = 1
    @State private var showScrollToActiveButton: Bool = false
    @State private var showTopicPickerPopover: Bool = false
    @State private var showCourseMenuPopover: Bool = false
    @State private var showGoalsPopover: Bool = false
    @State private var scrollTargetID: String? = nil
    @State private var guidebookTopic: PlayTopicUnit? = nil
    @State private var activeActivity: PlayActivitySelection? = nil
    private final class StreamScrollTracker {
        var currentOffset: CGFloat = 0
        var popoverOpenOffset: CGFloat = 0
        var cachedTopicCount: Int = -1
        var cachedLevelUnlocked: Bool? = nil
        var cachedAnchors: [(topicNumber: Int, y: CGFloat)] = []
        var cachedActiveTopicNum: Int = 1
        var cachedCompletedCount: Int = -1
        var cachedCourseLevel: CEFRLevel? = nil
    }
    @State private var popoverLessonId: String? = nil
    @State private var scrollTracker = StreamScrollTracker()
    @State private var jumpTestTarget: PlayJumpTestTarget? = nil
    @State private var bannerMessage: String? = nil
    @State private var showAISettingsSheet: Bool = false

    public init(
        store: CurriculumStore,
        workspaceMode: Binding<CourseWorkspaceMode> = .constant(.playPath),
        showEmbeddedHud: Bool = true,
        onOpenProfile: @escaping () -> Void,
        onOpenLeague: @escaping () -> Void
    ) {
        self.store = store
        self._workspaceMode = workspaceMode
        self.showEmbeddedHud = showEmbeddedHud
        self.onOpenProfile = onOpenProfile
        self.onOpenLeague = onOpenLeague
    }

    private var isAnySheetPresented: Bool {
        activeActivity != nil || guidebookTopic != nil || jumpTestTarget != nil || showAISettingsSheet
    }

    private var isFocusOverlayActive: Bool {
        activeActivity != nil || jumpTestTarget != nil
    }

    private var levelTopics: [PlayTopicUnit] {
        store.playTopics(for: store.courseLevel)
    }

    private var isCurrentLevelUnlocked: Bool {
        store.isPlayLevelUnlocked(store.courseLevel)
    }

    private var visibleTopics: [PlayTopicUnit] {
        guard let num = selectedTopicFilter else { return levelTopics }
        return levelTopics.filter { $0.topicNumber == num }
    }

    private func syncExpandedTopicToActive(for level: CEFRLevel) {
        guard store.isPlayLevelUnlocked(level) else {
            expandedTopicId = nil
            return
        }
        let topics = store.playTopics(for: level)
        let activeNum = store.activePlayTopicNumber(for: level)
        if let active = topics.first(where: { $0.topicNumber == activeNum }) {
            expandedTopicId = active.id
        } else {
            expandedTopicId = topics.first?.id
        }
    }

    public var body: some View {
        GeometryReader { layoutGeo in
            let showDockedGoalsRail = !showEmbeddedHud && layoutGeo.size.width >= 940

            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    // Dedicated 54pt Pinned Sub-Header (Zero Scroll Overlap)
                    if showEmbeddedHud {
                        playHudBar
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                    } else {
                        shellBTopHUD(showGoalsButton: !showDockedGoalsRail)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background {
                                ZStack {
                                    Rectangle().fill(.ultraThinMaterial)
                                    Rectangle().fill(
                                        colorScheme == .dark
                                            ? Color.white.opacity(0.025)
                                            : Color.white.opacity(0.40)
                                    )
                                }
                            }
                            .overlay(alignment: .bottom) {
                                Rectangle()
                                    .fill(LVPalette.hairline(for: colorScheme))
                                    .frame(height: 1)
                            }
                    }

                    // Transient XP / Chest Celebration Toast
                    if let message = bannerMessage {
                        HStack(spacing: 10) {
                            AnimatedXPGemEmblem(size: 16)
                            Text(message)
                                .lvFont(14, weight: .semibold)
                                .foregroundStyle(.primary)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .frame(maxWidth: 680)
                        .background(
                            Capsule(style: .continuous)
                                .fill(.ultraThinMaterial)
                                .overlay(Capsule(style: .continuous).fill(LVPalette.skyGlow(for: colorScheme).opacity(0.14)))
                                .overlay(Capsule(style: .continuous).strokeBorder(LVPalette.skyGlow(for: colorScheme).opacity(0.35), lineWidth: 1))
                        )
                        .padding(.top, 10)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    // Layout 2 — Framed Bento Island Grid (Zero Overlap, Balanced Right Quests + League Stack)
                    HStack(alignment: .top, spacing: 18) {
                        continuousCelestialViewport(hasDockedRightRail: false)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if showDockedGoalsRail {
                            ScrollView(.vertical, showsIndicators: false) {
                                VStack(spacing: 16) {
                                    PlayPathNextMilestoneRailCard(store: store) {
                                        let activeNum = store.activePlayTopicNumber(for: store.courseLevel)
                                        scrollTargetID = "topic-anchor-\(activeNum)"
                                        if let target = levelTopics.first(where: { $0.topicNumber == activeNum }) {
                                            expandedTopicId = target.id
                                        }
                                    }
                                    bentoDailyQuestsCard
                                    bentoLeagueCard
                                }
                                .padding(.bottom, 16)
                            }
                            .scrollClipDisabled()
                            .frame(width: 364)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 16)
                    .padding(.bottom, 18)
                    .frame(maxWidth: 1240, maxHeight: .infinity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .opacity(isFocusOverlayActive ? 0 : 1)
                .allowsHitTesting(!isFocusOverlayActive)

                // Tap-outside scrim to smoothly close anchored HUD popovers
                if showCourseMenuPopover || (!showDockedGoalsRail && showGoalsPopover) {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(reduceMotion ? .none : LVMotion.popoverClose) {
                                showCourseMenuPopover = false
                                showGoalsPopover = false
                            }
                        }
                        .zIndex(20)
                }

                // Anchored Popover Layer (Course Menu + Compact Goals Popover)
                HStack(alignment: .top) {
                    if showCourseMenuPopover {
                        shellBCourseMenuPopover
                            .transition(LVMotion.popoverTransition(anchor: .topLeading, reduceMotion: reduceMotion))
                    }
                    Spacer(minLength: 0)
                    if !showDockedGoalsRail && showGoalsPopover {
                        shellBGoalsPopover
                            .transition(LVMotion.popoverTransition(anchor: .topTrailing, reduceMotion: reduceMotion))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 60)
                .zIndex(30)

                // Full-bleed Focus Mode Lesson Stage (covers entire workspace edge-to-edge — zero modal clutter)
                if let selection = activeActivity {
                    activityDestination(for: selection) {
                        withAnimation(reduceMotion ? .none : LVMotion.popoverClose) {
                            activeActivity = nil
                        }
                    }
                    .id(selection.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(LVMotion.stageOverlayTransition(reduceMotion: reduceMotion))
                    .zIndex(100)
                }

                // Full-bleed Focus Mode Checkpoint / Placement Test Stage
                if let target = jumpTestTarget {
                    PlayJumpTestSheetView(store: store, target: target) { gainedXP in
                        withAnimation(reduceMotion ? .none : LVMotion.liquidMorph) {
                            switch target {
                            case .level(let level):
                                store.courseLevel = level
                                selectedTopicFilter = nil
                                syncExpandedTopicToActive(for: level)
                                flashBanner("+\(gainedXP) XP · CEFR \(level.rawValue) unlocked!")
                            case .topic(let topic):
                                selectedTopicFilter = nil
                                expandedTopicId = topic.id
                                flashBanner("+\(gainedXP) XP · \(topic.subStage) Topic \(topic.topicNumber) unlocked!")
                            }
                        }
                    } onDismiss: {
                        withAnimation(reduceMotion ? .none : LVMotion.popoverClose) {
                            jumpTestTarget = nil
                        }
                    }
                    .id(target.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(LVMotion.stageOverlayTransition(reduceMotion: reduceMotion))
                    .zIndex(110)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .sheet(item: $guidebookTopic) { topic in
            TopicGuidebookSheetView(topic: topic, store: store, totalTopicsInLevel: max(1, levelTopics.count))
                .trackLearningSession(store: store, activity: .playPath, languageId: topic.languageId, cefrLevel: topic.level)
                .applyAppFontScale(store)
        }
        .sheet(isPresented: $showAISettingsSheet) {
            AIProviderSheetView(store: store)
                .applyAppFontScale(store)
        }
        .onAppear {
            if expandedTopicId == nil {
                syncExpandedTopicToActive(for: store.courseLevel)
            }
            visibleTopicNumber = store.activePlayTopicNumber(for: store.courseLevel)
            store.scheduleCloudSync()
        }
        .onChange(of: store.courseLevel) { _, newLevel in
            popoverLessonId = nil
            syncExpandedTopicToActive(for: newLevel)
            let targetNum = store.isPlayLevelUnlocked(newLevel) ? store.activePlayTopicNumber(for: newLevel) : 1
            visibleTopicNumber = targetNum
            scrollTargetID = "topic-anchor-\(targetNum)"
        }
        .onChange(of: store.courseLanguageId) { _, _ in
            popoverLessonId = nil
            selectedTopicFilter = nil
            syncExpandedTopicToActive(for: store.courseLevel)
            let targetNum = store.isPlayLevelUnlocked(store.courseLevel) ? store.activePlayTopicNumber(for: store.courseLevel) : 1
            visibleTopicNumber = targetNum
            scrollTargetID = "topic-anchor-\(targetNum)"
        }
    }

    @ViewBuilder
    private func activityDestination(for selection: PlayActivitySelection, onDismiss: @escaping () -> Void) -> some View {
        switch selection.lesson.kind {
        case .sentenceBuilder, .vocabBlitz, .audioCloze:
            PlayMiniGameView(
                store: store,
                topic: selection.topic,
                lesson: selection.lesson,
                initialSubStep: selection.initialSubStep,
                onEarnedXP: { gained in
                    handleLessonCompletionCelebration(topic: selection.topic, lesson: selection.lesson, gained: gained)
                },
                onDismiss: onDismiss
            )
        case .storyEpisode, .bossQuest:
            PlayStoryAndQuestView(
                store: store,
                topic: selection.topic,
                lesson: selection.lesson,
                initialSubStep: selection.initialSubStep,
                onEarnedXP: { gained in
                    handleLessonCompletionCelebration(topic: selection.topic, lesson: selection.lesson, gained: gained)
                },
                onDismiss: onDismiss
            )
        case .bonusChest:
            EmptyView()
        }
    }

    private func handleLessonCompletionCelebration(topic: PlayTopicUnit, lesson: PlayLessonNode, gained: Int) {
        if store.isPlayTopicCompleted(topic) {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
                syncExpandedTopicToActive(for: topic.level)
            }
            if topic.topicNumber < 12 {
                flashBanner("+\(gained) XP · Topic \(topic.topicNumber) mastered! Topic \(topic.topicNumber + 1) is now unlocked.")
            } else {
                flashBanner("+\(gained) XP · CEFR \(topic.level.rawValue) mastered! Next CEFR level unlocked.")
            }
        } else {
            flashBanner("+\(gained) XP · \(lesson.title) completed!")
        }
    }

    // MARK: - Shell B Immersive HUD (Floating Liquid Glass Overlays)

    private var currentVisibleTopic: PlayTopicUnit? {
        levelTopics.first(where: { $0.topicNumber == visibleTopicNumber }) ?? levelTopics.first
    }

    private var currentLanguageCode: String {
        switch LearningLanguage.normalize(store.courseLanguageId) {
        case "german": return "DE"
        case "french": return "FR"
        case "japanese": return "JA"
        default: return "EN"
        }
    }

    private func shellBTopHUD(showGoalsButton: Bool) -> some View {
        let mistakesCount = store.playMistakes(for: store.courseLanguageId).count
        let streakCount = max(store.studyStreak(), store.playProfile.currentStreak)
        let emerald = LVPalette.emerald(for: colorScheme)

        return ViewThatFits(in: .horizontal) {
            // Wide macOS / iPadOS: Layout 2 Pinned Sub-Header (DE ▾ + inline A1-C2 | Centered Segmented | Streak + Profile)
            ZStack {
                HStack(spacing: 10) {
                    HStack(spacing: 5) {
                        Button {
                            let opening = !showCourseMenuPopover
                            withAnimation(reduceMotion ? .none : (opening ? LVMotion.popoverOpen : LVMotion.popoverClose)) {
                                showGoalsPopover = false
                                showCourseMenuPopover = opening
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(currentLanguageCode)
                                    .lvFont(12.5, weight: .bold)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.secondary)
                                    .rotationEffect(.degrees(showCourseMenuPopover ? 180 : 0))
                            }
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(LVPalette.surfaceSubtle(for: colorScheme))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .strokeBorder(showCourseMenuPopover ? emerald.opacity(0.55) : LVPalette.hairline(for: colorScheme), lineWidth: 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)

                        ForEach(CEFRLevel.allCases) { level in
                            let selected = store.courseLevel == level
                            let unlocked = store.isPlayLevelUnlocked(level)
                            Button {
                                withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                                    store.courseLevel = level
                                    selectedTopicFilter = nil
                                }
                            } label: {
                                Text(level.rawValue)
                                    .lvFont(12, weight: .bold)
                                    .foregroundStyle(selected ? Color.white : (unlocked ? .primary : .secondary))
                                    .padding(.horizontal, 9.5)
                                    .padding(.vertical, 5.5)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(selected ? emerald : LVPalette.surfaceSubtle(for: colorScheme))
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .strokeBorder(selected ? Color.clear : LVPalette.hairline(for: colorScheme), lineWidth: 1)
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Spacer(minLength: 10)

                    HStack(spacing: 8) {
                        LVJewelFlamePill(
                            primaryValue: "\(streakCount)d",
                            primaryLabel: "",
                            secondaryXP: store.playProfile.totalXP
                        )
                        if showGoalsButton {
                            shellBGoalsButton
                        } else {
                            Button(action: onOpenProfile) {
                                HStack(spacing: 6) {
                                    PlayAvatarCrestView(
                                        avatarId: store.playProfile.avatarId,
                                        frameId: store.playProfile.avatarFrameId,
                                        size: 22
                                    )
                                    Text(store.displayLearnerName)
                                        .lvFont(13, weight: .semibold)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                }
                                .padding(.leading, 6)
                                .padding(.trailing, 12)
                                .padding(.vertical, 5.5)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(LVPalette.surfaceSubtle(for: colorScheme))
                                        .overlay(Capsule(style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                LVSegmentedControl(
                    options: [
                        LVSegmentedOption(id: CourseWorkspaceMode.playPath, title: "Play Path", systemImage: "sparkles"),
                        LVSegmentedOption(id: CourseWorkspaceMode.practice, title: "Practice", badgeCount: mistakesCount > 0 ? mistakesCount : nil),
                        LVSegmentedOption(id: CourseWorkspaceMode.classic, title: "Classic")
                    ],
                    selection: $workspaceMode
                )
            }

            // Compact iOS / split-view fallback: Clean 2-row sub-header
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    shellBCoursePillButton
                    Spacer(minLength: 4)
                    if showGoalsButton {
                        shellBGoalsButton
                    }
                }
                LVSegmentedControl(
                    options: [
                        LVSegmentedOption(id: CourseWorkspaceMode.playPath, title: "Play Path", systemImage: "sparkles"),
                        LVSegmentedOption(id: CourseWorkspaceMode.practice, title: "Practice", badgeCount: mistakesCount > 0 ? mistakesCount : nil),
                        LVSegmentedOption(id: CourseWorkspaceMode.classic, title: "Classic")
                    ],
                    selection: $workspaceMode
                )
            }
        }
    }

    private var shellBCoursePillButton: some View {
        let emerald = LVPalette.emerald(for: colorScheme)
        let topicTitle = currentVisibleTopic?.title ?? "Topic \(visibleTopicNumber)"
        let subStage = currentVisibleTopic?.subStage ?? store.courseLevel.rawValue

        return Button {
            let opening = !showCourseMenuPopover
            withAnimation(reduceMotion ? .none : (opening ? LVMotion.popoverOpen : LVMotion.popoverClose)) {
                showGoalsPopover = false
                showCourseMenuPopover = opening
            }
        } label: {
            HStack(spacing: 8) {
                Text("\(currentLanguageCode) · \(subStage)")
                    .lvFont(12.5, weight: .bold, monospacedDigits: true)
                    .foregroundStyle(emerald)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Capsule(style: .continuous).fill(emerald.opacity(0.16)))

                Text(topicTitle)
                    .lvFont(LVTypography.eyebrowAndPill, weight: .semibold)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(showCourseMenuPopover ? 180 : 0))
            }
            .padding(.leading, 7)
            .padding(.trailing, 13)
            .padding(.vertical, 6)
            .background(
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule(style: .continuous).fill(LVPalette.surfaceSubtle(for: colorScheme)))
                    .overlay(Capsule(style: .continuous).strokeBorder(showCourseMenuPopover ? emerald.opacity(0.45) : LVPalette.hairline(for: colorScheme), lineWidth: 1))
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.08), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var shellBGoalsButton: some View {
        let sky = LVPalette.sapphire(for: colorScheme)
        return Button {
            let opening = !showGoalsPopover
            withAnimation(reduceMotion ? .none : (opening ? LVMotion.popoverOpen : LVMotion.popoverClose)) {
                showCourseMenuPopover = false
                showGoalsPopover = opening
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "target")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(showGoalsPopover ? sky : .secondary)
                Text("Goals")
                    .lvFont(LVTypography.eyebrowAndPill, weight: .semibold)
                    .foregroundStyle(.primary)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule(style: .continuous).fill(LVPalette.surfaceSubtle(for: colorScheme)))
                    .overlay(Capsule(style: .continuous).strokeBorder(showGoalsPopover ? sky.opacity(0.50) : LVPalette.hairline(for: colorScheme), lineWidth: 1))
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.08), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var shellBCourseMenuPopover: some View {
        let emerald = LVPalette.emerald(for: colorScheme)
        let sky = LVPalette.sapphire(for: colorScheme)
        let languages: [(id: String, flag: String, code: String)] = [
            ("english", "🇬🇧", "EN"),
            ("german", "🇩🇪", "DE"),
            ("french", "🇫🇷", "FR"),
            ("japanese", "🇯🇵", "JA")
        ]
        let langCols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 4)
        let levelCols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 6)

        return LVGlassCard(cornerRadius: LVRadius.panel, contentPadding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                // Language Segmented Rail (4 equal columns)
                VStack(alignment: .leading, spacing: 7) {
                    Text("LANGUAGE")
                        .lvFont(11, weight: .bold)
                        .tracking(1.1)
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: langCols, spacing: 6) {
                        ForEach(languages, id: \.id) { lang in
                            let selected = LearningLanguage.normalize(store.courseLanguageId) == lang.id
                            Button {
                                withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                                    store.courseLanguageId = lang.id
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Text(lang.flag)
                                        .font(.system(size: 13))
                                    Text(lang.code)
                                        .lvFont(13, weight: selected ? .bold : .semibold)
                                        .lineLimit(1)
                                }
                                .foregroundStyle(selected ? Color.white : .primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(selected ? sky : Color.clear)
                                        .shadow(color: selected ? sky.opacity(0.32) : .clear, radius: 6, y: 2)
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(LVPalette.surfaceSubtle(for: colorScheme))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                            )
                    )
                }

                // CEFR A1-C2 Equal 6-Column Grid (zero line wrapping)
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("CEFR LEVEL")
                            .lvFont(11, weight: .bold)
                            .tracking(1.1)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(store.isPlayLevelUnlocked(store.courseLevel) ? "Unlocked" : "Jump Test Ready")
                            .lvFont(11, weight: .semibold)
                            .foregroundStyle(store.isPlayLevelUnlocked(store.courseLevel) ? emerald : LVPalette.flameAmber(for: colorScheme))
                    }

                    LazyVGrid(columns: levelCols, spacing: 6) {
                        ForEach(CEFRLevel.allCases) { level in
                            let selected = store.courseLevel == level
                            let unlocked = store.isPlayLevelUnlocked(level)
                            Button {
                                withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                                    store.courseLevel = level
                                    selectedTopicFilter = nil
                                }
                            } label: {
                                VStack(spacing: 2) {
                                    Text(level.rawValue)
                                        .lvFont(13, weight: .bold)
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                    if !unlocked {
                                        Image(systemName: "lock.fill")
                                            .font(.system(size: 8.5, weight: .semibold))
                                            .opacity(0.75)
                                    } else {
                                        Circle()
                                            .fill(selected ? Color.white.opacity(0.85) : emerald.opacity(0.75))
                                            .frame(width: 4, height: 4)
                                    }
                                }
                                .foregroundStyle(selected ? Color.white : (unlocked ? .primary : .secondary))
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(selected ? emerald : LVPalette.surfaceSubtle(for: colorScheme))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .strokeBorder(
                                                    selected ? Color.white.opacity(0.28) : LVPalette.hairline(for: colorScheme),
                                                    lineWidth: 1
                                                )
                                        )
                                        .shadow(color: selected ? emerald.opacity(0.32) : .clear, radius: 6, y: 2)
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Rectangle()
                    .fill(LVPalette.hairline(for: colorScheme))
                    .frame(height: 1)

                // 12-Topic Quick Jump List
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center) {
                        Text("TOPICS · \(store.courseLevel.rawValue)")
                            .lvFont(11, weight: .bold)
                            .tracking(1.1)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let topic = currentVisibleTopic {
                            Button {
                                withAnimation(reduceMotion ? .none : LVMotion.popoverClose) {
                                    showCourseMenuPopover = false
                                }
                                guidebookTopic = topic
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "book.closed.fill")
                                        .font(.system(size: 10.5, weight: .semibold))
                                    Text("Guidebook")
                                        .lvFont(12, weight: .semibold)
                                }
                                .foregroundStyle(sky)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4.5)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(sky.opacity(0.14))
                                        .overlay(Capsule(style: .continuous).strokeBorder(sky.opacity(0.30), lineWidth: 1))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 4) {
                            ForEach(levelTopics) { topic in
                                let isCurrent = topic.topicNumber == visibleTopicNumber
                                let isDone = store.isPlayTopicCompleted(topic)
                                let doneLessons = store.completedPlayableLessonCount(in: topic)
                                let totalLessons = max(1, store.playableLessons(in: topic).count)

                                Button {
                                    visibleTopicNumber = topic.topicNumber
                                    scrollTargetID = "topic-anchor-\(topic.topicNumber)"
                                    withAnimation(reduceMotion ? .none : LVMotion.popoverClose) {
                                        showCourseMenuPopover = false
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        Text("\(topic.topicNumber)")
                                            .lvFont(11.5, weight: .bold, monospacedDigits: true)
                                            .foregroundStyle(isDone ? emerald : (isCurrent ? Color.white : .secondary))
                                            .frame(width: 24, height: 24)
                                            .background(
                                                Circle()
                                                    .fill(
                                                        isDone
                                                            ? emerald.opacity(0.16)
                                                            : (isCurrent ? sky : LVPalette.surfaceSubtle(for: colorScheme))
                                                    )
                                            )

                                        Text(topic.title)
                                            .lvFont(13.5, weight: isCurrent ? .semibold : .medium)
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .multilineTextAlignment(.leading)

                                        Spacer(minLength: 6)

                                        if isDone {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 13.5))
                                                .foregroundStyle(emerald)
                                        } else if doneLessons > 0 {
                                            Text("\(doneLessons)/\(totalLessons)")
                                                .lvFont(11, weight: .semibold, monospacedDigits: true)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(isCurrent ? sky.opacity(0.14) : Color.clear)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                    .strokeBorder(isCurrent ? sky.opacity(0.32) : Color.clear, lineWidth: 1)
                                            )
                                    )
                                    .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxHeight: 256)
                }
            }
        }
        .frame(width: 382)
    }

    private var bentoDailyQuestsCard: some View {
        let dailyGoal = max(1, store.playProfile.dailyXPGoal)
        let dailyRatio = min(1.0, Double(store.playProfile.dailyXPEarned) / Double(dailyGoal))
        let pct = min(100, Int(dailyRatio * 100))
        let doneCount = store.playProfile.dailyQuests.filter(\.isCompleted).count
        let totalQuests = store.playProfile.dailyQuests.count
        let emerald = LVPalette.emerald(for: colorScheme)
        let sky = LVPalette.sapphire(for: colorScheme)
        let amber = LVPalette.flameAmber(for: colorScheme)

        return LVGlassCard(cornerRadius: LVRadius.panel, contentPadding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .stroke(LVPalette.hairline(for: colorScheme), lineWidth: 4)
                        Circle()
                            .trim(from: 0, to: max(0.03, dailyRatio))
                            .stroke(
                                AngularGradient(colors: [sky, emerald, amber, sky], center: .center),
                                style: StrokeStyle(lineWidth: 4, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(reduceMotion ? .none : LVMotion.liquidMorph, value: dailyRatio)

                        Image(systemName: dailyRatio >= 1.0 ? "checkmark" : "bolt.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(dailyRatio >= 1.0 ? emerald : amber)
                    }
                    .frame(width: 36, height: 36)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Daily Quests")
                            .lvFont(16, weight: .bold)
                        Text("\(store.playProfile.dailyXPEarned) / \(store.playProfile.dailyXPGoal) XP · \(pct)%")
                            .lvFont(12.5, weight: .semibold, monospacedDigits: true)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 6)

                    Text("\(doneCount)/\(totalQuests)")
                        .lvFont(12, weight: .bold, monospacedDigits: true)
                        .foregroundStyle(doneCount == totalQuests ? emerald : sky)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill((doneCount == totalQuests ? emerald : sky).opacity(0.14))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder((doneCount == totalQuests ? emerald : sky).opacity(0.32), lineWidth: 1)
                                )
                        )
                }

                VStack(spacing: 8) {
                    ForEach(store.playProfile.dailyQuests) { quest in
                        let ratio = min(1.0, Double(quest.progress) / Double(max(1, quest.goal)))
                        let tint: Color = quest.isCompleted ? emerald : (quest.rewardXP >= 30 ? amber : sky)

                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                Image(systemName: quest.isCompleted ? "checkmark.circle.fill" : "sparkles")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(tint)
                                    .frame(width: 24, height: 24)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(tint.opacity(0.14))
                                    )

                                Text(quest.title)
                                    .lvFont(13.5, weight: .semibold)
                                    .foregroundStyle(quest.isCompleted ? .secondary : .primary)
                                    .fixedSize(horizontal: false, vertical: true)

                                Spacer(minLength: 6)

                                Text(quest.isCompleted ? "Claimed" : "+\(quest.rewardXP) XP")
                                    .lvFont(11.5, weight: .bold, monospacedDigits: true)
                                    .foregroundStyle(quest.isCompleted ? emerald : amber)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3.5)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill((quest.isCompleted ? emerald : amber).opacity(0.14))
                                    )
                            }

                            HStack(spacing: 10) {
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule(style: .continuous)
                                            .fill(LVPalette.hairline(for: colorScheme))
                                        if ratio > 0 {
                                            Capsule(style: .continuous)
                                                .fill(tint)
                                                .frame(width: max(8, geo.size.width * ratio))
                                        }
                                    }
                                }
                                .frame(height: 5)

                                Text("\(min(quest.progress, quest.goal))/\(quest.goal)")
                                    .lvFont(11, weight: .bold, monospacedDigits: true)
                                    .foregroundStyle(quest.isCompleted ? emerald : .secondary)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(quest.isCompleted ? emerald.opacity(colorScheme == .dark ? 0.09 : 0.06) : LVPalette.surfaceSubtle(for: colorScheme))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(quest.isCompleted ? emerald.opacity(0.28) : LVPalette.hairline(for: colorScheme), lineWidth: 1)
                                )
                        )
                    }
                }
            }
        }
    }

    private var bentoLeagueCard: some View {
        let emerald = LVPalette.emerald(for: colorScheme)
        let sky = LVPalette.sapphire(for: colorScheme)
        let amber = LVPalette.flameAmber(for: colorScheme)
        let topRows = Array(store.sortedLeagueStandings().prefix(3))

        return LVGlassCard(cornerRadius: LVRadius.panel, contentPadding: 18) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.currentRankProgress.divisionTitle)
                            .lvFont(16, weight: .bold)
                        HStack(spacing: 5) {
                            Circle()
                                .fill(store.isUsingCloudLeague ? emerald : Color.secondary.opacity(0.5))
                                .frame(width: 6, height: 6)
                            Text(store.isUsingCloudLeague ? "Live · \(store.playProfile.cloudRoomCode)" : "Weekly Standing")
                                .lvFont(12, weight: .medium)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button {
                        withAnimation(reduceMotion ? .none : LVMotion.popoverClose) {
                            showGoalsPopover = false
                        }
                        onOpenLeague()
                    } label: {
                        HStack(spacing: 4) {
                            Text("Full Board")
                                .lvFont(12, weight: .semibold)
                            Image(systemName: "arrow.right")
                                .font(.system(size: 10.5, weight: .bold))
                        }
                        .foregroundStyle(sky)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(sky.opacity(0.14))
                                .overlay(Capsule(style: .continuous).strokeBorder(sky.opacity(0.30), lineWidth: 1))
                        )
                    }
                    .buttonStyle(.plain)
                }

                VStack(spacing: 6) {
                    ForEach(topRows) { row in
                        Button {
                            withAnimation(reduceMotion ? .none : LVMotion.popoverClose) {
                                showGoalsPopover = false
                            }
                            onOpenLeague()
                        } label: {
                            HStack(spacing: 10) {
                                Text("#\(row.rank)")
                                    .lvFont(12, weight: .bold, monospacedDigits: true)
                                    .foregroundStyle(row.rank <= 3 ? amber : .secondary)
                                    .frame(width: 24, alignment: .leading)
                                PlayAvatarCrestView(avatarId: row.avatarId, frameId: row.avatarFrameId, size: 24)
                                Text(row.name)
                                    .lvFont(13.5, weight: row.isCurrentUser ? .bold : .medium)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(row.weeklyXP) XP")
                                    .lvFont(12, weight: .bold, monospacedDigits: true)
                                    .foregroundStyle(row.isCurrentUser ? sky : .secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7.5)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(row.isCurrentUser ? sky.opacity(0.14) : LVPalette.surfaceSubtle(for: colorScheme))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(row.isCurrentUser ? sky.opacity(0.32) : Color.clear, lineWidth: 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var shellBGoalsPopover: some View {
        VStack(spacing: 12) {
            PlayPathNextMilestoneRailCard(store: store) {
                showGoalsPopover = false
                let activeNum = store.activePlayTopicNumber(for: store.courseLevel)
                scrollTargetID = "topic-anchor-\(activeNum)"
                if let target = levelTopics.first(where: { $0.topicNumber == activeNum }) {
                    expandedTopicId = target.id
                }
            }
            bentoDailyQuestsCard
            bentoLeagueCard
        }
        .frame(width: 364)
    }

    private var shellBBottomQuickLaunchPill: some View {
        let activeNum = store.activePlayTopicNumber(for: store.courseLevel)
        let topic = levelTopics.first(where: { $0.topicNumber == activeNum }) ?? currentVisibleTopic
        let activeLesson: PlayLessonNode? = {
            guard let topic else { return nil }
            return topic.lessons.first(where: { $0.kind != .bonusChest && !store.isPlayLessonCompleted($0.id) })
                ?? topic.lessons.first(where: { $0.kind != .bonusChest })
        }()
        let nextStep: Int = {
            guard let activeLesson else { return 1 }
            let completedSteps = min(3, max(0, store.playProfile.lessonSubStepProgress[activeLesson.id] ?? 0))
            return min(3, completedSteps + 1)
        }()

        return Group {
            if let topic, let lesson = activeLesson {
                let isDone = store.isPlayLessonCompleted(lesson.id)
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(topic.subStage) · \(topic.title)")
                            .lvFont(11.5, weight: .semibold)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(lesson.title)
                            .lvFont(14.5, weight: .bold)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }

                    Button {
                        guidebookTopic = topic
                    } label: {
                        Image(systemName: "book.closed.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(LVPalette.surfaceSubtle(for: colorScheme)))
                    }
                    .buttonStyle(.plain)
                    .help("Open Topic Guidebook")

                    Button(isDone ? "Practice Again" : "Start \(nextStep)/3") {
                        activeActivity = PlayActivitySelection(topic: topic, lesson: lesson, initialSubStep: isDone ? 1 : nextStep)
                    }
                    .buttonStyle(LVPrimaryPillButtonStyle(isGold: isDone || nextStep >= 3))
                }
                .padding(.leading, 18)
                .padding(.trailing, 8)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule(style: .continuous).fill(LVPalette.surfaceFill(for: colorScheme)))
                        .overlay(Capsule(style: .continuous).strokeBorder(LVPalette.specularTopRim(for: colorScheme).opacity(0.65), lineWidth: 1))
                )
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.36 : 0.12), radius: 18, y: 8)
            }
        }
    }

    // MARK: - Top Play HUD Bar

    private var playHudBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 12) {
                HStack(spacing: 5) {
                    AnimatedStreakFlameEmblem(size: 16)
                    Text("\(max(store.studyStreak(), store.playProfile.currentStreak))")
                        .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                        .monospacedDigit()
                        .foregroundStyle(PlayPalette.readableAmber(for: colorScheme))
                }

                Divider().frame(height: 14)

                HStack(spacing: 5) {
                    AnimatedXPGemEmblem(size: 15)
                    Text("\(store.playProfile.totalXP) XP")
                        .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .goldenGateSurface(cornerRadius: 999)

            Spacer(minLength: 4)

            // League Rank Pill with Bespoke Mini Crest Emblem
            Button(action: onOpenLeague) {
                HStack(spacing: 6) {
                    LeagueTierTrophyEmblem(tier: store.currentRankProgress.tier, size: 19, isHighlighted: true)
                    Text("#\(store.currentLeagueRank) · \(store.currentRankProgress.divisionTitle)")
                        .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                        .monospacedDigit()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .goldenGateSurface(cornerRadius: 999)
                .silkyHover(cornerRadius: 999, glowColor: PlayPalette.tierColor(for: store.currentRankProgress.tier), hoverScale: 1.025)
            }
            .silkyTactile()

            // Zero-Login Learner Profile Crest Button
            Button(action: onOpenProfile) {
                HStack(spacing: 7) {
                    PlayAvatarCrestView(
                        avatarId: store.playProfile.avatarId,
                        frameId: store.playProfile.avatarFrameId,
                        size: 24
                    )
                    Text(store.displayLearnerName)
                        .scaledFont(size: 13, weight: .semibold, design: .rounded)
                        .lineLimit(1)
                }
                .padding(.leading, 5)
                .padding(.trailing, 12)
                .padding(.vertical, 5)
                .goldenGateSurface(cornerRadius: 999)
                .silkyHover(cornerRadius: 999, glowColor: PlayPalette.readableSky(for: colorScheme), hoverScale: 1.025)
            }
            .silkyTactile()
        }
    }

    // MARK: - Unified Inline CEFR A1–C2 Switcher + Topic Jump Dropdown

    private var levelAndTopicFilterCard: some View {
        let totalCount = max(1, levelTopics.count)
        let unlockedCount = levelTopics.filter { store.isPlayTopicUnlocked($0) }.count

        return ViewThatFits(in: .horizontal) {
            // Wide macOS / iPadOS: Sleek single-row unified control bar
            HStack(spacing: 10) {
                languageDropdownMenu

                Rectangle()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.10))
                    .frame(width: 1, height: 20)

                cefrPillCluster

                Rectangle()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.10))
                    .frame(width: 1, height: 20)

                topicJumpDropdownMenu
                    .frame(maxWidth: 230, alignment: .leading)

                Spacer(minLength: 6)

                playAIStatusPill

                Text("\(unlockedCount)/\(totalCount)")
                    .scaledFont(size: 11.5, weight: .semibold, design: .monospaced)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: true, vertical: false)
            }

            // Compact iPhone / narrow split-view: Tidy 2-row layout
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    languageDropdownMenu
                    cefrPillCluster
                    Spacer(minLength: 4)
                    playAIStatusPill
                }
                HStack(spacing: 8) {
                    topicJumpDropdownMenu
                    Spacer(minLength: 4)
                    Text("\(unlockedCount)/\(totalCount)")
                        .scaledFont(size: 11.5, weight: .semibold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .goldenGateSurface(cornerRadius: 14)
    }

    private var languageDropdownMenu: some View {
        let items: [(id: String, short: String, full: String)] = [
            ("german", "🇩🇪 DE", "🇩🇪 German"),
            ("english", "🇬🇧 EN", "🇬🇧 English"),
            ("french", "🇫🇷 FR", "🇫🇷 French"),
            ("japanese", "🇯🇵 JA", "🇯🇵 Japanese")
        ]
        let normalized = LearningLanguage.normalize(store.courseLanguageId)
        let active = items.first(where: { $0.id == normalized }) ?? items[0]
        let sky = PlayPalette.readableSky(for: colorScheme)

        return Menu {
            ForEach(items, id: \.id) { item in
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                        store.courseLanguageId = item.id
                    }
                } label: {
                    if item.id == normalized {
                        Label(item.full, systemImage: "checkmark")
                    } else {
                        Text(item.full)
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(active.short)
                    .scaledFont(size: 12, weight: .bold, design: .rounded)
                    .foregroundStyle(.primary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5.5)
            .background(
                Capsule()
                    .fill(sky.opacity(colorScheme == .dark ? 0.16 : 0.11))
                    .overlay(Capsule().strokeBorder(sky.opacity(0.32), lineWidth: 1))
            )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private var playAIStatusPill: some View {
        let aiReady = store.isPlayAIReady(for: store.courseLanguageId)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        return Button {
            showAISettingsSheet = true
        } label: {
            HStack(spacing: 4.5) {
                Circle()
                    .fill(aiReady ? emerald : sky)
                    .frame(width: 6, height: 6)
                Image(systemName: "sparkles")
                    .font(.system(size: 10.5, weight: .bold))
                Text(aiReady ? "AI" : "Connect AI")
                    .scaledFont(size: 11.5, weight: .bold, design: .rounded)
            }
            .foregroundStyle(aiReady ? emerald : sky)
            .padding(.horizontal, 9.5)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill((aiReady ? emerald : sky).opacity(colorScheme == .dark ? 0.14 : 0.10))
                    .overlay(
                        Capsule()
                            .strokeBorder((aiReady ? emerald : sky).opacity(0.28), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help(store.activePlayAIModelLabel(for: store.courseLanguageId))
    }

    private var cefrPillCluster: some View {
        HStack(spacing: 5) {
            ForEach(CEFRLevel.allCases, id: \.self) { level in
                let isSelected = store.courseLevel == level
                let isUnlocked = store.isPlayLevelUnlocked(level)
                let tone = PlayPalette.levelTone(for: level)
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        store.courseLevel = level
                        selectedTopicFilter = nil
                    }
                } label: {
                    HStack(spacing: 3.5) {
                        if !isUnlocked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 8.5, weight: .bold))
                        }
                        Text(level.rawValue)
                            .scaledFont(size: 12, weight: .bold, design: .rounded)
                    }
                    .foregroundStyle(isSelected ? .white : (isUnlocked ? .primary : .secondary))
                    .padding(.horizontal, isUnlocked ? 10.5 : 8.5)
                    .padding(.vertical, 5.5)
                    .background(
                        Capsule()
                            .fill(
                                isSelected
                                ? (isUnlocked ? PlayPalette.primaryColor(for: tone) : Color.secondary.opacity(0.65))
                                : Color.primary.opacity(isUnlocked ? 0.06 : 0.035)
                            )
                            .shadow(
                                color: isSelected
                                    ? (isUnlocked ? PlayPalette.lipColor(for: tone) : Color.secondary.opacity(0.45))
                                    : .clear,
                                radius: 0,
                                y: isSelected ? 2 : 0
                            )
                    )
                }
                .silkyTactile(pressedScale: 0.96)
                .fixedSize()
                .help(isUnlocked ? "CEFR \(level.rawValue) unlocked" : "CEFR \(level.rawValue) locked · Take placement test to jump ahead")
            }
        }
    }

    private var topicJumpDropdownMenu: some View {
        let current = activeVisibleTopic ?? levelTopics.first
        let isCurrentUnlocked = current.map { store.isPlayTopicUnlocked($0) } ?? false
        let isCurrentCompleted = current.map { store.isPlayTopicCompleted($0) } ?? false
        let accent = current.map { PlayPalette.primaryColor(for: isCurrentCompleted ? .emerald : $0.accentTone) }
            ?? PlayPalette.readableEmerald(for: colorScheme)

        return Button {
            showTopicPickerPopover.toggle()
        } label: {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(isCurrentUnlocked ? accent : Color.primary.opacity(0.12))
                        .frame(width: 20, height: 20)
                    if isCurrentCompleted {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.white)
                    } else if !isCurrentUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("\(current?.topicNumber ?? 1)")
                            .scaledFont(size: 10, weight: .bold, design: .monospaced)
                            .monospacedDigit()
                            .foregroundStyle(.white)
                    }
                }

                Text(current?.title ?? "Select Topic")
                    .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .frame(maxWidth: 210, alignment: .leading)

                Image(systemName: "chevron.down")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(showTopicPickerPopover ? 180 : 0))
                    .animation(.spring(response: 0.30, dampingFraction: 0.82), value: showTopicPickerPopover)
            }
            .padding(.leading, 6)
            .padding(.trailing, 11)
            .padding(.vertical, 5.5)
            .background(
                Capsule()
                    .fill(accent.opacity(colorScheme == .dark ? 0.13 : 0.09))
                    .overlay(
                        Capsule()
                            .strokeBorder(accent.opacity(colorScheme == .dark ? 0.40 : 0.30), lineWidth: 1)
                    )
            )
            .silkyHover(cornerRadius: 999, glowColor: accent, hoverScale: 1.02)
        }
        .silkyTactile(pressedScale: 0.97)
        .popover(isPresented: $showTopicPickerPopover, arrowEdge: .bottom) {
            topicPickerPopoverContent
                .applyAppFontScale(store)
        }
        .help("Jump smoothly to any of the 12 topics in \(store.courseLevel.rawValue)")
    }

    private var topicPickerPopoverContent: some View {
        let unlockedCount = levelTopics.filter { store.isPlayTopicUnlocked($0) }.count
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("JUMP TO TOPIC · \(store.courseLevel.rawValue)")
                        .scaledFont(size: 10, weight: .bold, design: .monospaced)
                        .foregroundStyle(.secondary)
                    Text("12-Topic German Journey")
                        .scaledFont(size: 14, weight: .bold, design: .rounded)
                }
                Spacer()
                Text("\(unlockedCount)/12")
                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    .monospacedDigit()
                    .foregroundStyle(emerald)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(emerald.opacity(0.14)))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider().opacity(0.45)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 4) {
                    ForEach(levelTopics) { topic in
                        let isUnlocked = store.isPlayTopicUnlocked(topic)
                        let isCompleted = store.isPlayTopicCompleted(topic)
                        let isSelected = visibleTopicNumber == topic.topicNumber
                        let done = store.completedPlayableLessonCount(in: topic)
                        let total = max(1, store.playableLessons(in: topic).count)
                        let rowAccent = PlayPalette.primaryColor(for: isCompleted ? .emerald : topic.accentTone)

                        Button {
                            showTopicPickerPopover = false
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                                visibleTopicNumber = topic.topicNumber
                                scrollTargetID = "topic-anchor-\(topic.topicNumber)"
                            }
                        } label: {
                            HStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(isUnlocked ? rowAccent : Color.primary.opacity(0.08))
                                        .frame(width: 24, height: 24)
                                    if isCompleted {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 10.5, weight: .bold))
                                            .foregroundStyle(.white)
                                    } else if !isUnlocked {
                                        Image(systemName: "lock.fill")
                                            .font(.system(size: 9.5, weight: .bold))
                                            .foregroundStyle(.secondary)
                                    } else {
                                        Text("\(topic.topicNumber)")
                                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                                            .monospacedDigit()
                                            .foregroundStyle(.white)
                                    }
                                }

                                VStack(alignment: .leading, spacing: 1.5) {
                                    Text(topic.title)
                                        .scaledFont(size: 13, weight: isSelected ? .bold : .semibold, design: .rounded)
                                        .foregroundStyle(isUnlocked || isSelected ? Color.primary : Color.secondary)
                                        .lineLimit(1)
                                    Text(topic.englishTitle)
                                        .scaledFont(size: 11, weight: .regular, design: .rounded)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                if isCompleted {
                                    Text("Done")
                                        .scaledFont(size: 10, weight: .bold, design: .rounded)
                                        .foregroundStyle(emerald)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2.5)
                                        .background(Capsule().fill(emerald.opacity(0.14)))
                                } else if isUnlocked {
                                    Text("\(done)/\(total)")
                                        .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                                        .monospacedDigit()
                                        .foregroundStyle(rowAccent)
                                } else {
                                    Image(systemName: "forward.fill")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(rowAccent.opacity(0.75))
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(
                                        isSelected
                                        ? rowAccent.opacity(colorScheme == .dark ? 0.16 : 0.10)
                                        : Color.primary.opacity(0.001)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .strokeBorder(
                                                isSelected ? rowAccent.opacity(0.38) : Color.clear,
                                                lineWidth: 1
                                            )
                                    )
                            )
                            .silkyHover(cornerRadius: 11, glowColor: rowAccent, hoverScale: 1.01, showSheen: false)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
            }
            .frame(maxHeight: 380)
        }
        .frame(width: 348)
    }

    private func topicNavigatorChip(
        number: Int,
        title: String,
        tone: TopicAccentTone,
        isActive: Bool,
        isUnlocked: Bool,
        isCompleted: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let accent = PlayPalette.primaryColor(for: tone)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        return Button(action: action) {
            HStack(spacing: 7) {
                // Crisp circular number / check / lock micro-badge
                ZStack {
                    Circle()
                        .fill(
                            isCompleted
                            ? emerald
                            : (isActive ? accent : Color.primary.opacity(isUnlocked ? 0.12 : 0.06))
                        )
                        .frame(width: 20, height: 20)

                    if isCompleted {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.white)
                    } else if !isUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.secondary.opacity(0.8))
                    } else {
                        Text("\(number)")
                            .scaledFont(size: 10, weight: .bold, design: .monospaced)
                            .monospacedDigit()
                            .foregroundStyle(isActive ? .white : .primary)
                    }
                }

                Text(title)
                    .scaledFont(size: 12.5, weight: isActive ? .bold : .semibold, design: .rounded)
                    .foregroundStyle(
                        isActive ? Color.primary : (isUnlocked ? Color.primary.opacity(0.82) : Color.secondary.opacity(0.75))
                    )
            }
            .padding(.leading, 6)
            .padding(.trailing, 12)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(
                        isActive
                        ? accent.opacity(colorScheme == .dark ? 0.22 : 0.14)
                        : Color.primary.opacity(isUnlocked ? 0.055 : 0.025)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isActive ? accent.opacity(0.65) : Color.primary.opacity(isUnlocked ? 0.12 : 0.06),
                                lineWidth: isActive ? 1.3 : 1
                            )
                    )
            )
            .silkyHover(cornerRadius: 999, glowColor: isUnlocked ? accent : sky, hoverScale: 1.03)
        }
        .silkyTactile(pressedScale: 0.96)
        .help(isUnlocked ? "Focus Topic \(number): \(title)" : "Locked · Click to take Checkpoint Test for Topic \(number)")
    }

    // MARK: - Option B: Continuous 12-Topic Celestial Stream + Sticky Frosted Glass Island

    private var activeVisibleTopic: PlayTopicUnit? {
        levelTopics.first(where: { $0.topicNumber == visibleTopicNumber }) ?? levelTopics.first
    }

    private func continuousCelestialViewport(hasDockedRightRail: Bool) -> some View {
        let currentTopic = activeVisibleTopic ?? levelTopics.first
        let isTopicUnlocked = currentTopic.map { store.isPlayTopicUnlocked($0) } ?? false
        let isTopicCompleted = currentTopic.map { store.isPlayTopicCompleted($0) } ?? false
        let doneCount = currentTopic.map { store.completedPlayableLessonCount(in: $0) } ?? 0
        let totalCount = max(1, currentTopic.map { store.playableLessons(in: $0).count } ?? 5)
        let islandTone: TopicAccentTone = isTopicCompleted ? .emerald : (currentTopic?.accentTone ?? .emerald)
        let islandAccent = PlayPalette.primaryColor(for: islandTone)
        let progressBadge: String = {
            if !isTopicUnlocked { return "LOCKED" }
            if isTopicCompleted { return "MASTERED · \(doneCount)/\(totalCount)" }
            return "\(doneCount)/\(totalCount) DONE"
        }()

        return LVGlassCard(cornerRadius: LVRadius.panel, contentPadding: 0, useMaterial: false) {
            VStack(spacing: 0) {
                // Layout 2 Pinned Topic Header Bar (completely above ScrollView — zero scroll overlap!)
                if let topic = currentTopic {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(topic.subStage) · TOPIC \(topic.topicNumber) OF \(max(1, levelTopics.count)) · \(progressBadge)")
                                .lvFont(11, weight: .bold, monospacedDigits: true)
                                .tracking(0.8)
                                .foregroundStyle(LVPalette.emerald(for: colorScheme))
                                .lineLimit(1)
                            Text(topic.title)
                                .lvFont(18.5, weight: .bold)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Button {
                            guidebookTopic = topic
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "book.closed.fill")
                                    .font(.system(size: 12, weight: .semibold))
                                Text("Guidebook")
                                    .lvFont(13, weight: .semibold)
                            }
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(LVPalette.surfaceSubtle(for: colorScheme))
                                    .overlay(Capsule(style: .continuous).strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                    .background {
                        ZStack {
                            Rectangle().fill(.ultraThinMaterial)
                            Rectangle().fill(
                                colorScheme == .dark
                                    ? Color.white.opacity(0.03)
                                    : Color.white.opacity(0.45)
                            )
                        }
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(LVPalette.hairline(for: colorScheme))
                            .frame(height: 1)
                    }
                }

                // Scrolling Celestial Path Stage (100% clipped cleanly below the Topic Header!)
                ZStack(alignment: .top) {
                    CelestialStarfieldBackdrop(
                        activeCenter: CGPoint(x: 240, y: 220),
                        accentColor: islandAccent
                    )

                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: true) {
                            VStack(spacing: 0) {
                                if !isCurrentLevelUnlocked {
                                    lockedLevelHeroCard(for: store.courseLevel)
                                        .padding(.horizontal, 16)
                                        .padding(.top, 28)
                                        .padding(.bottom, 8)
                                }

                                continuousConstellationCanvas

                                // End-of-Level Celestial Apex Shrine & Imperial CEFR Seal
                                levelFinaleShrineSection
                                    .padding(.bottom, 48)
                            }
                            .modifier(LegacyStreamScrollSensorModifier())
                        }
                        .coordinateSpace(name: "celestialStream")
                        .modifier(
                            StreamScrollObserverModifier { scrollOffset in
                                handleStreamScrollOffset(scrollOffset)
                            }
                        )
                        .onChange(of: scrollTargetID) { _, target in
                            guard let target else { return }
                            withAnimation(.spring(response: 0.55, dampingFraction: 0.88)) {
                                proxy.scrollTo(target, anchor: .top)
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                scrollTargetID = nil
                            }
                        }
                    }

                    // Floating Return-to-Active Button (bottom-right of the Bento Path Island)
                    if showScrollToActiveButton {
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                Button {
                                    let activeNum = store.activePlayTopicNumber(for: store.courseLevel)
                                    scrollTargetID = "topic-anchor-\(activeNum)"
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.up")
                                            .font(.system(size: 12, weight: .bold))
                                        Text("Active")
                                            .lvFont(12, weight: .bold)
                                    }
                                    .foregroundStyle(LVPalette.skyGlow(for: colorScheme))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(LVPalette.surfaceElevated(for: colorScheme))
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .strokeBorder(LVPalette.skyGlow(for: colorScheme).opacity(0.42), lineWidth: 1)
                                            )
                                            .shadow(color: Color.black.opacity(0.30), radius: 10, y: 4)
                                    )
                                }
                                .silkyTactile(pressedScale: 0.94)
                                .padding(16)
                            }
                        }
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
            }
        }
    }

    private struct StreamNodeDescriptor: Identifiable {
        let id: String
        let globalIndex: Int
        let topic: PlayTopicUnit
        let lessonIndex: Int
        let lesson: PlayLessonNode
        let y: CGFloat
        let dx: CGFloat
        let isTopicUnlocked: Bool
        let isJumpNode: Bool
        let isDone: Bool
        let isChest: Bool
        let isClaimed: Bool
        let isLessonUnlocked: Bool
        let isActive: Bool
        let isMastered: Bool
    }

    private struct StreamChapterGate: Identifiable {
        let id: String
        let topic: PlayTopicUnit
        let y: CGFloat
        let isUnlocked: Bool
    }

    private var continuousConstellationCanvas: some View {
        let waveDX: [CGFloat] = [0, -64, -90, -28, 62, 0]
        let nodeStepY: CGFloat = 92
        let gateTopGap: CGFloat = 38
        let gateBottomGap: CGFloat = 122
        let initialTopY: CGFloat = isCurrentLevelUnlocked ? 68 : 48

        // Precompute deterministic layout for all 12 topics (72 nodes) + 11 Chapter Gates
        var descriptors: [StreamNodeDescriptor] = []
        var gates: [StreamChapterGate] = []
        var topicAnchorYs: [(topicNumber: Int, y: CGFloat)] = []

        var cursorY: CGFloat = initialTopY
        var globalIdx = 0
        var foundGlobalActive = false
        var globalActiveIndex = 0

        for (tIdx, topic) in levelTopics.enumerated() {
            let isTopicUnlocked = store.isPlayTopicUnlocked(topic)
            if tIdx > 0 {
                cursorY += gateTopGap
                topicAnchorYs.append((topic.topicNumber, cursorY - 76))
                gates.append(StreamChapterGate(
                    id: "gate-\(topic.id)",
                    topic: topic,
                    y: cursorY,
                    isUnlocked: isTopicUnlocked
                ))
                cursorY += gateBottomGap
            } else {
                topicAnchorYs.append((topic.topicNumber, 0))
            }

            for (lIdx, lesson) in topic.lessons.enumerated() {
                let isDone = store.isPlayLessonCompleted(lesson.id)
                let isChest = lesson.kind == .bonusChest
                let isClaimed = isChest && store.isTopicChestClaimed(topic.id)
                let isLessonUnlocked = store.isPlayLessonUnlocked(lesson, in: topic)
                let isFirstIncomplete = isLessonUnlocked && !isChest && !isDone && topic.lessons.prefix(lIdx).allSatisfy {
                    $0.kind == .bonusChest || store.isPlayLessonCompleted($0.id)
                }
                let isChestReady = isChest && isLessonUnlocked && !isClaimed
                let isNodeActive = isFirstIncomplete || isChestReady
                let isNodeMastered = isChest ? isClaimed : isDone
                let isJumpNode = !isTopicUnlocked && lIdx == 0

                if isNodeActive && !foundGlobalActive {
                    foundGlobalActive = true
                    globalActiveIndex = globalIdx
                } else if isNodeMastered && !foundGlobalActive {
                    globalActiveIndex = globalIdx
                }

                let dx = waveDX[(tIdx * 3 + lIdx) % waveDX.count]
                descriptors.append(StreamNodeDescriptor(
                    id: "\(topic.id)::\(lesson.id)",
                    globalIndex: globalIdx,
                    topic: topic,
                    lessonIndex: lIdx,
                    lesson: lesson,
                    y: cursorY,
                    dx: dx,
                    isTopicUnlocked: isTopicUnlocked,
                    isJumpNode: isJumpNode,
                    isDone: isDone,
                    isChest: isChest,
                    isClaimed: isClaimed,
                    isLessonUnlocked: isLessonUnlocked,
                    isActive: isNodeActive,
                    isMastered: isNodeMastered
                ))
                globalIdx += 1
                cursorY += nodeStepY
            }
        }

        let totalHeight = cursorY + 48
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let finalActiveIdx = globalActiveIndex
        let finalDescriptors = descriptors
        let finalGates = gates
        let finalAnchors = topicAnchorYs

        return GeometryReader { geo in
            let centerX = geo.size.width / 2
            let scaleX: CGFloat = geo.size.width < 460 ? 0.62 : 1.0
            let nodeCenters: [CGPoint] = finalDescriptors.map { d in
                CGPoint(x: centerX + d.dx * scaleX, y: d.y)
            }
            let labelWidth = min(268, max(155, geo.size.width * 0.38))

            ZStack(alignment: .topLeading) {
                // Lightweight ScrollViewReader targets (zero GeometryReaders)
                ForEach(finalAnchors, id: \.topicNumber) { anchor in
                    Color.clear
                        .frame(width: 1, height: 1)
                        .id("topic-anchor-\(anchor.topicNumber)")
                        .position(x: 1, y: max(1, anchor.y))
                }

                // Unbroken 72-node Celestial Constellation Filament + Shooting Comet Spark
                CelestialConstellationTrack(
                    nodeCenters: nodeCenters,
                    activeNodeIndex: finalActiveIdx,
                    accentEmerald: emerald,
                    accentSky: sky,
                    isPaused: isAnySheetPresented
                )

                // Luminous Celestial Chapter Gate Pills bridging topics right on the curve
                ForEach(finalGates) { gate in
                    let gateAccent = PlayPalette.primaryColor(for: gate.isUnlocked ? .emerald : gate.topic.accentTone)
                    CelestialChapterGatePill(
                        topicNumber: gate.topic.topicNumber,
                        title: gate.topic.title,
                        isUnlocked: gate.isUnlocked,
                        accentColor: gateAccent
                    )
                    .position(x: centerX, y: gate.y)
                }

                // All 72 Lesson & Jump-Here Nodes + Whisper Labels
                ForEach(finalDescriptors) { d in
                    let pt = nodeCenters[d.globalIndex]
                    let labelOnRight = d.dx < 0
                    let topicAccent = PlayPalette.primaryColor(for: d.topic.accentTone)
                    let xpValue: Int = {
                        switch d.lesson.kind {
                        case .audioCloze: return 20
                        case .sentenceBuilder: return 25
                        case .storyEpisode: return 30
                        case .bonusChest: return 50
                        case .vocabBlitz: return 30
                        case .bossQuest: return 45
                        }
                    }()

                    if d.isJumpNode {
                        CelestialJumpAheadNodeButton(accentColor: topicAccent) {
                            withAnimation(reduceMotion ? .none : LVMotion.stageTransition) {
                                if isCurrentLevelUnlocked {
                                    jumpTestTarget = .topic(d.topic)
                                } else {
                                    jumpTestTarget = .level(d.topic.level)
                                }
                            }
                        }
                        .position(x: pt.x, y: pt.y)

                        Button {
                            withAnimation(reduceMotion ? .none : LVMotion.stageTransition) {
                                if isCurrentLevelUnlocked {
                                    jumpTestTarget = .topic(d.topic)
                                } else {
                                    jumpTestTarget = .level(d.topic.level)
                                }
                            }
                        } label: {
                            VStack(alignment: labelOnRight ? .leading : .trailing, spacing: 2.5) {
                                Text("Skip to Topic \(d.topic.topicNumber)")
                                    .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text("Pass Checkpoint Test")
                                    .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                                    .foregroundStyle(topicAccent)
                                    .lineLimit(1)
                            }
                            .frame(width: labelWidth, alignment: labelOnRight ? .leading : .trailing)
                        }
                        .buttonStyle(.plain)
                        .position(
                            x: labelOnRight ? pt.x + 48 + labelWidth / 2 : pt.x - 48 - labelWidth / 2,
                            y: pt.y
                        )
                    } else {
                        let subStepsDone = d.isChest ? 0 : store.subLessonProgress(for: d.lesson.id)
                        let isGoldMastered = !d.isChest && subStepsDone >= 3

                        CelestialOrbitalNodeButton(
                            systemIcon: activityIconName(for: d.lesson, isCompleted: isGoldMastered, isClaimedChest: d.isClaimed),
                            isAudioEqualizer: d.lesson.kind == .audioCloze && d.isActive,
                            isCompleted: isGoldMastered,
                            isActive: d.isActive,
                            isUnlocked: d.isLessonUnlocked,
                            isChest: d.isChest,
                            isClaimedChest: d.isClaimed,
                            completedSubSteps: subStepsDone,
                            totalSubSteps: 3,
                            isPaused: isAnySheetPresented
                        ) {
                            handleNodeTap(topic: d.topic, lesson: d.lesson, isUnlocked: d.isLessonUnlocked)
                        }
                        .position(x: pt.x, y: pt.y)

                        Button {
                            handleNodeTap(topic: d.topic, lesson: d.lesson, isUnlocked: d.isLessonUnlocked)
                        } label: {
                            VStack(alignment: labelOnRight ? .leading : .trailing, spacing: 2.5) {
                                HStack(spacing: 5) {
                                    if d.isChest {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 10.5, weight: .bold))
                                            .foregroundStyle(d.isLessonUnlocked ? amber : Color.secondary.opacity(0.65))
                                    } else {
                                        Text(d.lesson.code)
                                            .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                                            .foregroundStyle(d.isLessonUnlocked ? Color.primary : Color.secondary.opacity(0.65))
                                    }
                                    Text(d.lesson.title)
                                        .scaledFont(size: 13, weight: .bold, design: .rounded)
                                        .foregroundStyle(d.isLessonUnlocked ? Color.primary : Color.secondary.opacity(0.65))
                                        .lineLimit(2)
                                        .multilineTextAlignment(labelOnRight ? .leading : .trailing)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                Text(whisperSubtitle(
                                    isMastered: isGoldMastered,
                                    isActive: d.isActive,
                                    isChest: d.isChest,
                                    subStepsDone: subStepsDone,
                                    xp: xpValue
                                ))
                                .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                                .foregroundStyle(
                                    isGoldMastered
                                        ? Color(red: 0.94, green: 0.75, blue: 0.27)
                                        : (subStepsDone > 0 ? emerald.opacity(0.92) : (d.isActive ? Color.secondary : Color.secondary.opacity(0.55)))
                                )
                                .lineLimit(1)
                            }
                            .frame(width: labelWidth, alignment: labelOnRight ? .leading : .trailing)
                        }
                        .buttonStyle(.plain)
                        .position(
                            x: labelOnRight
                                ? pt.x + (d.isActive ? 54 : 44) + labelWidth / 2
                                : pt.x - (d.isActive ? 54 : 44) - labelWidth / 2,
                            y: pt.y
                        )
                    }
                }

                // In-Canvas Floating Golden Gate Launch Card (clipped strictly inside the constellation viewport — never overlaps header/toolbar)
                if let activePopoverId = popoverLessonId,
                   let selectedDesc = finalDescriptors.first(where: { !$0.isChest && $0.lesson.id == activePopoverId }) {
                    let pt = nodeCenters[selectedDesc.globalIndex]
                    let subStepsDone = store.subLessonProgress(for: selectedDesc.lesson.id)
                    let isGoldMastered = subStepsDone >= 3
                    let nextSubStep = min(3, subStepsDone + 1)
                    let baseXP: Int = {
                        switch selectedDesc.lesson.kind {
                        case .audioCloze: return 20
                        case .sentenceBuilder: return 25
                        case .storyEpisode: return 30
                        case .bonusChest: return 50
                        case .vocabBlitz: return 30
                        case .bossQuest: return 45
                        }
                    }()
                    let nextStepXP = isGoldMastered ? 15 : (nextSubStep == 1 ? baseXP : (nextSubStep == 2 ? 25 : 40))
                    let cardWidth: CGFloat = min(316, max(264, geo.size.width - 28))
                    let cardCenterX = min(max(pt.x, cardWidth / 2 + 14), max(cardWidth / 2 + 14, geo.size.width - cardWidth / 2 - 14))
                    let pointerOffset = min(max(pt.x - cardCenterX, -(cardWidth / 2 - 24)), cardWidth / 2 - 24)
                    let openAbove = (totalHeight - pt.y) < 220
                    let cardCenterY = openAbove ? (pt.y - 122) : (pt.y + 126)

                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                                popoverLessonId = nil
                            }
                        }
                        .zIndex(40)

                    inCanvasLessonLaunchCard(
                        topic: selectedDesc.topic,
                        lesson: selectedDesc.lesson,
                        nextStep: nextSubStep,
                        isGoldMastered: isGoldMastered,
                        xp: nextStepXP,
                        cardWidth: cardWidth,
                        pointerOffsetX: pointerOffset,
                        pointsDown: openAbove
                    )
                    .position(x: cardCenterX, y: cardCenterY)
                    .zIndex(50)
                    .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: openAbove ? .bottom : .top)))
                }
            }
        }
        .frame(height: totalHeight)
    }

    private var levelFinaleShrineSection: some View {
        let level = store.courseLevel
        let levels = CEFRLevel.allCases
        let nextLevel: CEFRLevel? = levels.firstIndex(of: level).flatMap { idx in
            idx + 1 < levels.count ? levels[idx + 1] : nil
        }
        let completedTopics = store.completedPlayTopicCount(in: level)
        let isLevelDone = store.isPlayLevelCompleted(level)
        let isClaimed = store.isPlayLevelFinaleClaimed(level)

        return CelestialLevelFinaleShrine(
            level: level,
            completedTopics: completedTopics,
            totalTopics: levelTopics.count,
            isUnlocked: isLevelDone,
            isClaimed: isClaimed,
            nextLevel: nextLevel
        ) {
            if isLevelDone && !isClaimed {
                let bonus = store.claimPlayLevelFinale(for: level)
                if store.playProfile.soundEffectsEnabled {
                    PlaySoundFXEngine.shared.play(.celebrate)
                }
                if let nextLevel {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                        store.courseLevel = nextLevel
                        visibleTopicNumber = 1
                        scrollTargetID = "topic-anchor-1"
                    }
                    flashBanner("+\(bonus) XP · CEFR \(level.rawValue) Grand Crest claimed! Welcome to \(nextLevel.rawValue)!")
                } else {
                    flashBanner("+\(bonus) XP · C2 Sovereign Grandmaster Crest claimed!")
                }
            } else if isClaimed, let nextLevel {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                    store.courseLevel = nextLevel
                    visibleTopicNumber = 1
                    scrollTargetID = "topic-anchor-1"
                }
            }
        }
    }

    private func lockedLevelHeroCard(for level: CEFRLevel) -> some View {
        let levels = CEFRLevel.allCases
        let idx = levels.firstIndex(of: level) ?? 1
        let prevLevel = levels[max(0, idx - 1)]
        let sky = PlayPalette.readableSky(for: colorScheme)

        return HStack(alignment: .center, spacing: 16) {
            ZStack {
                Circle()
                    .fill(sky.opacity(0.14))
                    .frame(width: 54, height: 54)
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(sky)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("CEFR \(level.rawValue) LOCKED")
                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    .foregroundStyle(sky)
                Text("Finish \(prevLevel.rawValue) or Pass the Placement Test")
                    .scaledFont(size: 16.5, weight: .bold, design: .rounded)
                Text("Topics unlock level by level. Already know \(prevLevel.rawValue) German? Take a quick 6-question placement test to jump straight into \(level.rawValue).")
                    .scaledFont(size: 13, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                jumpTestTarget = .level(level)
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("Take Placement Test")
                        .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(PlayPalette.primaryColor(for: .sky))
                        .shadow(color: PlayPalette.lipColor(for: .sky), radius: 0, y: 3)
                )
                .silkyHover(cornerRadius: 12, glowColor: PlayPalette.primaryColor(for: .sky), hoverScale: 1.03)
            }
            .silkyTactile(pressedScale: 0.96)
        }
        .padding(18)
        .goldenGateSurface(cornerRadius: 18)
    }

    private func topicUnitCard(_ topic: PlayTopicUnit) -> some View {
        let isTopicUnlocked = store.isPlayTopicUnlocked(topic)
        let isTopicCompleted = store.isPlayTopicCompleted(topic)
        let isExpanded = isTopicUnlocked && expandedTopicId == topic.id
        let completedCount = store.completedPlayableLessonCount(in: topic)
        let totalCount = max(1, store.playableLessons(in: topic).count)
        let progressRatio = CGFloat(completedCount) / CGFloat(totalCount)
        let bannerTone: TopicAccentTone = isTopicCompleted ? .emerald : topic.accentTone

        return VStack(spacing: 0) {
            if isTopicUnlocked {
                // Unlocked Topic Banner (Smooth Frosted Accordion Header + Mini Progress Ribbon)
                VStack(spacing: 0) {
                    HStack(alignment: .center, spacing: 12) {
                        Button {
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                                expandedTopicId = (expandedTopicId == topic.id) ? nil : topic.id
                            }
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        Text("\(topic.subStage) · TOPIC \(topic.topicNumber) OF \(max(1, levelTopics.count))")
                                            .scaledFont(size: 11, weight: .bold, design: .monospaced)
                                            .foregroundStyle(.white.opacity(0.88))

                                        Text(isTopicCompleted ? "MASTERED · \(completedCount)/\(totalCount)" : "\(completedCount)/\(totalCount) DONE")
                                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(.white.opacity(0.22)))
                                    }
                                    Text(topic.title)
                                        .scaledFont(size: isExpanded ? 19 : 16.5, weight: .bold, design: .rounded)
                                        .foregroundStyle(.white)
                                    Text(topic.englishTitle)
                                        .scaledFont(size: 13, weight: .medium, design: .rounded)
                                        .foregroundStyle(.white.opacity(0.90))
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                // Elegant frosted rotating chevron disclosure pill
                                ZStack {
                                    Circle()
                                        .fill(.white.opacity(0.16))
                                        .overlay(
                                            Circle()
                                                .strokeBorder(.white.opacity(0.32), lineWidth: 1)
                                        )
                                        .frame(width: 34, height: 34)
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(.white)
                                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                                        .animation(.spring(response: 0.42, dampingFraction: 0.84), value: isExpanded)
                                }
                                .silkyHover(cornerRadius: 999, glowColor: .white, hoverScale: 1.07)
                                .accessibilityLabel(isExpanded ? "Collapse Topic \(topic.topicNumber)" : "Expand Topic \(topic.topicNumber)")
                            }
                            .contentShape(Rectangle())
                        }
                        .silkyTactile(pressedScale: 0.99)

                        Button {
                            guidebookTopic = topic
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "book.closed.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("Guidebook")
                                    .scaledFont(size: 13, weight: .bold, design: .rounded)
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(.white.opacity(0.18))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(.white.opacity(0.32), lineWidth: 1)
                                    )
                            )
                            .silkyHover(cornerRadius: 12, glowColor: .white, hoverScale: 1.035)
                        }
                        .silkyTactile(pressedScale: 0.96)
                    }
                    .padding(isExpanded ? 18 : 15)

                    // Subtle bottom progress ribbon (always visible even when collapsed)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(.black.opacity(0.16))
                            Rectangle()
                                .fill(.white.opacity(0.85))
                                .frame(width: geo.size.width * progressRatio)
                                .animation(.spring(response: 0.45, dampingFraction: 0.88), value: progressRatio)
                        }
                    }
                    .frame(height: 3)
                }
                .background(PlayPalette.bannerGradient(for: bannerTone))

                // 6 Sequential Celestial Constellation Lesson Nodes (Option B: Orbital Nodes + Star-Map Filament)
                if isExpanded {
                    celestialRoadmapDrawer(for: topic)
                        .clipped()
                        .transition(
                            .asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.985, anchor: .top)),
                                removal: .opacity.combined(with: .scale(scale: 0.985, anchor: .top))
                            )
                        )
                }
            } else {
                // Locked Topic Compact Card with Jump-Ahead Checkpoint Test CTA
                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.primary.opacity(0.06))
                            .frame(width: 44, height: 44)
                        Image(systemName: "lock.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(topic.subStage) · TOPIC \(topic.topicNumber) OF \(max(1, levelTopics.count)) · LOCKED")
                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(.secondary)
                        Text(topic.title)
                            .scaledFont(size: 15.5, weight: .bold, design: .rounded)
                            .foregroundStyle(.primary.opacity(0.82))
                        Text(topic.englishTitle)
                            .scaledFont(size: 12.5, weight: .regular, design: .rounded)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        if isCurrentLevelUnlocked {
                            jumpTestTarget = .topic(topic)
                        } else {
                            jumpTestTarget = .level(topic.level)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.shield.fill")
                                .font(.system(size: 12.5, weight: .semibold))
                            Text(isCurrentLevelUnlocked ? "Jump Here" : "Unlock \(topic.level.rawValue)")
                                .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                        }
                        .foregroundStyle(PlayPalette.readableSky(for: colorScheme))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(PlayPalette.readableSky(for: colorScheme).opacity(0.13))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(PlayPalette.readableSky(for: colorScheme).opacity(0.35), lineWidth: 1)
                                )
                        )
                        .silkyHover(cornerRadius: 999, glowColor: PlayPalette.readableSky(for: colorScheme), hoverScale: 1.035)
                    }
                    .silkyTactile(pressedScale: 0.96)
                }
                .padding(16)
                .silkyHover(cornerRadius: 20, glowColor: PlayPalette.readableSky(for: colorScheme), hoverScale: 1.006, showSheen: false)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .goldenGateSurface(cornerRadius: 20)
    }

    @ViewBuilder
    private func celestialRoadmapDrawer(for topic: PlayTopicUnit) -> some View {
        let yPositions: [CGFloat] = [92, 182, 272, 362, 452, 540]
        // Centered sweeping S-curve offsets relative to horizontal midpoint
        let xOffsetsFromCenter: [CGFloat] = [0, -64, -96, -28, 64, 0]
        let canvasHeight: CGFloat = 604

        let activeNodeIndex: Int = {
            for (idx, lesson) in topic.lessons.enumerated() {
                let isChest = lesson.kind == .bonusChest
                let isDone = isChest ? store.isTopicChestClaimed(topic.id) : store.isPlayLessonCompleted(lesson.id)
                let isUnlocked = store.isPlayLessonUnlocked(lesson, in: topic)
                if isUnlocked && !isDone {
                    return idx
                }
            }
            return max(0, topic.lessons.count - 1)
        }()

        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let amber = PlayPalette.readableAmber(for: colorScheme)

        GeometryReader { geo in
            let centerX = geo.size.width / 2
            let scaleX: CGFloat = geo.size.width < 420 ? 0.65 : 1.0
            let nodeCenters: [CGPoint] = topic.lessons.indices.map { idx in
                let dx = xOffsetsFromCenter[idx % xOffsetsFromCenter.count] * scaleX
                let y = idx < yPositions.count ? yPositions[idx] : (92 + CGFloat(idx) * 90)
                return CGPoint(x: centerX + dx, y: y)
            }
            let activeCenter = nodeCenters.indices.contains(activeNodeIndex) ? nodeCenters[activeNodeIndex] : nodeCenters.first

            ZStack(alignment: .topLeading) {
                CelestialStarfieldBackdrop(
                    activeCenter: activeCenter,
                    accentColor: emerald
                )

                CelestialConstellationTrack(
                    nodeCenters: nodeCenters,
                    activeNodeIndex: activeNodeIndex,
                    accentEmerald: emerald,
                    accentSky: sky
                )

                ForEach(Array(topic.lessons.enumerated()), id: \.element.id) { idx, lesson in
                    let pt = nodeCenters[idx]
                    let isDone = store.isPlayLessonCompleted(lesson.id)
                    let isChest = lesson.kind == .bonusChest
                    let isClaimed = isChest && store.isTopicChestClaimed(topic.id)
                    let isLessonUnlocked = store.isPlayLessonUnlocked(lesson, in: topic)
                    let isFirstIncomplete = isLessonUnlocked && !isChest && !isDone && topic.lessons.prefix(idx).allSatisfy {
                        $0.kind == .bonusChest || store.isPlayLessonCompleted($0.id)
                    }
                    let isChestReady = isChest && isLessonUnlocked && !isClaimed
                    let isNodeActive = isFirstIncomplete || isChestReady

                    let xpValue: Int = {
                        switch lesson.kind {
                        case .audioCloze: return 20
                        case .sentenceBuilder: return 25
                        case .storyEpisode: return 30
                        case .bonusChest: return 50
                        case .vocabBlitz: return 30
                        case .bossQuest: return 45
                        }
                    }()

                    // Place whisper label cleanly on the open side of each curve
                    let dx = xOffsetsFromCenter[idx % xOffsetsFromCenter.count]
                    let labelOnRight = dx < 0

                    // Centered Orbital Node with Concentric Progress Ring + Clean Launch Popover
                    let subStepsDone = isChest ? 0 : store.subLessonProgress(for: lesson.id)
                    let isGoldMastered = !isChest && subStepsDone >= 3
                    let nextSubStep = min(3, subStepsDone + 1)
                    let nextStepXP = isGoldMastered ? 15 : (nextSubStep == 1 ? xpValue : (nextSubStep == 2 ? 25 : 40))

                    CelestialOrbitalNodeButton(
                        systemIcon: activityIconName(for: lesson, isCompleted: isGoldMastered, isClaimedChest: isClaimed),
                        isAudioEqualizer: lesson.kind == .audioCloze && isNodeActive,
                        isCompleted: isGoldMastered,
                        isActive: isNodeActive,
                        isUnlocked: isLessonUnlocked,
                        isChest: isChest,
                        isClaimedChest: isClaimed,
                        completedSubSteps: subStepsDone,
                        totalSubSteps: 3
                    ) {
                        handleNodeTap(topic: topic, lesson: lesson, isUnlocked: isLessonUnlocked)
                    }
                    .popover(
                        isPresented: Binding(
                            get: { !isChest && popoverLessonId == lesson.id },
                            set: { isPresented in
                                if !isPresented && popoverLessonId == lesson.id {
                                    popoverLessonId = nil
                                }
                            }
                        ),
                        arrowEdge: .top
                    ) {
                        lessonLaunchPopoverCard(
                            topic: topic,
                            lesson: lesson,
                            nextStep: nextSubStep,
                            isGoldMastered: isGoldMastered,
                            xp: nextStepXP
                        )
                    }
                    .position(x: pt.x, y: pt.y)

                    // Box-Free Floating Whisper Label tucked beside the orb
                    Button {
                        handleNodeTap(topic: topic, lesson: lesson, isUnlocked: isLessonUnlocked)
                    } label: {
                        VStack(alignment: labelOnRight ? .leading : .trailing, spacing: 2.5) {
                            HStack(spacing: 5) {
                                if isChest {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(isLessonUnlocked ? amber : Color.secondary.opacity(0.65))
                                } else {
                                    Text(lesson.code)
                                        .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                                        .foregroundStyle(isLessonUnlocked ? Color.primary : Color.secondary.opacity(0.65))
                                }
                                Text(lesson.title)
                                    .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                                    .foregroundStyle(isLessonUnlocked ? Color.primary : Color.secondary.opacity(0.65))
                                    .lineLimit(1)
                            }

                            Text(whisperSubtitle(
                                isMastered: isGoldMastered,
                                isActive: isNodeActive,
                                isChest: isChest,
                                subStepsDone: subStepsDone,
                                xp: xpValue
                            ))
                            .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                            .foregroundStyle(
                                isGoldMastered
                                    ? Color(red: 0.94, green: 0.75, blue: 0.27)
                                    : (subStepsDone > 0 ? emerald.opacity(0.92) : (isNodeActive ? Color.secondary : Color.secondary.opacity(0.55)))
                            )
                            .lineLimit(1)
                        }
                        .frame(width: min(215, max(125, geo.size.width * 0.34)), alignment: labelOnRight ? .leading : .trailing)
                    }
                    .buttonStyle(.plain)
                    .position(
                        x: labelOnRight
                            ? pt.x + (isNodeActive ? 54 : 44) + min(215, max(125, geo.size.width * 0.34)) / 2
                            : pt.x - (isNodeActive ? 54 : 44) - min(215, max(125, geo.size.width * 0.34)) / 2,
                        y: pt.y
                    )
                }
            }
        }
        .frame(height: canvasHeight)
    }

    private func whisperSubtitle(isMastered: Bool, isActive: Bool, isChest: Bool, subStepsDone: Int = 0, xp: Int) -> String {
        if isChest {
            return isMastered ? "✓ Claimed" : (isActive ? "Ready · +\(xp) XP" : "+\(xp) XP")
        }
        if isMastered { return "★ 3/3 Mastered" }
        if subStepsDone > 0 { return "\(subStepsDone)/3 completed" }
        if isActive { return "Up Next · +\(xp) XP" }
        return "+\(xp) XP"
    }

    private func inCanvasLessonLaunchCard(
        topic: PlayTopicUnit,
        lesson: PlayLessonNode,
        nextStep: Int,
        isGoldMastered: Bool,
        xp: Int,
        cardWidth: CGFloat,
        pointerOffsetX: CGFloat,
        pointsDown: Bool
    ) -> some View {
        let isDark = colorScheme == .dark
        let fillSurface = LVPalette.surfaceElevated(for: colorScheme)
        let topRim = LVPalette.specularTopRim(for: colorScheme)
        let hairline = LVPalette.hairline(for: colorScheme)
        let cardShape = RoundedRectangle(cornerRadius: LVRadius.domeInner, style: .continuous)

        return VStack(spacing: 0) {
            if !pointsDown {
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(fillSurface)
                    .frame(width: 12, height: 12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .strokeBorder(topRim.opacity(0.65), lineWidth: 1)
                    )
                    .rotationEffect(.degrees(45))
                    .offset(x: pointerOffsetX, y: 6)
                    .zIndex(0)
            }

            lessonLaunchPopoverCard(
                topic: topic,
                lesson: lesson,
                nextStep: nextStep,
                isGoldMastered: isGoldMastered,
                xp: xp
            )
            .frame(width: max(cardWidth, 316))
            .background {
                ZStack {
                    cardShape.fill(.ultraThinMaterial)
                    cardShape.fill(fillSurface)
                    cardShape.fill(
                        LVPalette.spotlightDomeGradient(isGold: isGoldMastered || nextStep >= 3, for: colorScheme)
                    )
                }
            }
            .clipShape(cardShape)
            .overlay {
                cardShape.strokeBorder(
                    LinearGradient(
                        colors: [topRim, hairline],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            }
            .shadow(color: Color.black.opacity(isDark ? 0.54 : 0.16), radius: 24, y: 12)
            .zIndex(1)

            if pointsDown {
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(fillSurface)
                    .frame(width: 12, height: 12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .strokeBorder(hairline, lineWidth: 1)
                    )
                    .rotationEffect(.degrees(45))
                    .offset(x: pointerOffsetX, y: -6)
                    .zIndex(0)
            }
        }
    }

    private func lessonLaunchPopoverCard(
        topic: PlayTopicUnit,
        lesson: PlayLessonNode,
        nextStep: Int,
        isGoldMastered: Bool,
        xp: Int
    ) -> some View {
        let isGold = isGoldMastered || nextStep >= 3
        let accent: Color = isGold
            ? LVPalette.gold(for: colorScheme)
            : (nextStep == 2 ? LVPalette.emerald(for: colorScheme) : LVPalette.sapphire(for: colorScheme))
        let currentNumber = isGoldMastered ? 3 : nextStep
        let launchStep = isGoldMastered ? 1 : nextStep
        let completedCount = store.subLessonProgress(for: lesson.id)
        let savedResumeBadge = store.savedCheckpointBadge(lessonId: lesson.id, subStep: launchStep)
        let emerald = LVPalette.emerald(for: colorScheme)
        let stageSubtitle: String = {
            if isGoldMastered { return "3/3 Mastered · Practice anytime" }
            if lesson.kind == .storyEpisode { return "Interactive story episode" }
            if lesson.kind == .bossQuest { return "Roleplay quest · 3 goals" }
            switch nextStep {
            case 1: return "Next: 1/3 Learn · 6 cards"
            case 2: return "Next: 2/3 Practice · 6 cards"
            default: return "Next: 3/3 Master · 8 cards"
            }
        }()
        let ctaLabel: String = {
            if isGoldMastered { return "Practice Again" }
            if lesson.kind == .storyEpisode || lesson.kind == .bossQuest { return "Start Lesson" }
            switch nextStep {
            case 1: return "Start 1/3 Learn"
            case 2: return "Start 2/3 Practice"
            default: return "Start 3/3 Master"
            }
        }()

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center, spacing: 8) {
                    HStack(spacing: 5) {
                        Image(systemName: activityIconName(for: lesson, isCompleted: false, isClaimedChest: false))
                            .font(.system(size: 10.5, weight: .bold))
                        Text("\(lesson.code) · \(lesson.kind.displayLabel.uppercased())")
                            .lvFont(11, weight: .bold)
                            .tracking(0.4)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundStyle(accent)

                    Spacer(minLength: 6)

                    Text("\(completedCount)/3")
                        .lvFont(11.5, weight: .bold, monospacedDigits: true)
                        .foregroundStyle(accent)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(accent.opacity(0.14))
                                .overlay(Capsule(style: .continuous).strokeBorder(accent.opacity(0.30), lineWidth: 1))
                        )
                }

                Text(lesson.title)
                    .lvFont(17.5, weight: .bold)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let savedResumeBadge {
                    HStack(spacing: 5) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(savedResumeBadge)
                            .lvFont(12, weight: .bold)
                    }
                    .foregroundStyle(emerald)
                } else {
                    Text(stageSubtitle)
                        .lvFont(13, weight: .medium)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // Luminous 3-step segmented progress rail
            HStack(spacing: 5) {
                ForEach(1...3, id: \.self) { step in
                    let isDone = step <= completedCount
                    let isNext = !isGoldMastered && step == currentNumber
                    Capsule(style: .continuous)
                        .fill(
                            isDone
                                ? accent
                                : (isNext ? accent.opacity(0.32) : LVPalette.hairline(for: colorScheme))
                        )
                        .frame(height: 4.5)
                        .shadow(color: isDone ? accent.opacity(0.45) : .clear, radius: 4)
                }
            }

            Button {
                popoverLessonId = nil
                store.prefetchPlaySubLesson(topic: topic, kind: lesson.kind)
                withAnimation(reduceMotion ? .none : LVMotion.stageTransition) {
                    activeActivity = PlayActivitySelection(
                        topic: topic,
                        lesson: lesson,
                        initialSubStep: launchStep
                    )
                }
            } label: {
                HStack(spacing: 8) {
                    Text(savedResumeBadge != nil ? "Resume Lesson" : ctaLabel)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 6)
                    Text("+\(xp) XP")
                        .lvFont(12.5, weight: .bold, monospacedDigits: true)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .opacity(0.92)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(LVPrimaryPillButtonStyle(isGold: isGold))
        }
        .padding(18)
        .frame(width: 316)
        .presentationCompactAdaptation(.popover)
    }

    /// Always returns the real activity glyph (never a repetitive generic padlock) for Option 2 centered orbs.
    private func activityIconName(for lesson: PlayLessonNode, isCompleted: Bool, isClaimedChest: Bool) -> String {
        if lesson.kind == .bonusChest {
            return isClaimedChest ? "checkmark" : "shippingbox.fill"
        }
        if isCompleted { return "checkmark" }
        switch lesson.kind {
        case .audioCloze: return "headphones"
        case .sentenceBuilder: return "square.grid.2x2.fill"
        case .storyEpisode: return "book.fill"
        case .vocabBlitz: return "bolt.fill"
        case .bossQuest: return "crown.fill"
        case .bonusChest: return "shippingbox.fill"
        }
    }

    private func iconName(for lesson: PlayLessonNode, isCompleted: Bool, isClaimedChest: Bool, isLocked: Bool) -> String {
        if isLocked { return "lock.fill" }
        if lesson.kind == .bonusChest {
            return isClaimedChest ? "checkmark" : "shippingbox.fill"
        }
        if isCompleted { return "checkmark" }
        switch lesson.kind {
        case .audioCloze: return "waveform"
        case .sentenceBuilder: return "square.grid.2x2.fill"
        case .storyEpisode: return "bubble.left.and.bubble.right.fill"
        case .vocabBlitz: return "bolt.fill"
        case .bossQuest: return "crown.fill"
        case .bonusChest: return "shippingbox.fill"
        }
    }

    private func statusTag(_ label: String, color: Color) -> some View {
        Text(label)
            .scaledFont(size: 11, weight: .bold, design: .rounded)
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.14)))
    }

    private func handleNodeTap(topic: PlayTopicUnit, lesson: PlayLessonNode, isUnlocked: Bool) {
        guard isUnlocked else {
            flashBanner("Finish the previous lesson in Topic \(topic.topicNumber) first to unlock \"\(lesson.title)\".")
            return
        }
        if lesson.kind == .bonusChest {
            let gained = store.claimTopicChest(topicId: topic.id)
            if gained > 0 {
                PlaySoundFXEngine.shared.play(.celebrate, enabled: store.playProfile.soundEffectsEnabled)
                flashBanner("+\(gained) XP · \(topic.subStage) Topic \(topic.topicNumber) Chest unlocked!")
            } else {
                flashBanner("Chest already claimed for Topic \(topic.topicNumber).")
            }
            return
        }
        withAnimation(reduceMotion ? .none : LVMotion.popoverOpen) {
            if popoverLessonId == lesson.id {
                popoverLessonId = nil
            } else {
                popoverLessonId = lesson.id
                scrollTracker.popoverOpenOffset = scrollTracker.currentOffset
            }
        }
        store.prefetchPlaySubLesson(topic: topic, kind: lesson.kind)
    }

    // MARK: - Daily Quests & Compact League Rail

    private var questsAndLeagueSidebar: some View {
        let dailyGoal = max(1, store.playProfile.dailyXPGoal)
        let dailyRatio = min(1.0, Double(store.playProfile.dailyXPEarned) / Double(dailyGoal))
        let pct = min(100, Int(dailyRatio * 100))
        let doneCount = store.playProfile.dailyQuests.filter(\.isCompleted).count
        let totalQuests = store.playProfile.dailyQuests.count
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let amber = PlayPalette.readableAmber(for: colorScheme)

        return VStack(alignment: .leading, spacing: 16) {
            // Fancy Daily Quests Card (Animated XP Ring · Per-Quest Icon Medallions · Luminous Gradient Bars)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    // Animated Radial Daily XP Goal Ring
                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.09), lineWidth: 4.5)
                        Circle()
                            .trim(from: 0, to: max(0.02, dailyRatio))
                            .stroke(
                                AngularGradient(
                                    colors: [sky, emerald, amber, sky],
                                    center: .center
                                ),
                                style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(.spring(response: 0.65, dampingFraction: 0.84), value: dailyRatio)

                        if dailyRatio >= 1.0 {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(emerald)
                        } else {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(amber)
                        }
                    }
                    .frame(width: 38, height: 38)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Daily Quests")
                            .scaledFont(size: 16.5, weight: .bold, design: .rounded)
                        Text("\(store.playProfile.dailyXPEarned) / \(store.playProfile.dailyXPGoal) XP · \(pct)%")
                            .scaledFont(size: 11.5, weight: .semibold, design: .monospaced)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    HStack(spacing: 4) {
                        if doneCount == totalQuests && totalQuests > 0 {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10.5, weight: .bold))
                        }
                        Text("\(doneCount)/\(totalQuests)")
                            .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                            .monospacedDigit()
                    }
                    .foregroundStyle(doneCount == totalQuests ? emerald : sky)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill((doneCount == totalQuests ? emerald : sky).opacity(0.14))
                            .overlay(
                                Capsule()
                                    .strokeBorder((doneCount == totalQuests ? emerald : sky).opacity(0.32), lineWidth: 1)
                            )
                    )
                }

                VStack(spacing: 10) {
                    ForEach(store.playProfile.dailyQuests) { quest in
                        DailyQuestItemCard(quest: quest)
                    }
                }

                if doneCount == totalQuests && totalQuests > 0 {
                    HStack(spacing: 8) {
                        Image(systemName: "rosette")
                            .font(.system(size: 13, weight: .bold))
                        Text("All Daily Quests Mastered!")
                            .scaledFont(size: 12, weight: .bold, design: .rounded)
                        Spacer()
                    }
                    .foregroundStyle(emerald)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(emerald.opacity(0.13))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .strokeBorder(emerald.opacity(0.32), lineWidth: 1)
                            )
                    )
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
                }
            }
            .padding(16)
            .goldenGateSurface(cornerRadius: 18)

            // Compact Weekly League Card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.currentRankProgress.divisionTitle)
                            .scaledFont(size: 16, weight: .bold, design: .rounded)
                        HStack(spacing: 5) {
                            Circle()
                                .fill(store.isUsingCloudLeague ? PlayPalette.readableEmerald(for: colorScheme) : Color.secondary.opacity(0.5))
                                .frame(width: 7, height: 7)
                            Text(store.isUsingCloudLeague ? "Live D1 · \(store.playProfile.cloudRoomCode)" : "Lifetime XP Rank")
                                .scaledFont(size: 12, weight: .medium, design: .rounded)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button(action: onOpenLeague) {
                        Text("Full Board →")
                            .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                            .foregroundStyle(PlayPalette.readableSky(for: colorScheme))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(PlayPalette.readableSky(for: colorScheme).opacity(0.10)))
                            .silkyHover(cornerRadius: 999, glowColor: PlayPalette.readableSky(for: colorScheme), hoverScale: 1.04)
                    }
                    .silkyTactile(pressedScale: 0.96)
                }

                let topRows = Array(store.sortedLeagueStandings().prefix(4))
                ForEach(topRows) { row in
                    Button(action: onOpenLeague) {
                        HStack(spacing: 10) {
                            Text("\(row.rank)")
                                .scaledFont(size: 12, weight: .bold, design: .monospaced)
                                .monospacedDigit()
                                .frame(width: 18)
                                .foregroundStyle(row.rank <= 3 ? PlayPalette.readableAmber(for: colorScheme) : .secondary)
                            PlayAvatarCrestView(avatarId: row.avatarId, frameId: row.avatarFrameId, size: 24)
                            Text(row.name)
                                .scaledFont(size: 13, weight: row.isCurrentUser ? .bold : .medium, design: .rounded)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer()
                            Text("\(row.weeklyXP) XP")
                                .scaledFont(size: 12, weight: .bold, design: .monospaced)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(row.isCurrentUser ? PlayPalette.readableSky(for: colorScheme).opacity(0.14) : Color.primary.opacity(0.035))
                        )
                        .silkyHover(cornerRadius: 11, glowColor: PlayPalette.readableSky(for: colorScheme), hoverScale: 1.015, showSheen: false)
                    }
                    .silkyTactile(pressedScale: 0.985)
                }
            }
            .padding(16)
            .goldenGateSurface(cornerRadius: 18)
        }
    }

    private func flashBanner(_ text: String) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            bannerMessage = text
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            withAnimation(.easeOut(duration: 0.25)) {
                if bannerMessage == text { bannerMessage = nil }
            }
        }
    }
}

// MARK: - Fancy Daily Quest Row (Tinted Medallion · Luminous Gradient Bar · Silky Hover)

private struct DailyQuestItemCard: View {
    let quest: DailyQuestProgress

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered: Bool = false

    private var accentTone: TopicAccentTone {
        if quest.isCompleted { return .emerald }
        switch quest.id {
        case "q_builder": return .sky
        case "q_match":   return .gold
        case "q_story":   return .royal
        default:          return .teal
        }
    }

    private var iconName: String {
        if quest.isCompleted { return "checkmark" }
        switch quest.id {
        case "q_builder": return "square.grid.2x2.fill"
        case "q_match":   return "bolt.fill"
        case "q_story":   return "bubble.left.and.bubble.right.fill"
        default:          return "star.fill"
        }
    }

    private var accentColor: Color {
        PlayPalette.primaryColor(for: accentTone)
    }

    private var progressRatio: Double {
        min(1.0, Double(quest.progress) / Double(max(1, quest.goal)))
    }

    var body: some View {
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        HStack(alignment: .center, spacing: 11) {
            // Tinted Icon Medallion
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                accentColor.opacity(quest.isCompleted ? 0.95 : (isHovered ? 0.28 : 0.18)),
                                accentColor.opacity(quest.isCompleted ? 0.78 : (isHovered ? 0.18 : 0.10))
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(accentColor.opacity(quest.isCompleted ? 0.55 : 0.34), lineWidth: 1)
                    )
                    .frame(width: 34, height: 34)

                Image(systemName: iconName)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(quest.isCompleted ? .white : accentColor)
                    .scaleEffect(isHovered && !reduceMotion ? 1.12 : 1.0)
            }
            .shadow(color: accentColor.opacity(isHovered || quest.isCompleted ? 0.30 : 0.0), radius: 8, y: 2)

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top, spacing: 6) {
                    Text(quest.title)
                        .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                        .strikethrough(quest.isCompleted)
                        .foregroundStyle(quest.isCompleted ? .secondary : .primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // Golden XP Reward Pill
                    Text(quest.isCompleted ? "Claimed" : "+\(quest.rewardXP) XP")
                        .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(quest.isCompleted ? emerald : amber)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill((quest.isCompleted ? emerald : amber).opacity(isHovered ? 0.22 : 0.13))
                        )
                }

                // Custom Luminous Gradient Progress Bar + Step Counter
                HStack(spacing: 8) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary.opacity(0.08))

                            if progressRatio > 0 {
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [accentColor.opacity(0.85), accentColor],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: max(8, geo.size.width * progressRatio))
                                    .shadow(color: accentColor.opacity(0.45), radius: 4, y: 0)
                                    .animation(.spring(response: 0.45, dampingFraction: 0.84), value: progressRatio)
                            }
                        }
                    }
                    .frame(height: 6.5)

                    Text("\(quest.progress)/\(quest.goal)")
                        .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(quest.isCompleted ? emerald : .secondary)
                }
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(
                    quest.isCompleted
                    ? emerald.opacity(colorScheme == .dark ? 0.08 : 0.06)
                    : Color.primary.opacity(isHovered ? 0.065 : 0.04)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            isHovered
                            ? accentColor.opacity(0.45)
                            : (quest.isCompleted ? emerald.opacity(0.28) : Color.primary.opacity(0.08)),
                            lineWidth: 1
                        )
                )
        )
        .scaleEffect(isHovered && !reduceMotion ? 1.016 : 1.0)
        .shadow(
            color: isHovered ? accentColor.opacity(colorScheme == .dark ? 0.22 : 0.14) : .clear,
            radius: isHovered ? 10 : 0,
            y: isHovered ? 4 : 0
        )
        .animation(.spring(response: 0.34, dampingFraction: 0.85), value: isHovered)
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

private extension PlayfulPathNativeView {
    private func handleStreamScrollOffset(_ scrollOffset: CGFloat) {
        scrollTracker.currentOffset = scrollOffset
        if popoverLessonId != nil && abs(scrollOffset - scrollTracker.popoverOpenOffset) > 140 {
            withAnimation(reduceMotion ? .none : LVMotion.popoverClose) {
                popoverLessonId = nil
            }
        }
        let topicCount = levelTopics.count
        let unlocked = isCurrentLevelUnlocked
        if scrollTracker.cachedTopicCount != topicCount || scrollTracker.cachedLevelUnlocked != unlocked {
            scrollTracker.cachedTopicCount = topicCount
            scrollTracker.cachedLevelUnlocked = unlocked
            scrollTracker.cachedAnchors = Self.computeTopicAnchorYs(
                topicCount: topicCount,
                lessonsPerTopic: 6,
                isLevelUnlocked: unlocked
            )
        }
        let topicAnchors = scrollTracker.cachedAnchors
        var resolved = 1
        for (topicNum, anchorY) in topicAnchors {
            if scrollOffset + 135 >= anchorY {
                resolved = topicNum
            }
        }
        if resolved != visibleTopicNumber {
            visibleTopicNumber = resolved
        }
        let completedCount = store.playProfile.completedLessonIds.count
        if scrollTracker.cachedCompletedCount != completedCount || scrollTracker.cachedCourseLevel != store.courseLevel {
            scrollTracker.cachedCompletedCount = completedCount
            scrollTracker.cachedCourseLevel = store.courseLevel
            scrollTracker.cachedActiveTopicNum = store.activePlayTopicNumber(for: store.courseLevel)
        }
        let activeNum = scrollTracker.cachedActiveTopicNum
        let activeAnchorY = topicAnchors.first(where: { $0.topicNumber == activeNum })?.y ?? 0
        let shouldShow = abs(scrollOffset - activeAnchorY) > 320
        if shouldShow != showScrollToActiveButton {
            withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                showScrollToActiveButton = shouldShow
            }
        }
    }

    static func computeTopicAnchorYs(topicCount: Int, lessonsPerTopic: Int, isLevelUnlocked: Bool) -> [(topicNumber: Int, y: CGFloat)] {
        let nodeStepY: CGFloat = 92
        let gateTopGap: CGFloat = 38
        let gateBottomGap: CGFloat = 122
        let lockedBannerOffset: CGFloat = isLevelUnlocked ? 0 : 210
        let initialTopY: CGFloat = (isLevelUnlocked ? 68 : 48) + lockedBannerOffset

        var anchors: [(topicNumber: Int, y: CGFloat)] = []
        var cursorY: CGFloat = initialTopY
        for tIdx in 0..<topicCount {
            if tIdx > 0 {
                cursorY += gateTopGap
                anchors.append((tIdx + 1, cursorY - 76))
                cursorY += gateBottomGap
            } else {
                anchors.append((1, 0))
            }
            cursorY += CGFloat(lessonsPerTopic) * nodeStepY
        }
        return anchors
    }
}

private struct LegacyStreamScrollSensorModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, iOS 18.0, *) {
            content
        } else {
            content.background(
                GeometryReader { contentGeo in
                    Color.clear.preference(
                        key: StreamScrollOffsetPreferenceKey.self,
                        value: contentGeo.frame(in: .named("celestialStream")).minY
                    )
                }
            )
        }
    }
}

private struct StreamScrollObserverModifier: ViewModifier {
    let onScrollOffsetChange: (CGFloat) -> Void

    func body(content: Content) -> some View {
        if #available(macOS 15.0, iOS 18.0, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top
            } action: { _, newOffset in
                onScrollOffsetChange(newOffset)
            }
        } else {
            content.onPreferenceChange(StreamScrollOffsetPreferenceKey.self) { topMinY in
                onScrollOffsetChange(-topMinY)
            }
        }
    }
}

private struct StreamScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
