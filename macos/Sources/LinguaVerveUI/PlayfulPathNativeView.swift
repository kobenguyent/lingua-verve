import SwiftUI
import LinguaVerveCore

/// Active lesson launch target for the playful learning sheets.
public struct PlayActivitySelection: Identifiable, Hashable {
    public let id: String
    public let topic: PlayTopicUnit
    public let lesson: PlayLessonNode

    public init(topic: PlayTopicUnit, lesson: PlayLessonNode) {
        self.id = "\(topic.id)::\(lesson.id)"
        self.topic = topic
        self.lesson = lesson
    }
}

/// Multi-Topic German A1–C2 Stepping-Stone Journey Path (12 Topics × 6 Lessons per Level).
public struct PlayfulPathNativeView: View {
    @Bindable var store: CurriculumStore
    public var showEmbeddedHud: Bool
    public var onOpenProfile: () -> Void
    public var onOpenLeague: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedTopicFilter: Int? = nil // nil = All 12 Topics
    @State private var expandedTopicId: String? = nil
    @State private var guidebookTopic: PlayTopicUnit? = nil
    @State private var activeActivity: PlayActivitySelection? = nil
    @State private var jumpTestTarget: PlayJumpTestTarget? = nil
    @State private var bannerMessage: String? = nil

    public init(
        store: CurriculumStore,
        showEmbeddedHud: Bool = true,
        onOpenProfile: @escaping () -> Void,
        onOpenLeague: @escaping () -> Void
    ) {
        self.store = store
        self.showEmbeddedHud = showEmbeddedHud
        self.onOpenProfile = onOpenProfile
        self.onOpenLeague = onOpenLeague
    }

    private var levelTopics: [PlayTopicUnit] {
        GermanPlayCatalog.topics(for: store.courseLevel)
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
        let activeNum = store.activePlayTopicNumber(for: level)
        if let active = GermanPlayCatalog.topics(for: level).first(where: { $0.topicNumber == activeNum }) {
            expandedTopicId = active.id
        } else {
            expandedTopicId = GermanPlayCatalog.topics(for: level).first?.id
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Live Play HUD (shown only when not hosted inside the unified Study Command Bar)
            if showEmbeddedHud {
                playHudBar
            }

            // Transient XP / Chest Celebration Toast
            if let message = bannerMessage {
                HStack(spacing: 10) {
                    AnimatedXPGemEmblem(size: 16)
                    Text(message)
                        .scaledFont(size: 13.5, weight: .semibold, design: .rounded)
                        .foregroundStyle(.primary)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(PlayPalette.readableSky(for: colorScheme).opacity(0.14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(PlayPalette.readableSky(for: colorScheme).opacity(0.35), lineWidth: 1)
                        )
                )
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            // Unclipped CEFR A1–C2 Pill Switcher + 12-Topic Filter Strip
            levelAndTopicFilterCard

            // Responsive Main Content: Multi-Topic Path + Quests/League Side Rail
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 22) {
                    multiTopicPathColumn
                        .frame(maxWidth: .infinity)
                    questsAndLeagueSidebar
                        .frame(width: 340)
                }
                VStack(alignment: .leading, spacing: 18) {
                    multiTopicPathColumn
                    questsAndLeagueSidebar
                }
            }
        }
        .sheet(item: $guidebookTopic) { topic in
            TopicGuidebookSheetView(topic: topic)
                .applyAppFontScale(store)
        }
        .sheet(item: $activeActivity) { selection in
            activityDestination(for: selection)
                .applyAppFontScale(store)
        }
        .sheet(item: $jumpTestTarget) { target in
            PlayJumpTestSheetView(store: store, target: target) { gainedXP in
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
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
            }
            .applyAppFontScale(store)
        }
        .onAppear {
            if expandedTopicId == nil {
                syncExpandedTopicToActive(for: store.courseLevel)
            }
            store.scheduleCloudSync()
        }
        .onChange(of: store.courseLevel) { _, newLevel in
            syncExpandedTopicToActive(for: newLevel)
        }
    }

    @ViewBuilder
    private func activityDestination(for selection: PlayActivitySelection) -> some View {
        switch selection.lesson.kind {
        case .sentenceBuilder, .vocabBlitz, .audioCloze:
            PlayMiniGameView(store: store, topic: selection.topic, lesson: selection.lesson) { gained in
                handleLessonCompletionCelebration(topic: selection.topic, lesson: selection.lesson, gained: gained)
            }
        case .storyEpisode, .bossQuest:
            PlayStoryAndQuestView(store: store, topic: selection.topic, lesson: selection.lesson) { gained in
                handleLessonCompletionCelebration(topic: selection.topic, lesson: selection.lesson, gained: gained)
            }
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

                Divider().frame(height: 14)

                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(PlayPalette.readableRose(for: colorScheme))
                    Text("\(store.playProfile.hearts)")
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
                    PlayAvatarCrestView(avatarId: store.playProfile.avatarId, size: 24)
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

    // MARK: - Unclipped CEFR A1–C2 Switcher + 12-Topic Quick Filter

    private var levelAndTopicFilterCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("CEFR")
                    .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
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
                                HStack(spacing: 5) {
                                    if !isUnlocked {
                                        Image(systemName: "lock.fill")
                                            .font(.system(size: 10.5, weight: .bold))
                                    }
                                    Text(level.rawValue)
                                        .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                                }
                                .foregroundStyle(isSelected ? .white : (isUnlocked ? .primary : .secondary))
                                .padding(.horizontal, isUnlocked ? 16 : 13)
                                .padding(.vertical, 7)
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
                                            y: isSelected ? 3.5 : 0
                                        )
                                )
                                .silkyHover(
                                    cornerRadius: 999,
                                    glowColor: isUnlocked ? PlayPalette.primaryColor(for: tone) : PlayPalette.readableSky(for: colorScheme),
                                    hoverScale: 1.035
                                )
                            }
                            .silkyTactile(pressedScale: 0.96)
                            .help(isUnlocked ? "CEFR \(level.rawValue) unlocked" : "CEFR \(level.rawValue) locked · Take placement test to jump ahead")
                        }
                    }
                    .padding(.top, 2)
                    .padding(.bottom, 6) // Prevents 3D bottom lip clipping
                }

                Spacer(minLength: 4)

                let unlockedCount = levelTopics.filter { store.isPlayTopicUnlocked($0) }.count
                Text("\(unlockedCount)/12 Topics Unlocked")
                    .scaledFont(size: 12, weight: .medium, design: .monospaced)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Divider().opacity(0.45)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(levelTopics) { topic in
                        let isUnlocked = store.isPlayTopicUnlocked(topic)
                        let isCompleted = store.isPlayTopicCompleted(topic)
                        let isActive = expandedTopicId == topic.id
                        let firstWord = (topic.title.components(separatedBy: " ").first ?? topic.title)
                            .trimmingCharacters(in: CharacterSet(charactersIn: ",&:;–—"))
                        topicNavigatorChip(
                            number: topic.topicNumber,
                            title: firstWord,
                            tone: isCompleted ? .emerald : topic.accentTone,
                            isActive: isActive,
                            isUnlocked: isUnlocked,
                            isCompleted: isCompleted
                        ) {
                            if isUnlocked {
                                withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                                    selectedTopicFilter = nil
                                    expandedTopicId = topic.id
                                }
                            } else if isCurrentLevelUnlocked {
                                jumpTestTarget = .topic(topic)
                            } else {
                                jumpTestTarget = .level(store.courseLevel)
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
                .padding(.trailing, 24)
            }
            .mask(
                HStack(spacing: 0) {
                    Rectangle().fill(.black)
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 28)
                }
            )
        }
        .padding(16)
        .goldenGateSurface(cornerRadius: 18)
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

    // MARK: - Multi-Topic Stepping-Stone Stream (Level-by-Level & Topic-by-Topic)

    private var multiTopicPathColumn: some View {
        // VStack (instead of LazyVStack) guarantees buttery-smooth sibling layout interpolation during topic accordion open/close
        VStack(spacing: 14) {
            if !isCurrentLevelUnlocked {
                lockedLevelHeroCard(for: store.courseLevel)
            }
            ForEach(visibleTopics) { topic in
                topicUnitCard(topic)
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: expandedTopicId)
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
                                        Text("\(topic.subStage) · TOPIC \(topic.topicNumber) OF 12")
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
                        Text("\(topic.subStage) · TOPIC \(topic.topicNumber) OF 12 · LOCKED")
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
        let rowHeight: CGFloat = 86
        let rowSpacing: CGFloat = 12
        let railWidth: CGFloat = 200
        let topPad: CGFloat = 26
        let leadPad: CGFloat = 22
        // Sweeping, sculptural S-curve across the 200pt constellation canvas
        let orbCenterXInRail: [CGFloat] = [62, 112, 148, 112, 62, 112]

        let nodeCenters: [CGPoint] = topic.lessons.indices.map { idx in
            let cx = leadPad + orbCenterXInRail[idx % orbCenterXInRail.count]
            let cy = topPad + CGFloat(idx) * (rowHeight + rowSpacing) + rowHeight / 2
            return CGPoint(x: cx, y: cy)
        }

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

        let activeCenter = nodeCenters.indices.contains(activeNodeIndex) ? nodeCenters[activeNodeIndex] : nodeCenters.first
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let sky = PlayPalette.readableSky(for: colorScheme)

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

            constellationLessonRows(
                topic: topic,
                rowHeight: rowHeight,
                rowSpacing: rowSpacing,
                railWidth: railWidth,
                orbCenterXInRail: orbCenterXInRail,
                cardMaxWidth: .infinity
            )
            .padding(.leading, leadPad)
            .padding(.trailing, 24)
            .padding(.top, topPad)
            .padding(.bottom, 26)
        }
    }

    @ViewBuilder
    private func constellationLessonRows(
        topic: PlayTopicUnit,
        rowHeight: CGFloat,
        rowSpacing: CGFloat,
        railWidth: CGFloat,
        orbCenterXInRail: [CGFloat],
        cardMaxWidth: CGFloat
    ) -> some View {
        VStack(alignment: .leading, spacing: rowSpacing) {
            ForEach(Array(topic.lessons.enumerated()), id: \.element.id) { idx, lesson in
                let isDone = store.isPlayLessonCompleted(lesson.id)
                let isChest = lesson.kind == .bonusChest
                let isClaimed = isChest && store.isTopicChestClaimed(topic.id)
                let isLessonUnlocked = store.isPlayLessonUnlocked(lesson, in: topic)
                let isFirstIncomplete = isLessonUnlocked && !isChest && !isDone && topic.lessons.prefix(idx).allSatisfy {
                    $0.kind == .bonusChest || store.isPlayLessonCompleted($0.id)
                }
                let isChestReady = isChest && isLessonUnlocked && !isClaimed
                let isNodeActive = isFirstIncomplete || isChestReady
                let isNodeMastered = isChest ? isClaimed : isDone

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

                let subtitleText: String = isClaimed ? "Milestone Reward Claimed · +50 XP" : lesson.subtitle
                let orbX = orbCenterXInRail[idx % orbCenterXInRail.count]

                HStack(spacing: 18) {
                    Color.clear
                        .frame(width: railWidth, height: rowHeight)
                        .overlay(alignment: .topLeading) {
                            CelestialOrbitalNodeButton(
                                systemIcon: iconName(
                                    for: lesson,
                                    isCompleted: isDone,
                                    isClaimedChest: isClaimed,
                                    isLocked: !isLessonUnlocked
                                ),
                                isAudioEqualizer: lesson.kind == .audioCloze && isNodeActive,
                                isCompleted: isDone,
                                isActive: isNodeActive,
                                isUnlocked: isLessonUnlocked,
                                isChest: isChest,
                                isClaimedChest: isClaimed
                            ) {
                                handleNodeTap(topic: topic, lesson: lesson, isUnlocked: isLessonUnlocked)
                            }
                            .position(x: orbX, y: rowHeight / 2)
                        }

                    CelestialLessonCardView(
                        code: isChest ? nil : lesson.code,
                        isChest: isChest,
                        title: lesson.title,
                        subtitle: subtitleText,
                        xpLabel: "+\(xpValue) XP",
                        isCompleted: isNodeMastered,
                        isActive: isNodeActive,
                        isUnlocked: isLessonUnlocked
                    ) {
                        handleNodeTap(topic: topic, lesson: lesson, isUnlocked: isLessonUnlocked)
                    }
                    .frame(maxWidth: cardMaxWidth, alignment: .leading)
                }
                .frame(height: rowHeight)
            }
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
        activeActivity = PlayActivitySelection(topic: topic, lesson: lesson)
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
                            PlayAvatarCrestView(avatarId: row.avatarId, size: 24)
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
