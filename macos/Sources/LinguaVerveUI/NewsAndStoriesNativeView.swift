import SwiftUI
import LinguaVerveCore

public struct NewsAndStoriesNativeView: View {
    @Bindable var store: CurriculumStore
    @Binding var showAISettingsSheet: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL

    // Library Filter & Selection State
    @State private var filterTab: NewsStoryFilterTab = .all
    @State private var filterByCurrentLevel: Bool = true
    @State private var selectedArticle: NewsStoryArticle? = nil
    @State private var activeStage: NewsStoryStudyStage = .read

    // Live RSS Headlines & AI Generation State
    @State private var liveHeadlines: [NewsHeadlineItem] = []
    @State private var isFetchingHeadlines: Bool = false
    @State private var showHeadlinesDrawer: Bool = false
    @State private var showAllHeadlines: Bool = false
    @State private var adaptingHeadlineId: String? = nil
    @State private var isReAdaptingOpenArticle: Bool = false
    @State private var statusBanner: String? = nil
    @State private var errorBanner: String? = nil

    // Creation Sheets
    @State private var showStoryGeneratorSheet: Bool = false
    @State private var selectedTopicPreset: NewsStoryTopicPreset = .dailyLife
    @State private var customStoryTopic: String = ""
    @State private var isGeneratingStory: Bool = false

    @State private var showPasteArticleSheet: Bool = false
    @State private var customArticleTitle: String = ""
    @State private var customArticleText: String = ""
    @State private var isAdaptingCustomArticle: Bool = false

    // Reader Interactive State (reset per article)
    @State private var showAllTranslations: Bool = false
    @State private var revealedParagraphIds: Set<String> = []
    @State private var expandedKeywordId: String? = nil
    @State private var showGroundingDetails: Bool = false
    @State private var recallModeKeywords: Bool = false
    @State private var revealedRecallKeywordIds: Set<String> = []

    // Quiz State
    @State private var selectedQuizAnswers: [String: Int] = [:]
    @State private var quizSubmitted: Bool = false
    @State private var lastQuizXPEarned: Int = 0

    public init(store: CurriculumStore, showAISettingsSheet: Binding<Bool>) {
        self.store = store
        self._showAISettingsSheet = showAISettingsSheet
    }

    private var activeLanguageId: String {
        LearningLanguage.normalize(store.courseLanguageId)
    }

    private var activeLanguage: LearningLanguage {
        LearningLanguage.from(activeLanguageId)
    }

    private var effectiveAIConfig: AIProviderConfig {
        store.aiConfig.resolved(for: activeLanguageId)
    }

    private var isAIAdaptationReady: Bool {
        effectiveAIConfig.isReady
    }

    private var activeAIStatusBadgeText: String {
        if isAIAdaptationReady {
            return "AI Ready · \(effectiveAIConfig.provider.label)"
        }
        return "AI Off · Connect to Adapt"
    }

    private var filteredArticles: [NewsStoryArticle] {
        let base = store.newsStoryArticles(
            for: activeLanguageId,
            level: filterByCurrentLevel ? store.courseLevel : nil
        )
        switch filterTab {
        case .all:
            return base
        case .news:
            return base.filter { $0.kind == .liveNews || $0.kind == .customArticle }
        case .stories:
            return base.filter { $0.kind == .curatedStory || $0.kind == .aiStory }
        case .saved:
            return base.filter {
                let p = store.newsStoryProgress(for: $0.id)
                return p.isBookmarked || p.isCompleted
            }
        }
    }

    public var body: some View {
        ZStack {
            GoldenGateEditorialBackdrop()

            if let article = selectedArticle {
                articleStudyWorkspace(article)
                    .transition(.opacity)
            } else {
                libraryDashboard
                    .transition(.opacity)
            }
        }
        .animation(GoldenGateMetrics.contentFade, value: selectedArticle?.id)
        .onAppear {
            liveHeadlines = store.cachedNewsHeadlines(for: activeLanguageId)
            if !liveHeadlines.isEmpty {
                showHeadlinesDrawer = true
            }
        }
        .onChange(of: store.courseLanguageId) { _, newLang in
            NativeAudioEngine.shared.stopSpeech()
            selectedArticle = nil
            liveHeadlines = store.cachedNewsHeadlines(for: newLang)
            statusBanner = nil
            errorBanner = nil
        }
        .sheet(isPresented: $showStoryGeneratorSheet) {
            storyGeneratorSheet
        }
        .sheet(isPresented: $showPasteArticleSheet) {
            pasteArticleSheet
        }
    }

    // MARK: - 1. Library & Live News Dashboard

    private var libraryDashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                heroControlCard

                if adaptingHeadlineId != nil {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isAIAdaptationReady
                                 ? "Fetching Full Article & AI Adapting to CEFR \(store.courseLevel.rawValue)…"
                                 : "Fetching Full Publisher Article…")
                                .scaledFont(.footnote, weight: .bold)
                            Text(isAIAdaptationReady
                                 ? "Pulling full article paragraphs from the source, then adapting with \(effectiveAIConfig.provider.label) (\(effectiveAIConfig.model)) + \(activeLanguage.name) quiz."
                                 : "Pulling full multi-paragraph article verbatim from the publisher page (no AI connected).")
                                .scaledFont(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .goldenGateSurface(cornerRadius: GoldenGateMetrics.nestedCornerRadius, tint: BrandTheme.editorialBlue)
                }

                if let errorBanner {
                    noticeBanner(text: errorBanner, isError: true) {
                        self.errorBanner = nil
                    }
                } else if let statusBanner {
                    noticeBanner(text: statusBanner, isError: false) {
                        self.statusBanner = nil
                    }
                }

                if !liveHeadlines.isEmpty || isFetchingHeadlines {
                    liveHeadlinesPanel
                }

                libraryFilterBar
                articleGridSection
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: GoldenGateMetrics.editorialMaxWidth)
            .frame(maxWidth: .infinity)
        }
    }

    private var heroControlCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Label("RAPID IMMERSION", systemImage: "newspaper.fill")
                            .scaledFont(.caption2, weight: .bold, design: .monospaced)
                            .foregroundStyle(BrandTheme.editorialBlue)
                        Text("·")
                            .foregroundStyle(.secondary)
                        Label("Anti-Hallucination Grounded", systemImage: "checkmark.shield.fill")
                            .scaledFont(.caption2, weight: .semibold)
                            .foregroundStyle(BrandTheme.emeraldMint)
                        Text("·")
                            .foregroundStyle(.secondary)
                        Button {
                            showAISettingsSheet = true
                        } label: {
                            Label(activeAIStatusBadgeText, systemImage: isAIAdaptationReady ? "sparkles" : "exclamationmark.triangle.fill")
                                .scaledFont(.caption2, weight: .bold)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule().fill(
                                        (isAIAdaptationReady ? BrandTheme.emeraldMint : Color.orange).opacity(0.15)
                                    )
                                )
                                .foregroundStyle(isAIAdaptationReady ? BrandTheme.emeraldMint : Color.orange)
                        }
                        .buttonStyle(.plain)
                        .help(isAIAdaptationReady
                              ? "AI adaptation enabled with \(effectiveAIConfig.provider.label) (\(effectiveAIConfig.model))"
                              : "Connect an AI provider to adapt live news, adapt pasted articles, or generate graded stories")
                    }

                    Text("Learn \(activeLanguage.name) with News & Stories")
                        .scaledFont(.title2, weight: .bold, design: .serif)

                    Text("Fetch real publisher headlines or open level-graded stories, listen in pure \(activeLanguage.name), then drill comprehension, keywords, and grammar in minutes.")
                        .scaledFont(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(store.completedNewsStoryCount(for: activeLanguageId))")
                        .scaledFont(.title2, weight: .bold, design: .monospaced, monospacedDigit: true)
                        .foregroundStyle(BrandTheme.emeraldMint)
                    Text("Completed")
                        .scaledFont(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .goldenGateSurface(cornerRadius: GoldenGateMetrics.nestedCornerRadius, tint: BrandTheme.emeraldMint)
            }

            // Language & Level Selectors
            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(LearningLanguage.allCases) { lang in
                        let selected = activeLanguage == lang
                        Button {
                            NativeAudioEngine.shared.playClickSound()
                            store.courseLanguageId = lang.rawValue
                        } label: {
                            Text("\(lang.flag) \(lang.name)")
                                .scaledFont(.footnote, weight: selected ? .semibold : .medium)
                        }
                        .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: selected, accent: BrandTheme.editorialBlue))
                    }
                }

                HStack(spacing: 8) {
                    Text("Level:")
                        .scaledFont(.caption, weight: .semibold)
                        .foregroundStyle(.secondary)

                    FlowLayout(spacing: 6, lineSpacing: 6) {
                        ForEach(CEFRLevel.allCases) { level in
                            let selected = filterByCurrentLevel && store.courseLevel == level
                            Button {
                                NativeAudioEngine.shared.playClickSound()
                                store.courseLevel = level
                                filterByCurrentLevel = true
                            } label: {
                                Text(level.rawValue)
                                    .scaledFont(.caption, weight: .bold, design: .monospaced)
                            }
                            .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: selected, accent: BrandTheme.deepGold))
                        }

                        Button {
                            NativeAudioEngine.shared.playClickSound()
                            filterByCurrentLevel.toggle()
                        } label: {
                            Text(filterByCurrentLevel ? "Show All A1–C2" : "All Levels ✓")
                                .scaledFont(.caption, weight: .semibold)
                        }
                        .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: !filterByCurrentLevel, accent: BrandTheme.emeraldMint))
                    }
                }
            }

            GoldenGateSectionHairline()

            // Rapid Actions: Fetch Real RSS News · Generate Graded Story · Paste Real Article
            VStack(alignment: .leading, spacing: 8) {
                FlowLayout(spacing: 10, lineSpacing: 10) {
                    Button {
                        Task { await fetchLiveNews() }
                    } label: {
                        HStack(spacing: 6) {
                            if isFetchingHeadlines {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "dot.radiowaves.left.and.right")
                            }
                            Text(isFetchingHeadlines ? "Fetching \(activeLanguage.name) News…" : "Fetch Live \(activeLanguage.name) News")
                        }
                    }
                    .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.editorialBlue))
                    .disabled(isFetchingHeadlines)

                    Button {
                        NativeAudioEngine.shared.playClickSound()
                        showStoryGeneratorSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                            Text("New \(store.courseLevel.rawValue) Story")
                            aiRequirementChip(requiresAI: true, isReady: isAIAdaptationReady)
                        }
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle(accent: isAIAdaptationReady ? BrandTheme.deepGold : .orange))

                    Button {
                        NativeAudioEngine.shared.playClickSound()
                        showPasteArticleSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.on.clipboard")
                            Text("Paste & Adapt Article")
                            aiRequirementChip(requiresAI: false, isReady: isAIAdaptationReady)
                        }
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle(accent: BrandTheme.emeraldMint))

                    if !isAIAdaptationReady {
                        Button {
                            showAISettingsSheet = true
                        } label: {
                            Label("Connect AI", systemImage: "cpu")
                        }
                        .buttonStyle(GoldenGateGlassPillButtonStyle(accent: .orange))
                    }
                }

                HStack(spacing: 6) {
                    Image(systemName: isAIAdaptationReady ? "cpu.fill" : "info.circle.fill")
                        .font(.caption2)
                        .foregroundStyle(isAIAdaptationReady ? BrandTheme.emeraldMint : .orange)
                    Text(isAIAdaptationReady
                         ? "AI Adaptation active via \(effectiveAIConfig.provider.label) (\(effectiveAIConfig.model)) — Live News & Pasted Articles adapt to \(store.courseLevel.rawValue) with a \(activeLanguage.name) quiz."
                         : "Curated stories work offline without AI. Actions marked AI require a connected AI provider to rewrite to CEFR \(store.courseLevel.rawValue) and generate full \(activeLanguage.name) quizzes.")
                        .scaledFont(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(22)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    private var liveHeadlinesPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Live \(activeLanguage.name) News Feed (Real Publishers · Zero Fabrication)", systemImage: "antenna.radiowaves.left.and.right")
                    .scaledFont(.subheadline, weight: .bold)
                    .foregroundStyle(BrandTheme.editorialBlue)
                Spacer()
                Button {
                    withAnimation(GoldenGateMetrics.panelAnimation) {
                        showHeadlinesDrawer.toggle()
                    }
                } label: {
                    Label(showHeadlinesDrawer ? "Hide" : "Show (\(liveHeadlines.count))", systemImage: showHeadlinesDrawer ? "chevron.up" : "chevron.down")
                        .scaledFont(.caption, weight: .semibold)
                }
                .buttonStyle(GoldenGateGlassPillButtonStyle())
            }

            if showHeadlinesDrawer {
                // Explicit AI Adaptation Mode Indicator inside Live News Feed
                HStack(spacing: 10) {
                    Image(systemName: isAIAdaptationReady ? "wand.and.stars" : "exclamationmark.triangle.fill")
                        .foregroundStyle(isAIAdaptationReady ? BrandTheme.emeraldMint : .orange)
                    Text(isAIAdaptationReady
                         ? "AI Adaptation ON (\(effectiveAIConfig.provider.label) · \(effectiveAIConfig.model)) — adapting real headlines strictly to CEFR \(store.courseLevel.rawValue) with \(activeLanguage.name) quiz."
                         : "AI Adaptation OFF — headlines open verbatim at original publisher difficulty. Connect AI to adapt to CEFR \(store.courseLevel.rawValue) + \(activeLanguage.name) quiz.")
                        .scaledFont(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if !isAIAdaptationReady {
                        Button("Connect AI") {
                            showAISettingsSheet = true
                        }
                        .buttonStyle(GoldenGateGlassPillButtonStyle(accent: .orange))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill((isAIAdaptationReady ? BrandTheme.emeraldMint : Color.orange).opacity(0.09))
                )

                if isFetchingHeadlines && liveHeadlines.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text("Loading headlines from verified \(activeLanguage.name) public news feeds…")
                            .scaledFont(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                } else {
                    let visibleItems = showAllHeadlines ? liveHeadlines : Array(liveHeadlines.prefix(8))
                    VStack(spacing: 10) {
                        ForEach(visibleItems) { item in
                            liveHeadlineRow(item)
                        }

                        if liveHeadlines.count > 8 {
                            Button {
                                withAnimation(GoldenGateMetrics.panelAnimation) {
                                    showAllHeadlines.toggle()
                                }
                            } label: {
                                Label(
                                    showAllHeadlines ? "Show Fewer Headlines" : "Show All \(liveHeadlines.count) Live Headlines",
                                    systemImage: showAllHeadlines ? "chevron.up" : "chevron.down"
                                )
                                .scaledFont(.caption, weight: .semibold)
                            }
                            .buttonStyle(GoldenGateGlassPillButtonStyle())
                            .padding(.top, 2)
                        }
                    }
                }
            }
        }
        .padding(18)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius, tint: BrandTheme.editorialBlue)
    }

    private func liveHeadlineRow(_ item: NewsHeadlineItem) -> some View {
        let isAdapting = adaptingHeadlineId == item.id
        let aiReady = store.aiConfig.resolved(for: activeLanguageId).isReady

        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(item.sourceName)
                        .scaledFont(.caption2, weight: .bold, design: .monospaced)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(BrandTheme.editorialBlue.opacity(0.15)))
                        .foregroundStyle(BrandTheme.editorialBlue)
                    if let pub = formattedDate(item.publishedAtISO) {
                        Text(pub)
                            .scaledFont(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Text(item.title)
                    .scaledFont(.callout, weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)

                if item.summary != item.title {
                    Text(item.summary)
                        .scaledFont(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 6) {
                Button {
                    Task { await adaptHeadline(item) }
                } label: {
                    HStack(spacing: 5) {
                        if isAdapting {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: aiReady ? "wand.and.stars" : "book.fill")
                        }
                        Text(isAdapting
                             ? (aiReady ? "Fetching & Adapting…" : "Fetching Article…")
                             : (aiReady ? "Full Article · AI \(store.courseLevel.rawValue)" : "Read Full (No AI)"))
                            .scaledFont(.caption, weight: .semibold)
                    }
                }
                .buttonStyle(GoldenGatePrimaryButtonStyle(accent: aiReady ? BrandTheme.editorialBlue : .orange, cornerRadius: 10))
                .disabled(adaptingHeadlineId != nil)

                if let url = URL(string: item.linkURL) {
                    Button {
                        openURL(url)
                    } label: {
                        Label("Source", systemImage: "arrow.up.right.square")
                            .scaledFont(.caption2)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                .fill(colorScheme == .dark ? Color.white.opacity(0.04) : Color.black.opacity(0.03))
        )
    }

    private var libraryFilterBar: some View {
        HStack {
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(NewsStoryFilterTab.allCases) { tab in
                    Button {
                        NativeAudioEngine.shared.playClickSound()
                        withAnimation(GoldenGateMetrics.snappySpring) {
                            filterTab = tab
                        }
                    } label: {
                        Text(tab.rawValue)
                            .scaledFont(.footnote, weight: filterTab == tab ? .semibold : .medium)
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: filterTab == tab, accent: BrandTheme.editorialBlue))
                }
            }

            Spacer()

            Text("\(filteredArticles.count) \(filteredArticles.count == 1 ? "pack" : "packs")")
                .scaledFont(.caption, design: .monospaced)
                .foregroundStyle(.secondary)
        }
    }

    private var articleGridSection: some View {
        Group {
            if filteredArticles.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "newspaper")
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                    Text("No packs match this filter yet")
                        .scaledFont(.headline)
                    Text("Fetch live \(activeLanguage.name) headlines, generate a \(store.courseLevel.rawValue) story, or switch to All levels.")
                        .scaledFont(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(36)
                .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 16)], spacing: 16) {
                    ForEach(filteredArticles) { article in
                        articleFeedCard(article)
                    }
                }
            }
        }
    }

    private func articleFeedCard(_ article: NewsStoryArticle) -> some View {
        let progress = store.newsStoryProgress(for: article.id)
        let accent = accentColor(for: article.kind)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Label(article.kind.badgeLabel, systemImage: article.kind.systemImage)
                    .scaledFont(.caption2, weight: .bold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(accent.opacity(0.14)))
                    .foregroundStyle(accent)

                Text(article.cefrLevel.rawValue)
                    .scaledFont(.caption2, weight: .bold, design: .monospaced)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(BrandTheme.deepGold.opacity(0.16)))
                    .foregroundStyle(BrandTheme.deepGold)

                if article.isAIAdapted {
                    Label("AI", systemImage: "sparkles")
                        .scaledFont(.caption2, weight: .bold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(BrandTheme.editorialBlue.opacity(0.12)))
                        .foregroundStyle(BrandTheme.editorialBlue)
                } else if article.isVerbatimWithoutAIAdaptation {
                    Label("Verbatim", systemImage: "exclamationmark.triangle.fill")
                        .scaledFont(.caption2, weight: .bold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.orange.opacity(0.14)))
                        .foregroundStyle(.orange)
                }

                Spacer()

                if progress.isCompleted {
                    Label("\(progress.bestQuizPercent)%", systemImage: "checkmark.seal.fill")
                        .scaledFont(.caption2, weight: .bold, design: .monospaced)
                        .foregroundStyle(BrandTheme.emeraldMint)
                }

                Button {
                    store.toggleNewsStoryBookmark(articleId: article.id)
                } label: {
                    Image(systemName: progress.isBookmarked ? "bookmark.fill" : "bookmark")
                        .foregroundStyle(progress.isBookmarked ? BrandTheme.deepGold : .secondary)
                }
                .buttonStyle(.plain)

                if article.kind != .curatedStory {
                    Button {
                        store.deleteNewsStoryArticle(id: article.id)
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Remove saved pack")
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(article.title)
                    .scaledFont(.headline, weight: .bold, design: .serif)
                    .fixedSize(horizontal: false, vertical: true)

                if !article.englishSubtitle.isEmpty {
                    Text(article.englishSubtitle)
                        .scaledFont(.footnote, weight: .medium)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

            if !article.summary.isEmpty {
                Text(article.summary)
                    .scaledFont(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }

            Spacer(minLength: 4)

            GoldenGateSectionHairline()

            HStack(spacing: 10) {
                Label("\(article.estimatedReadMinutes)m", systemImage: "clock")
                Label("\(article.keywords.count) words", systemImage: "key.fill")
                Label("\(article.grammarPoints.count) grammar", systemImage: "text.magnifyingglass")
                Spacer()
                Button {
                    openArticle(article)
                } label: {
                    Label(progress.isCompleted ? "Review" : "Start", systemImage: "arrow.right")
                        .scaledFont(.footnote, weight: .semibold)
                }
                .buttonStyle(GoldenGatePrimaryButtonStyle(accent: accent, cornerRadius: 10))
            }
            .scaledFont(.caption2)
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
        .contentShape(Rectangle())
        .onTapGesture {
            openArticle(article)
        }
    }

    // MARK: - 2. Focused Rapid 4-Stage Study Workspace

    private func articleStudyWorkspace(_ article: NewsStoryArticle) -> some View {
        let progress = store.newsStoryProgress(for: article.id)
        let masteredCount = article.keywords.filter { progress.masteredKeywordIds.contains($0.id) }.count

        return VStack(spacing: 0) {
            // Sticky Header & Stage Switcher
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Button {
                        NativeAudioEngine.shared.stopSpeech()
                        withAnimation(GoldenGateMetrics.contentFade) {
                            selectedArticle = nil
                        }
                    } label: {
                        Label("Library", systemImage: "chevron.left")
                            .scaledFont(.footnote, weight: .semibold)
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle())

                    HStack(spacing: 6) {
                        Label(article.kind.badgeLabel, systemImage: article.kind.systemImage)
                            .scaledFont(.caption2, weight: .bold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(accentColor(for: article.kind).opacity(0.14)))
                            .foregroundStyle(accentColor(for: article.kind))
                        Text(article.cefrLevel.rawValue)
                            .scaledFont(.caption2, weight: .bold, design: .monospaced)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(BrandTheme.deepGold.opacity(0.16)))
                            .foregroundStyle(BrandTheme.deepGold)
                        if let src = article.sourceName, !src.isEmpty {
                            Text("· \(src)")
                                .scaledFont(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if article.isAIAdapted, let model = article.modelLabel {
                            Label("AI-Adapted · \(model)", systemImage: "sparkles")
                                .scaledFont(.caption2, weight: .semibold)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(BrandTheme.editorialBlue.opacity(0.12)))
                                .foregroundStyle(BrandTheme.editorialBlue)
                        } else if article.isVerbatimWithoutAIAdaptation {
                            Label("Verbatim · Needs AI to Adapt", systemImage: "exclamationmark.triangle.fill")
                                .scaledFont(.caption2, weight: .semibold)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.orange.opacity(0.14)))
                                .foregroundStyle(.orange)
                        }
                    }

                    Spacer()

                    Button {
                        store.toggleNewsStoryBookmark(articleId: article.id)
                    } label: {
                        Image(systemName: progress.isBookmarked ? "bookmark.fill" : "bookmark")
                            .foregroundStyle(progress.isBookmarked ? BrandTheme.deepGold : .secondary)
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle())
                }

                GoldenGateSegmentedControl(
                    items: NewsStoryStudyStage.allCases,
                    selection: $activeStage
                ) { stage, isSelected in
                    HStack(spacing: 6) {
                        Image(systemName: stage.systemImage)
                            .font(.caption)
                        Text(stageLabel(stage, article: article, masteredCount: masteredCount, completed: progress.isCompleted))
                            .scaledFont(.footnote, weight: isSelected ? .semibold : .medium)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 14)
            .background(.ultraThinMaterial)

            GoldenGateSectionHairline()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch activeStage {
                    case .read:
                        readAndListenStage(article)
                    case .quiz:
                        quizStage(article)
                    case .keywords:
                        keywordsStage(article)
                    case .grammar:
                        grammarStage(article)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 22)
                .frame(maxWidth: GoldenGateMetrics.editorialMaxWidth)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func stageLabel(
        _ stage: NewsStoryStudyStage,
        article: NewsStoryArticle,
        masteredCount: Int,
        completed: Bool
    ) -> String {
        switch stage {
        case .read: return "1. Read & Listen"
        case .quiz: return completed ? "2. Quiz ✓" : "2. Quiz (\(article.quiz.count))"
        case .keywords: return "3. Keywords (\(masteredCount)/\(article.keywords.count))"
        case .grammar: return "4. Grammar (\(article.grammarPoints.count))"
        }
    }

    // MARK: - Stage 1: Read & Listen

    private func readAndListenStage(_ article: NewsStoryArticle) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            // Article Masthead & Audio Bar
            VStack(alignment: .leading, spacing: 14) {
                if article.isVerbatimWithoutAIAdaptation {
                    HStack(spacing: 10) {
                        Image(systemName: "wand.and.stars")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Verbatim Source Mode (AI Adaptation Not Applied)")
                                .scaledFont(.footnote, weight: .bold)
                            let fallbackNote = article.groundingReport?.notes.first(where: { $0.contains("AI adaptation fell back") })
                            Text(fallbackNote
                                 ?? (isAIAdaptationReady
                                     ? "Your AI provider (\(effectiveAIConfig.model)) is ready — adapt this article to CEFR \(article.cefrLevel.rawValue) with line-by-line translations and a tailored \(activeLanguage.name) quiz."
                                     : "Connect an AI provider to simplify this source text to CEFR \(article.cefrLevel.rawValue), add English translations, keywords, and grammar notes."))
                                .scaledFont(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if isAIAdaptationReady {
                            Button {
                                Task { await reAdaptOpenArticleWithAI(article) }
                            } label: {
                                HStack(spacing: 5) {
                                    if isReAdaptingOpenArticle { ProgressView().controlSize(.small) }
                                    Text(isReAdaptingOpenArticle ? "AI Adapting…" : "Adapt with AI")
                                }
                            }
                            .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.editorialBlue, cornerRadius: 10))
                            .disabled(isReAdaptingOpenArticle)
                        } else {
                            Button("Connect AI") {
                                showAISettingsSheet = true
                            }
                            .buttonStyle(GoldenGateGlassPillButtonStyle(accent: .orange))
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                            .fill(Color.orange.opacity(0.10))
                            .overlay(
                                RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                                    .strokeBorder(Color.orange.opacity(0.28), lineWidth: 0.75)
                            )
                    )
                }

                Text(article.title)
                    .scaledFont(.title, weight: .bold, design: .serif)
                    .textSelection(.enabled)

                if !article.englishSubtitle.isEmpty {
                    Text(article.englishSubtitle)
                        .scaledFont(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // Audio + Translation + Grounding Bar
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    Button {
                        NativeAudioEngine.shared.speak(article.spokenArticleText, languageId: article.languageId, slow: false)
                    } label: {
                        Label("Listen Full (\(activeLanguage.name))", systemImage: "speaker.wave.2.fill")
                    }
                    .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.editorialBlue, cornerRadius: 10))

                    Button {
                        NativeAudioEngine.shared.speak(article.spokenArticleText, languageId: article.languageId, slow: true)
                    } label: {
                        Label("0.75× Slow", systemImage: "tortoise.fill")
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle())

                    Button {
                        NativeAudioEngine.shared.stopSpeech()
                    } label: {
                        Image(systemName: "stop.fill")
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle())
                    .help("Stop Speech")

                    Button {
                        withAnimation(GoldenGateMetrics.snappySpring) {
                            showAllTranslations.toggle()
                        }
                    } label: {
                        Label(showAllTranslations ? "Hide English" : "Show English", systemImage: "character.book.closed")
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: showAllTranslations, accent: BrandTheme.deepGold))

                    if article.groundingReport != nil || article.originalSourceExcerpt != nil {
                        Button {
                            withAnimation(GoldenGateMetrics.panelAnimation) {
                                showGroundingDetails.toggle()
                            }
                        } label: {
                            let ok = article.groundingReport?.isHighConfidence ?? true
                            Label(
                                ok ? "Verified Grounding" : "Check Grounding",
                                systemImage: ok ? "checkmark.shield.fill" : "exclamationmark.shield.fill"
                            )
                        }
                        .buttonStyle(
                            GoldenGateGlassPillButtonStyle(
                                isSelected: showGroundingDetails,
                                accent: (article.groundingReport?.isHighConfidence ?? true) ? BrandTheme.emeraldMint : .orange
                            )
                        )
                    }

                    if let urlStr = article.sourceURL, let url = URL(string: urlStr) {
                        Button {
                            openURL(url)
                        } label: {
                            Label("Open Original", systemImage: "arrow.up.right.square")
                        }
                        .buttonStyle(GoldenGateGlassPillButtonStyle())
                    }
                }

                // Expandable Anti-Hallucination Grounding Verification Panel
                if showGroundingDetails {
                    groundingInspectorBox(article)
                }
            }
            .padding(22)
            .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)

            // Paragraphs with Interactive Per-Paragraph Audio, Keyword Chips & Translation Toggle
            ForEach(Array(article.paragraphs.enumerated()), id: \.element.id) { idx, paragraph in
                paragraphCard(paragraph, index: idx, article: article)
            }

            // Next Step CTA
            HStack {
                Spacer()
                Button {
                    NativeAudioEngine.shared.playClickSound()
                    withAnimation(GoldenGateMetrics.snappySpring) {
                        activeStage = .quiz
                    }
                } label: {
                    Label("Continue to Comprehension Quiz", systemImage: "arrow.right")
                }
                .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.emeraldMint))
            }
            .padding(.top, 6)
        }
    }

    private func paragraphCard(_ paragraph: NewsStoryParagraph, index: Int, article: NewsStoryArticle) -> some View {
        let isTranslated = showAllTranslations || revealedParagraphIds.contains(paragraph.id)
        let matchedKeywords = article.keywords.filter {
            NewsStoryValidator.termAppearsInText($0.term, text: paragraph.targetText, languageId: article.languageId)
        }

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Text("\(index + 1)")
                    .scaledFont(.caption2, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Color.primary.opacity(0.07)))

                Text(paragraph.targetText)
                    .scaledFont(.body)
                    .lineSpacing(6)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 6) {
                    Button {
                        NativeAudioEngine.shared.speak(paragraph.targetText, languageId: article.languageId, slow: false)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle())
                    .help("Listen to paragraph")

                    Button {
                        withAnimation(GoldenGateMetrics.snappySpring) {
                            if revealedParagraphIds.contains(paragraph.id) {
                                revealedParagraphIds.remove(paragraph.id)
                            } else {
                                revealedParagraphIds.insert(paragraph.id)
                            }
                        }
                    } label: {
                        Image(systemName: isTranslated ? "eye.slash" : "translate")
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: isTranslated, accent: BrandTheme.deepGold))
                    .help(isTranslated ? "Hide translation" : "Reveal English translation")
                }
            }

            if isTranslated && !paragraph.englishTranslation.isEmpty {
                Text(paragraph.englishTranslation)
                    .scaledFont(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 34)
                    .transition(.opacity)
            }

            // Tap-to-Hear Inline Keywords Found in This Paragraph
            if !matchedKeywords.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    FlowLayout(spacing: 6, lineSpacing: 6) {
                        ForEach(matchedKeywords) { kw in
                            let isExpanded = expandedKeywordId == kw.id
                            Button {
                                NativeAudioEngine.shared.speak(kw.term, languageId: article.languageId, slow: false)
                                withAnimation(GoldenGateMetrics.snappySpring) {
                                    expandedKeywordId = isExpanded ? nil : kw.id
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "speaker.wave.1.fill")
                                        .font(.caption2)
                                    Text(kw.term)
                                        .scaledFont(.caption, weight: .semibold)
                                }
                            }
                            .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: isExpanded, accent: BrandTheme.editorialBlue))
                        }
                    }

                    if let activeKw = matchedKeywords.first(where: { $0.id == expandedKeywordId }) {
                        HStack(spacing: 8) {
                            Text(activeKw.term)
                                .scaledFont(.footnote, weight: .bold)
                            if let reading = activeKw.reading, !reading.isEmpty {
                                Text("(\(reading))")
                                    .scaledFont(.caption, design: .monospaced)
                                    .foregroundStyle(.secondary)
                            }
                            Text("· \(activeKw.partOfSpeech) — \(activeKw.meaning)")
                                .scaledFont(.footnote)
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(BrandTheme.editorialBlue.opacity(0.09))
                        )
                    }
                }
                .padding(.leading, 34)
            }
        }
        .padding(18)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    private func groundingInspectorBox(_ article: NewsStoryArticle) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.shield.fill")
                    .foregroundStyle(BrandTheme.emeraldMint)
                Text("Anti-Hallucination Grounding Report")
                    .scaledFont(.footnote, weight: .bold)
                Spacer()
                if let model = article.modelLabel {
                    Text(model)
                        .scaledFont(.caption2, design: .monospaced)
                        .foregroundStyle(.secondary)
                }
            }

            if let report = article.groundingReport {
                FlowLayout(spacing: 8, lineSpacing: 6) {
                    Label("Keywords verified: \(report.verifiedKeywordCount)/\(report.totalKeywordCount)", systemImage: "key.fill")
                        .scaledFont(.caption2, weight: .semibold)
                        .foregroundStyle(BrandTheme.emeraldMint)
                    Label("Grammar anchored: \(report.verifiedGrammarExamples)/\(report.totalGrammarPoints)", systemImage: "text.magnifyingglass")
                        .scaledFont(.caption2, weight: .semibold)
                        .foregroundStyle(BrandTheme.editorialBlue)
                    if !report.ungroundedNumbersFlagged.isEmpty {
                        Label("Check figures: \(report.ungroundedNumbersFlagged.joined(separator: ", "))", systemImage: "exclamationmark.triangle.fill")
                            .scaledFont(.caption2, weight: .semibold)
                            .foregroundStyle(.orange)
                    }
                }
                ForEach(report.notes, id: \.self) { note in
                    Text("• \(note)")
                        .scaledFont(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let excerpt = article.originalSourceExcerpt, !excerpt.isEmpty {
                GoldenGateSectionHairline()
                Text("Original Source Excerpt (\(article.sourceName ?? "Source")):")
                    .scaledFont(.caption, weight: .bold)
                    .foregroundStyle(.secondary)
                Text(excerpt)
                    .scaledFont(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                .fill(BrandTheme.emeraldMint.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                        .strokeBorder(BrandTheme.emeraldMint.opacity(0.25), lineWidth: 0.75)
                )
        )
    }

    // MARK: - Stage 2: Comprehension Quiz

    private func quizStage(_ article: NewsStoryArticle) -> some View {
        let correctCount = article.quiz.filter { q in
            selectedQuizAnswers[q.id] == q.correctIndex
        }.count
        let allAnswered = !article.quiz.isEmpty && article.quiz.allSatisfy { selectedQuizAnswers[$0.id] != nil }

        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Text("\(activeLanguage.flag) \(activeLanguage.name) Comprehension Quiz · CEFR \(article.cefrLevel.rawValue)")
                    .scaledFont(.footnote, weight: .bold)
                    .foregroundStyle(BrandTheme.editorialBlue)
                Spacer()
                Text("Questions & answers strictly in \(activeLanguage.name)")
                    .scaledFont(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .goldenGateSurface(cornerRadius: GoldenGateMetrics.nestedCornerRadius, tint: BrandTheme.editorialBlue)

            if quizSubmitted {
                let pct = article.quiz.isEmpty ? 100 : Int((Double(correctCount) / Double(article.quiz.count) * 100.0).rounded())
                HStack(spacing: 14) {
                    Image(systemName: pct >= 60 ? "checkmark.seal.fill" : "arrow.clockwise.circle.fill")
                        .font(.title2)
                        .foregroundStyle(pct >= 60 ? BrandTheme.emeraldMint : .orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Quiz Score: \(correctCount)/\(article.quiz.count) (\(pct)%)")
                            .scaledFont(.headline, weight: .bold)
                        Text(lastQuizXPEarned > 0 ? "+\(lastQuizXPEarned) XP earned! Review the evidence quotes below, then drill your keywords." : "Check the evidence quotes below and try again anytime.")
                            .scaledFont(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        selectedQuizAnswers = [:]
                        quizSubmitted = false
                        lastQuizXPEarned = 0
                    } label: {
                        Label("Retry", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle())
                }
                .padding(18)
                .goldenGateSurface(
                    cornerRadius: GoldenGateMetrics.cardCornerRadius,
                    tint: pct >= 60 ? BrandTheme.emeraldMint : .orange
                )
            }

            ForEach(Array(article.quiz.enumerated()), id: \.element.id) { idx, question in
                quizQuestionCard(question, number: idx + 1, languageId: article.languageId)
            }

            HStack {
                if !quizSubmitted {
                    Button {
                        submitQuiz(for: article)
                    } label: {
                        Label("Check Answers & Claim XP", systemImage: "checkmark.circle.fill")
                    }
                    .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.editorialBlue))
                    .disabled(!allAnswered)
                }

                Spacer()

                Button {
                    NativeAudioEngine.shared.playClickSound()
                    withAnimation(GoldenGateMetrics.snappySpring) {
                        activeStage = .keywords
                    }
                } label: {
                    Label("Review Keywords (\(article.keywords.count))", systemImage: "arrow.right")
                }
                .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.emeraldMint))
            }
            .padding(.top, 6)
        }
    }

    private func quizQuestionCard(_ question: NewsStoryQuizQuestion, number: Int, languageId: String) -> some View {
        let picked = selectedQuizAnswers[question.id]

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Text("Q\(number). \(question.prompt)")
                    .scaledFont(.headline, weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    NativeAudioEngine.shared.speak(question.prompt, languageId: languageId, slow: false)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                }
                .buttonStyle(GoldenGateGlassPillButtonStyle())
                .help("Listen to question in \(activeLanguage.name)")
            }

            VStack(spacing: 8) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { idx, option in
                    let isSelected = picked == idx
                    let isCorrectOption = idx == question.correctIndex
                    let bgColor: Color = {
                        if quizSubmitted {
                            if isCorrectOption { return BrandTheme.emeraldMint.opacity(0.16) }
                            if isSelected { return Color.red.opacity(0.15) }
                            return Color.primary.opacity(0.03)
                        }
                        return isSelected ? BrandTheme.editorialBlue.opacity(0.16) : Color.primary.opacity(0.035)
                    }()
                    let borderColor: Color = {
                        if quizSubmitted {
                            if isCorrectOption { return BrandTheme.emeraldMint }
                            if isSelected { return Color.red }
                            return Color.primary.opacity(0.08)
                        }
                        return isSelected ? BrandTheme.editorialBlue : Color.primary.opacity(0.08)
                    }()

                    Button {
                        guard !quizSubmitted else { return }
                        NativeAudioEngine.shared.playClickSound()
                        withAnimation(GoldenGateMetrics.snappySpring) {
                            selectedQuizAnswers[question.id] = idx
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Text("\(idx + 1)")
                                .scaledFont(.caption2, weight: .bold, design: .monospaced)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(borderColor.opacity(0.20)))
                            Text(option)
                                .scaledFont(.subheadline)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if quizSubmitted && isCorrectOption {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(BrandTheme.emeraldMint)
                            } else if quizSubmitted && isSelected && !isCorrectOption {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.red)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(bgColor)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(borderColor, lineWidth: isSelected || (quizSubmitted && isCorrectOption) ? 1.25 : 0.75)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(quizSubmitted)
                }
            }

            if quizSubmitted {
                VStack(alignment: .leading, spacing: 6) {
                    if !question.explanation.isEmpty {
                        Text(question.explanation)
                            .scaledFont(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if !question.evidenceQuote.isEmpty {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "quote.opening")
                                .font(.caption2)
                                .foregroundStyle(BrandTheme.editorialBlue)
                            Text(question.evidenceQuote)
                                .scaledFont(.footnote, italic: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button {
                                NativeAudioEngine.shared.speak(question.evidenceQuote, languageId: languageId, slow: false)
                            } label: {
                                Image(systemName: "speaker.wave.2.fill")
                            }
                            .buttonStyle(GoldenGateGlassPillButtonStyle())
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(BrandTheme.editorialBlue.opacity(0.08))
                        )
                    }
                }
            }
        }
        .padding(18)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    // MARK: - Stage 3: Keywords Review & Flashcard Recall

    private func keywordsStage(_ article: NewsStoryArticle) -> some View {
        let progress = store.newsStoryProgress(for: article.id)
        let masteredCount = article.keywords.filter { progress.masteredKeywordIds.contains($0.id) }.count

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Grounded Keywords from This Article")
                        .scaledFont(.headline, weight: .bold)
                    Text("\(masteredCount) of \(article.keywords.count) marked mastered · Tap Recall Mode to test yourself.")
                        .scaledFont(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    NativeAudioEngine.shared.playClickSound()
                    withAnimation(GoldenGateMetrics.snappySpring) {
                        recallModeKeywords.toggle()
                        revealedRecallKeywordIds.removeAll()
                    }
                } label: {
                    Label(recallModeKeywords ? "Recall Mode ON" : "Flashcard Recall", systemImage: recallModeKeywords ? "eye.slash.fill" : "rectangle.on.rectangle.angled")
                }
                .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: recallModeKeywords, accent: BrandTheme.deepGold))
            }
            .padding(16)
            .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 14)], spacing: 14) {
                ForEach(article.keywords) { kw in
                    let isMastered = progress.masteredKeywordIds.contains(kw.id)
                    let showMeaning = !recallModeKeywords || revealedRecallKeywordIds.contains(kw.id)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .center, spacing: 8) {
                            Text(kw.term)
                                .scaledFont(.title3, weight: .bold, design: .serif)

                            if let reading = kw.reading, !reading.isEmpty {
                                Text(reading)
                                    .scaledFont(.caption, design: .monospaced)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Text(kw.partOfSpeech)
                                .scaledFont(.caption2, weight: .semibold)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(BrandTheme.editorialBlue.opacity(0.14)))
                                .foregroundStyle(BrandTheme.editorialBlue)

                            Button {
                                NativeAudioEngine.shared.playClickSound()
                                store.toggleNewsStoryKeywordMastered(articleId: article.id, keywordId: kw.id)
                            } label: {
                                Image(systemName: isMastered ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(isMastered ? BrandTheme.emeraldMint : .secondary)
                            }
                            .buttonStyle(.plain)
                            .help(isMastered ? "Mastered" : "Mark keyword mastered")
                        }

                        if showMeaning {
                            Text(kw.meaning)
                                .scaledFont(.callout, weight: .medium)
                        } else {
                            Button {
                                withAnimation(GoldenGateMetrics.snappySpring) {
                                    _ = revealedRecallKeywordIds.insert(kw.id)
                                }
                            } label: {
                                Label("Tap to reveal meaning", systemImage: "eye")
                                    .scaledFont(.footnote, weight: .semibold)
                            }
                            .buttonStyle(GoldenGateGlassPillButtonStyle(accent: BrandTheme.deepGold))
                        }

                        if !kw.exampleInContext.isEmpty {
                            HStack(alignment: .top, spacing: 8) {
                                Text("“\(kw.exampleInContext)”")
                                    .scaledFont(.footnote, italic: true)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.primary.opacity(0.04))
                            )
                        }

                        HStack(spacing: 8) {
                            Button {
                                NativeAudioEngine.shared.speak(kw.term, languageId: article.languageId, slow: false)
                            } label: {
                                Label("Word", systemImage: "speaker.wave.2.fill")
                                    .scaledFont(.caption)
                            }
                            .buttonStyle(GoldenGateGlassPillButtonStyle())

                            if !kw.exampleInContext.isEmpty {
                                Button {
                                    NativeAudioEngine.shared.speak(kw.exampleInContext, languageId: article.languageId, slow: false)
                                } label: {
                                    Label("Sentence", systemImage: "waveform")
                                        .scaledFont(.caption)
                                }
                                .buttonStyle(GoldenGateGlassPillButtonStyle())

                                Button {
                                    NativeAudioEngine.shared.speak(kw.exampleInContext, languageId: article.languageId, slow: true)
                                } label: {
                                    Text("0.75×")
                                        .scaledFont(.caption, weight: .semibold, design: .monospaced)
                                }
                                .buttonStyle(GoldenGateGlassPillButtonStyle())
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .goldenGateSurface(
                        cornerRadius: GoldenGateMetrics.cardCornerRadius,
                        tint: isMastered ? BrandTheme.emeraldMint : nil
                    )
                }
            }

            HStack {
                Spacer()
                Button {
                    NativeAudioEngine.shared.playClickSound()
                    withAnimation(GoldenGateMetrics.snappySpring) {
                        activeStage = .grammar
                    }
                } label: {
                    Label("Study Relevant Grammar (\(article.grammarPoints.count))", systemImage: "arrow.right")
                }
                .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.editorialBlue))
            }
            .padding(.top, 6)
        }
    }

    // MARK: - Stage 4: Relevant Grammar

    private func grammarStage(_ article: NewsStoryArticle) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(article.grammarPoints) { gp in
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "text.magnifyingglass")
                            .foregroundStyle(BrandTheme.editorialBlue)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(gp.title)
                                .scaledFont(.headline, weight: .bold)
                            if !gp.formula.isEmpty {
                                Text(gp.formula)
                                    .scaledFont(.caption, weight: .bold, design: .monospaced)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(BrandTheme.editorialBlue.opacity(0.12)))
                                    .foregroundStyle(BrandTheme.editorialBlue)
                            }
                        }
                    }

                    Text(gp.explanation)
                        .scaledFont(.subheadline)
                        .lineSpacing(3)

                    if !gp.exampleFromText.isEmpty {
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("IN THIS ARTICLE")
                                    .scaledFont(.caption2, weight: .bold, design: .monospaced)
                                    .foregroundStyle(BrandTheme.emeraldMint)
                                Text(gp.exampleFromText)
                                    .scaledFont(.callout, weight: .medium)
                                    .textSelection(.enabled)
                            }
                            Spacer()
                            Button {
                                NativeAudioEngine.shared.speak(gp.exampleFromText, languageId: article.languageId, slow: false)
                            } label: {
                                Label("Listen", systemImage: "speaker.wave.2.fill")
                                    .scaledFont(.caption)
                            }
                            .buttonStyle(GoldenGateGlassPillButtonStyle())
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(BrandTheme.emeraldMint.opacity(0.09))
                        )
                    }

                    if !gp.pitfallTip.isEmpty {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "lightbulb.fill")
                                .foregroundStyle(BrandTheme.deepGold)
                            Text(gp.pitfallTip)
                                .scaledFont(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(20)
                .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
            }

            HStack {
                Spacer()
                Button {
                    NativeAudioEngine.shared.stopSpeech()
                    withAnimation(GoldenGateMetrics.contentFade) {
                        selectedArticle = nil
                    }
                } label: {
                    Label("Done · Back to News & Stories", systemImage: "checkmark")
                }
                .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.emeraldMint))
            }
            .padding(.top, 6)
        }
    }

    // MARK: - Sheets: Graded Story Generator & Paste Real Article

    private var storyGeneratorSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Generate \(activeLanguage.name) \(store.courseLevel.rawValue) Graded Story", systemImage: "sparkles")
                    .scaledFont(.title3, weight: .bold, design: .serif)
                Spacer()
                Button("Close") { showStoryGeneratorSheet = false }
                    .buttonStyle(GoldenGateGlassPillButtonStyle())
            }

            Text("Creates a clearly labeled fictional story calibrated to CEFR \(store.courseLevel.rawValue) with anti-hallucination keyword & grammar verification.")
                .scaledFont(.footnote)
                .foregroundStyle(.secondary)

            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(NewsStoryTopicPreset.allCases) { preset in
                    Button {
                        selectedTopicPreset = preset
                    } label: {
                        Label(preset.rawValue, systemImage: preset.systemImage)
                            .scaledFont(.footnote, weight: selectedTopicPreset == preset ? .semibold : .medium)
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: selectedTopicPreset == preset, accent: BrandTheme.deepGold))
                }
            }

            TextField("Optional custom theme (e.g. 'Ordering train tickets in Munich')", text: $customStoryTopic)
                .textFieldStyle(.roundedBorder)

            if !store.aiConfig.resolved(for: activeLanguageId).isReady {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text("Connect an AI provider first to generate custom stories.")
                        .scaledFont(.footnote)
                    Spacer()
                    Button("Connect AI") {
                        showStoryGeneratorSheet = false
                        showAISettingsSheet = true
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle(accent: .orange))
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.10)))
            }

            HStack {
                Spacer()
                Button {
                    Task { await generateStory() }
                } label: {
                    HStack(spacing: 6) {
                        if isGeneratingStory { ProgressView().controlSize(.small) }
                        Text(isGeneratingStory ? "Generating & Verifying…" : "Generate \(store.courseLevel.rawValue) Story")
                    }
                }
                .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.editorialBlue))
                .disabled(isGeneratingStory || !store.aiConfig.resolved(for: activeLanguageId).isReady)
            }
        }
        .padding(24)
        .frame(minWidth: 520, minHeight: 320)
    }

    private var pasteArticleSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Adapt Any Real Article to \(store.courseLevel.rawValue)", systemImage: "doc.on.clipboard")
                    .scaledFont(.title3, weight: .bold, design: .serif)
                Spacer()
                Button("Close") { showPasteArticleSheet = false }
                    .buttonStyle(GoldenGateGlassPillButtonStyle())
            }

            Text("Paste any real news paragraph or story excerpt. LinguaVerve adapts strictly from your text (low temperature, zero fabricated numbers) and builds a \(activeLanguage.name) quiz, keyword deck, and grammar breakdown.")
                .scaledFont(.footnote)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Image(systemName: isAIAdaptationReady ? "sparkles" : "exclamationmark.triangle.fill")
                    .foregroundStyle(isAIAdaptationReady ? BrandTheme.emeraldMint : .orange)
                Text(isAIAdaptationReady
                     ? "AI Adaptation Active (\(effectiveAIConfig.provider.label) · \(effectiveAIConfig.model)) — will rewrite cleanly to CEFR \(store.courseLevel.rawValue) with \(activeLanguage.name) quiz."
                     : "AI Not Connected — without AI, your pasted text opens verbatim without CEFR adaptation, translations, or full \(activeLanguage.name) quiz.")
                    .scaledFont(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !isAIAdaptationReady {
                    Button("Connect AI") {
                        showPasteArticleSheet = false
                        showAISettingsSheet = true
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle(accent: .orange))
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill((isAIAdaptationReady ? BrandTheme.emeraldMint : Color.orange).opacity(0.10))
            )

            TextField("Source headline or title (optional)", text: $customArticleTitle)
                .textFieldStyle(.roundedBorder)

            TextEditor(text: $customArticleText)
                .font(.body)
                .frame(minHeight: 160)
                .padding(6)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                )

            HStack {
                Text("\(customArticleText.trimmingCharacters(in: .whitespacesAndNewlines).count) chars")
                    .scaledFont(.caption, design: .monospaced)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    Task { await adaptPastedArticle() }
                } label: {
                    HStack(spacing: 6) {
                        if isAdaptingCustomArticle { ProgressView().controlSize(.small) }
                        Text(isAdaptingCustomArticle ? "Adapting & Verifying…" : "Build \(store.courseLevel.rawValue) Study Pack")
                    }
                }
                .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.emeraldMint))
                .disabled(isAdaptingCustomArticle || customArticleText.trimmingCharacters(in: .whitespacesAndNewlines).count < 24)
            }
        }
        .padding(24)
        .frame(minWidth: 540, minHeight: 380)
    }

    // MARK: - Actions & Helpers

    private func openArticle(_ article: NewsStoryArticle) {
        NativeAudioEngine.shared.stopSpeech()
        selectedArticle = article
        activeStage = .read
        showAllTranslations = false
        revealedParagraphIds = []
        expandedKeywordId = nil
        showGroundingDetails = false
        recallModeKeywords = false
        revealedRecallKeywordIds = []
        selectedQuizAnswers = [:]
        quizSubmitted = false
        lastQuizXPEarned = 0
    }

    private func submitQuiz(for article: NewsStoryArticle) {
        let correctCount = article.quiz.filter { selectedQuizAnswers[$0.id] == $0.correctIndex }.count
        let gained = store.recordNewsStoryQuizCompletion(
            article: article,
            correctCount: correctCount,
            totalCount: article.quiz.count
        )
        withAnimation(GoldenGateMetrics.snappySpring) {
            quizSubmitted = true
            lastQuizXPEarned = gained
        }
        if article.quiz.isEmpty || Double(correctCount) / Double(article.quiz.count) >= 0.6 {
            NativeAudioEngine.shared.playSuccessChime()
        }
    }

    @MainActor
    private func fetchLiveNews() async {
        isFetchingHeadlines = true
        errorBanner = nil
        statusBanner = nil
        defer { isFetchingHeadlines = false }

        do {
            let fetched = try await store.newsStoriesService.fetchLiveHeadlines(languageId: activeLanguageId, limit: 16)
            liveHeadlines = fetched
            store.saveNewsHeadlines(fetched, languageId: activeLanguageId)
            withAnimation(GoldenGateMetrics.panelAnimation) {
                showHeadlinesDrawer = true
                showAllHeadlines = false
            }
            let sources = Array(Set(fetched.map(\.sourceName))).sorted().joined(separator: " & ")
            statusBanner = "Loaded \(fetched.count) real \(activeLanguage.name) headlines from \(sources) — click any headline to fetch the full article."
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    @MainActor
    private func adaptHeadline(_ item: NewsHeadlineItem) async {
        adaptingHeadlineId = item.id
        errorBanner = nil
        defer { adaptingHeadlineId = nil }

        let pack = await store.newsStoriesService.adaptLiveNewsHeadline(
            item,
            targetLevel: store.courseLevel,
            config: store.aiConfig
        )
        store.saveNewsStoryArticle(pack)
        openArticle(pack)
    }

    @MainActor
    private func generateStory() async {
        isGeneratingStory = true
        errorBanner = nil
        defer { isGeneratingStory = false }

        let chosenTopic = customStoryTopic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? selectedTopicPreset.rawValue
            : customStoryTopic.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            let story = try await store.newsStoriesService.generateGradedStory(
                languageId: activeLanguageId,
                level: store.courseLevel,
                topic: chosenTopic,
                config: store.aiConfig
            )
            store.saveNewsStoryArticle(story)
            customStoryTopic = ""
            showStoryGeneratorSheet = false
            openArticle(story)
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    @MainActor
    private func adaptPastedArticle() async {
        isAdaptingCustomArticle = true
        errorBanner = nil
        defer { isAdaptingCustomArticle = false }

        do {
            let pack = try await store.newsStoriesService.adaptCustomArticle(
                rawText: customArticleText,
                sourceTitle: customArticleTitle,
                languageId: activeLanguageId,
                targetLevel: store.courseLevel,
                config: store.aiConfig
            )
            store.saveNewsStoryArticle(pack)
            customArticleTitle = ""
            customArticleText = ""
            showPasteArticleSheet = false
            openArticle(pack)
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    @MainActor
    private func reAdaptOpenArticleWithAI(_ article: NewsStoryArticle) async {
        guard isAIAdaptationReady else {
            showAISettingsSheet = true
            return
        }
        isReAdaptingOpenArticle = true
        errorBanner = nil
        defer { isReAdaptingOpenArticle = false }

        if article.kind == .liveNews, let sourceURL = article.sourceURL, !sourceURL.isEmpty {
            let headline = NewsHeadlineItem(
                id: article.id,
                languageId: article.languageId,
                sourceName: article.sourceName ?? "News",
                title: article.title,
                summary: article.summary.isEmpty ? article.fullTargetText : article.summary,
                linkURL: sourceURL,
                publishedAtISO: article.publishedAtISO
            )
            let adapted = await store.newsStoriesService.adaptLiveNewsHeadline(
                headline,
                targetLevel: article.cefrLevel,
                config: store.aiConfig
            )
            store.saveNewsStoryArticle(adapted)
            openArticle(adapted)
        } else if let raw = article.originalSourceExcerpt, !raw.isEmpty {
            do {
                let adapted = try await store.newsStoriesService.adaptCustomArticle(
                    rawText: raw,
                    sourceTitle: article.title,
                    languageId: article.languageId,
                    targetLevel: article.cefrLevel,
                    config: store.aiConfig
                )
                store.saveNewsStoryArticle(adapted)
                openArticle(adapted)
            } catch {
                errorBanner = error.localizedDescription
            }
        }
    }

    private func aiRequirementChip(requiresAI: Bool, isReady: Bool) -> some View {
        let label = requiresAI ? (isReady ? "AI" : "Needs AI") : (isReady ? "AI Adapt" : "AI Optional")
        let tint: Color = isReady ? BrandTheme.emeraldMint : (requiresAI ? .orange : .secondary)
        return Text(label)
            .scaledFont(.caption2, weight: .bold, design: .monospaced)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(tint.opacity(0.16)))
            .foregroundStyle(tint)
    }

    private func noticeBanner(text: String, isError: Bool, onDismiss: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? .orange : BrandTheme.emeraldMint)
            Text(text)
                .scaledFont(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .padding(12)
        .goldenGateSurface(
            cornerRadius: GoldenGateMetrics.nestedCornerRadius,
            tint: isError ? .orange : BrandTheme.emeraldMint
        )
    }

    private func accentColor(for kind: NewsStoryContentKind) -> Color {
        switch kind {
        case .liveNews: return BrandTheme.editorialBlue
        case .curatedStory: return BrandTheme.emeraldMint
        case .aiStory: return BrandTheme.deepGold
        case .customArticle: return Color.teal
        }
    }

    private func formattedDate(_ iso: String?) -> String? {
        guard let iso, let date = ISO8601DateFormatter().date(from: iso) else { return nil }
        let fmt = DateFormatter()
        fmt.dateStyle = .medium
        fmt.timeStyle = .short
        return fmt.string(from: date)
    }
}
