import SwiftUI
import UniformTypeIdentifiers
import LinguaVerveCore

/// German Learning Resources Library — "The Clean Mix" (Cinema Monolith Studio) for Issue #2.
/// Combines a Unified Glass Monolith container, slim KPI strip, Recommended Next video spotlight,
/// CEFR + format filters, 2-column shimmer cards, Study Studio player + notes, and local PDF/link import.
public struct LearningResourcesNativeView: View {
    private enum CEFRFilter: String, CaseIterable, Identifiable {
        case all = "ALL"
        case a1 = "A1"
        case a2 = "A2"
        case b1 = "B1"
        case b2 = "B2"
        case c1 = "C1"
        case c2 = "C2"

        var id: String { rawValue }
        var label: String { self == .all ? "All Levels" : rawValue }

        func matches(_ level: CEFRLevel) -> Bool {
            self == .all || level.rawValue == rawValue
        }
    }

    private enum FormatFilter: String, CaseIterable, Identifiable {
        case all
        case video
        case tipsAndMethod
        case podcast
        case workbookPDF
        case gradedNews
        case referenceTool
        case personalMaterial
        case saved

        var id: String { rawValue }

        var label: String {
            switch self {
            case .all: return "All"
            case .video: return "Videos"
            case .tipsAndMethod: return "Tips & Method"
            case .podcast: return "Podcasts"
            case .workbookPDF: return "Workbooks & PDFs"
            case .gradedNews: return "Graded News"
            case .referenceTool: return "Reference"
            case .personalMaterial: return "My Materials"
            case .saved: return "Saved ★"
            }
        }
    }

    @Bindable var store: CurriculumStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appFontScale) private var fontScale

    @State private var selectedCEFR: CEFRFilter = .all
    @State private var selectedFormat: FormatFilter = .all
    @State private var searchText: String = ""
    @State private var collapsedLevels: Set<CEFRLevel> = []
    @State private var activeStudioResource: LearningResourceItem? = nil
    @State private var showAddMaterialSheet: Bool = false

    public init(store: CurriculumStore) {
        self.store = store
    }

    private var allGermanResources: [LearningResourceItem] {
        store.allLearningResources(languageId: "german")
    }

    private var spotlightResource: LearningResourceItem? {
        let target = store.courseLevel
        if let exactVideo = allGermanResources.first(where: { $0.cefrLevel == target && $0.hasEmbeddedYouTubePlayer }) {
            return exactVideo
        }
        if let exact = allGermanResources.first(where: { $0.cefrLevel == target }) {
            return exact
        }
        return allGermanResources.first
    }

    private var filteredResources: [LearningResourceItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return allGermanResources.filter { item in
            guard selectedCEFR.matches(item.cefrLevel) else { return false }

            switch selectedFormat {
            case .all: break
            case .video: guard item.format == .video else { return false }
            case .tipsAndMethod: guard item.format == .tipsAndMethod else { return false }
            case .podcast: guard item.format == .podcast else { return false }
            case .workbookPDF: guard item.format == .workbookPDF else { return false }
            case .gradedNews: guard item.format == .gradedNews else { return false }
            case .referenceTool: guard item.format == .referenceTool else { return false }
            case .personalMaterial: guard !item.isCurated || item.format == .personalMaterial else { return false }
            case .saved: guard store.resourceRecord(for: item.id).isBookmarked else { return false }
            }

            if !q.isEmpty {
                let blob = "\(item.title) \(item.provider) \(item.summary) \(item.cefrRangeLabel)".lowercased()
                guard blob.contains(q) else { return false }
            }
            return true
        }
    }

    private var bookmarkedCount: Int {
        allGermanResources.filter { store.resourceRecord(for: $0.id).isBookmarked }.count
    }

    private var completedCount: Int {
        allGermanResources.filter { store.resourceRecord(for: $0.id).isCompleted }.count
    }

    private var myMaterialsCount: Int {
        allGermanResources.filter { !$0.isCurated }.count
    }

    public var body: some View {
        ZStack {
            GoldenGateEditorialBackdrop()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    headerSection
                    monolithContainer
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 24)
                .frame(maxWidth: GoldenGateMetrics.editorialMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(item: $activeStudioResource) { resource in
            ResourceStudyStudioSheetView(store: store, resource: resource)
                .applyAppFontScale(store)
        }
        .sheet(isPresented: $showAddMaterialSheet) {
            AddCustomResourceSheetView(store: store)
                .applyAppFontScale(store)
        }
    }

    // MARK: - Unboxed Editorial Header

    private var headerSection: some View {
        let sky = LVPalette.skyGlow(for: colorScheme)
        let isDark = colorScheme == .dark

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: 16) {
                titleBlock(sky: sky)
                Spacer(minLength: 12)
                headerControls(isDark: isDark)
            }

            VStack(alignment: .leading, spacing: 12) {
                titleBlock(sky: sky)
                headerControls(isDark: isDark)
            }
        }
    }

    private func titleBlock(sky: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                Circle()
                    .fill(sky)
                    .frame(width: 6, height: 6)
                    .shadow(color: sky.opacity(0.85), radius: 5)
                Text("GERMAN IMMERSION LIBRARY  ·  A1 → C2")
                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    .tracking(1.2)
                    .foregroundStyle(sky)
            }

            Text("Videos & Study Materials")
                .lvFont(28, weight: .bold)
        }
    }

    private func headerControls(isDark: Bool) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                TextField("Search DW, Goethe, A1…", text: $searchText)
                    .textFieldStyle(.plain)
                    .scaledFont(size: 13, weight: .medium, design: .rounded)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8.5)
            .frame(width: 220)
            .background(
                Capsule()
                    .fill(Color.primary.opacity(isDark ? 0.055 : 0.045))
                    .overlay(Capsule().strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
            )

            Button {
                showAddMaterialSheet = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("Add Material")
                        .scaledFont(size: 13, weight: .bold, design: .rounded)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [PlayPalette.primaryColor(for: .sky), PlayPalette.primaryColor(for: .emerald)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                )
                .shadow(color: PlayPalette.primaryColor(for: .sky).opacity(0.28), radius: 10, y: 4)
            }
            .silkyTactile(pressedScale: 0.96)
        }
    }

    // MARK: - Unified Glass Monolith

    private var monolithContainer: some View {
        let isDark = colorScheme == .dark

        return VStack(spacing: 0) {
            kpiStrip
            if let spotlight = spotlightResource {
                cinemaSpotlight(spotlight)
            }
            filterToolbar
            catalogGrid
        }
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isDark
                            ? [Color.white.opacity(0.050), Color.white.opacity(0.017)]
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
                            Color.primary.opacity(isDark ? 0.13 : 0.10),
                            Color.primary.opacity(isDark ? 0.06 : 0.05)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(isDark ? 0.42 : 0.09), radius: 30, y: 16)
    }

    // MARK: - Slim Hairline KPI Strip

    private var kpiStrip: some View {
        let isDark = colorScheme == .dark
        let amber = LVPalette.flameAmber(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)
        let rose = PlayPalette.readableRose(for: colorScheme)

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                kpiCell(label: "German Catalog", value: "\(allGermanResources.count)", accent: .primary, showTrailingDivider: true) {
                    selectedFormat = .all
                    selectedCEFR = .all
                }
                kpiCell(label: "Bookmarked", value: "\(bookmarkedCount)", accent: amber, showTrailingDivider: true) {
                    selectedFormat = (selectedFormat == .saved) ? .all : .saved
                }
                kpiCell(label: "Completed", value: "\(completedCount)", accent: emerald, showTrailingDivider: true) {}
                kpiCell(label: "My Materials", value: "\(myMaterialsCount)", accent: rose, showTrailingDivider: false) {
                    selectedFormat = (selectedFormat == .personalMaterial) ? .all : .personalMaterial
                }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)], spacing: 0) {
                kpiCell(label: "German Catalog", value: "\(allGermanResources.count)", accent: .primary, showTrailingDivider: true) {
                    selectedFormat = .all
                    selectedCEFR = .all
                }
                kpiCell(label: "Bookmarked", value: "\(bookmarkedCount)", accent: amber, showTrailingDivider: false) {
                    selectedFormat = (selectedFormat == .saved) ? .all : .saved
                }
                kpiCell(label: "Completed", value: "\(completedCount)", accent: emerald, showTrailingDivider: true) {}
                kpiCell(label: "My Materials", value: "\(myMaterialsCount)", accent: rose, showTrailingDivider: false) {
                    selectedFormat = (selectedFormat == .personalMaterial) ? .all : .personalMaterial
                }
            }
        }
        .background(Color.black.opacity(isDark ? 0.16 : 0.025))
        .overlay(alignment: .bottom) {
            Rectangle().fill(LVPalette.hairline(for: colorScheme)).frame(height: 1)
        }
    }

    private func kpiCell(
        label: String,
        value: String,
        accent: Color,
        showTrailingDivider: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(label)
                    .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(value)
                    .lvFont(18, weight: .bold, monospacedDigits: true)
                    .foregroundStyle(accent)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .trailing) {
            if showTrailingDivider {
                Rectangle().fill(LVPalette.hairline(for: colorScheme)).frame(width: 1)
            }
        }
    }

    // MARK: - Cinema Spotlight (Recommended for Active CEFR Level)

    private func cinemaSpotlight(_ item: LearningResourceItem) -> some View {
        let isDark = colorScheme == .dark
        let sky = LVPalette.skyGlow(for: colorScheme)
        let amber = LVPalette.flameAmber(for: colorScheme)
        let rec = store.resourceRecord(for: item.id)

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 24) {
                spotlightThumbnail(item: item, sky: sky, isDark: isDark)
                    .frame(width: 330, height: 188)
                spotlightCopy(item: item, sky: sky, amber: amber, rec: rec, isDark: isDark)
            }

            VStack(alignment: .leading, spacing: 16) {
                spotlightThumbnail(item: item, sky: sky, isDark: isDark)
                    .frame(height: 185)
                spotlightCopy(item: item, sky: sky, amber: amber, rec: rec, isDark: isDark)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 22)
        .background(
            RadialGradient(
                colors: [sky.opacity(isDark ? 0.09 : 0.05), Color.clear],
                center: UnitPoint(x: 0.2, y: 0.5),
                startRadius: 20,
                endRadius: 420
            )
        )
        .overlay(alignment: .bottom) {
            Rectangle().fill(LVPalette.hairline(for: colorScheme)).frame(height: 1)
        }
    }

    private func spotlightThumbnail(item: LearningResourceItem, sky: Color, isDark: Bool) -> some View {
        Button {
            activeStudioResource = item
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isDark
                                ? [Color(red: 0.06, green: 0.10, blue: 0.16), Color(red: 0.09, green: 0.12, blue: 0.17)]
                                : [Color(red: 0.11, green: 0.16, blue: 0.24), Color(red: 0.14, green: 0.20, blue: 0.28)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RadialGradient(
                            colors: [sky.opacity(0.32), Color.clear],
                            center: UnitPoint(x: 0.25, y: 0.30),
                            startRadius: 10,
                            endRadius: 180
                        )
                    )

                VStack {
                    HStack {
                        Text("★ NEXT FOR \(item.cefrLevel.rawValue)")
                            .scaledFont(size: 10, weight: .bold, design: .monospaced)
                            .foregroundStyle(sky)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(sky.opacity(0.18)))
                        Spacer()
                        Text(item.durationLabel)
                            .scaledFont(size: 10, weight: .semibold, design: .monospaced)
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.white.opacity(0.12)))
                    }

                    Spacer()

                    ZStack {
                        Circle()
                            .fill(PlayPalette.primaryColor(for: .sky))
                            .frame(width: 52, height: 52)
                            .shadow(color: sky.opacity(0.55), radius: 16, y: 4)
                        Image(systemName: item.hasEmbeddedYouTubePlayer ? "play.fill" : item.format.systemImage)
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(x: item.hasEmbeddedYouTubePlayer ? 2 : 0)
                    }

                    Spacer()

                    HStack {
                        Text(item.provider)
                            .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                            .foregroundStyle(.white.opacity(0.82))
                        Spacer()
                    }
                }
                .padding(14)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            )
            .silkyHover(cornerRadius: 18, glowColor: sky, hoverScale: 1.015)
        }
        .silkyTactile(pressedScale: 0.98)
    }

    private func spotlightCopy(
        item: LearningResourceItem,
        sky: Color,
        amber: Color,
        rec: ResourceUserRecord,
        isDark: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Circle().fill(sky).frame(width: 5.5, height: 5.5)
                Text("RECOMMENDED FOR YOUR \(store.courseLevel.rawValue) PATH")
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .tracking(1.0)
                    .foregroundStyle(sky)
            }

            Text(item.title)
                .lvFont(22, weight: .bold)

            Text(item.summary)
                .scaledFont(size: 13.5, weight: .regular, design: .rounded)
                .foregroundStyle(.secondary)
                .lineSpacing(3)

            HStack(spacing: 10) {
                Button {
                    activeStudioResource = item
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: item.hasEmbeddedYouTubePlayer ? "play.fill" : "arrow.up.right")
                            .font(.system(size: 12, weight: .bold))
                        Text(item.hasEmbeddedYouTubePlayer ? "Watch & Take Notes" : "Open Study Studio")
                            .scaledFont(size: 13, weight: .bold, design: .rounded)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [PlayPalette.primaryColor(for: .sky), PlayPalette.primaryColor(for: .emerald)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                    .shadow(color: sky.opacity(0.28), radius: 10, y: 4)
                }
                .silkyTactile(pressedScale: 0.96)

                Button {
                    store.toggleResourceBookmark(item.id)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: rec.isBookmarked ? "star.fill" : "star")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(rec.isBookmarked ? "Saved" : "Save for Later")
                            .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                    }
                    .foregroundStyle(rec.isBookmarked ? amber : .primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(rec.isBookmarked ? amber.opacity(0.13) : Color.primary.opacity(isDark ? 0.055 : 0.045))
                            .overlay(
                                Capsule().strokeBorder(
                                    rec.isBookmarked ? amber.opacity(0.36) : LVPalette.hairline(for: colorScheme),
                                    lineWidth: 1
                                )
                            )
                    )
                }
                .silkyTactile(pressedScale: 0.96)
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Inline Filter Toolbar

    private var filterToolbar: some View {
        let isDark = colorScheme == .dark
        let sky = LVPalette.skyGlow(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)

        return VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(CEFRFilter.allCases) { level in
                        let selected = selectedCEFR == level
                        Button {
                            withAnimation(LVMotion.snappyPill) { selectedCEFR = level }
                        } label: {
                            Text(level.label)
                                .scaledFont(size: 12, weight: selected ? .bold : .semibold, design: .rounded)
                                .foregroundStyle(selected ? sky : .secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(selected ? sky.opacity(0.15) : Color.primary.opacity(isDark ? 0.045 : 0.04))
                                        .overlay(
                                            Capsule().strokeBorder(
                                                selected ? sky.opacity(0.45) : LVPalette.hairline(for: colorScheme),
                                                lineWidth: 1
                                            )
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(FormatFilter.allCases) { fmt in
                        let selected = selectedFormat == fmt
                        Button {
                            withAnimation(LVMotion.snappyPill) { selectedFormat = fmt }
                        } label: {
                            Text(fmt.label)
                                .scaledFont(size: 12, weight: selected ? .bold : .semibold, design: .rounded)
                                .foregroundStyle(selected ? emerald : .secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(selected ? emerald.opacity(0.14) : Color.primary.opacity(isDark ? 0.045 : 0.04))
                                        .overlay(
                                            Capsule().strokeBorder(
                                                selected ? emerald.opacity(0.42) : LVPalette.hairline(for: colorScheme),
                                                lineWidth: 1
                                            )
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(Color.black.opacity(isDark ? 0.10 : 0.015))
        .overlay(alignment: .bottom) {
            Rectangle().fill(LVPalette.hairline(for: colorScheme)).frame(height: 1)
        }
    }

    // MARK: - Smart CEFR Level-Grouped Shelves & Adaptive Cards

    private func levelStageLabel(_ level: CEFRLevel) -> String {
        switch level {
        case .A1: return "Breakthrough · Foundations"
        case .A2: return "Waystage · Everyday Life"
        case .B1: return "Threshold · Independence"
        case .B2: return "Vantage · Fluent Expression"
        case .C1: return "Effective Operational · Academic"
        case .C2: return "Mastery · Near-Native"
        }
    }

    private var catalogGrid: some View {
        let items = filteredResources
        let shouldGroupByLevel = selectedCEFR == .all && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return Group {
            if items.isEmpty {
                VStack(spacing: 12) {
                    ContentUnavailableView(
                        "No Matching German Resources",
                        systemImage: "play.square.stack",
                        description: Text("Try clearing filters or add your own YouTube link or local PDF textbook.")
                    )
                    HStack(spacing: 10) {
                        Button("Reset Filters") {
                            selectedCEFR = .all
                            selectedFormat = .all
                            searchText = ""
                        }
                        .buttonStyle(GoldenGateGlassPillButtonStyle())

                        Button("Add Material") {
                            showAddMaterialSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(PlayPalette.primaryColor(for: .sky))
                    }
                }
                .padding(36)
                .frame(maxWidth: .infinity)
            } else if shouldGroupByLevel {
                VStack(alignment: .leading, spacing: 26) {
                    // User's Personal Materials Band (shown first when non-empty)
                    let personalItems = items.filter { !$0.isCurated }
                    if !personalItems.isEmpty {
                        levelSection(
                            badge: "MY LIBRARY",
                            subtitle: "Personal PDFs & Saved Links",
                            accent: PlayPalette.readableRose(for: colorScheme),
                            count: personalItems.count,
                            isCollapsed: false,
                            onToggle: nil,
                            items: personalItems
                        )
                    }

                    // Smart CEFR Level Shelves (A1 → C2)
                    let curatedItems = items.filter(\.isCurated)
                    ForEach(CEFRLevel.allCases) { level in
                        let levelItems = curatedItems.filter { $0.cefrLevel == level }
                        if !levelItems.isEmpty {
                            let isCollapsed = collapsedLevels.contains(level)
                            levelSection(
                                badge: level.rawValue,
                                subtitle: levelStageLabel(level),
                                accent: BrandTheme.cefrColor(for: level.rawValue),
                                count: levelItems.count,
                                isCollapsed: isCollapsed,
                                onToggle: {
                                    withAnimation(LVMotion.snappyPill) {
                                        if isCollapsed {
                                            collapsedLevels.remove(level)
                                        } else {
                                            collapsedLevels.insert(level)
                                        }
                                    }
                                },
                                items: levelItems
                            )
                        }
                    }
                }
                .padding(24)
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: AppTypography.scaledGridMinimum(360, scale: fontScale)), spacing: 14)],
                    spacing: 14
                ) {
                    ForEach(items) { item in
                        resourceCard(item)
                    }
                }
                .padding(24)
            }
        }
    }

    private func levelSection(
        badge: String,
        subtitle: String,
        accent: Color,
        count: Int,
        isCollapsed: Bool,
        onToggle: (() -> Void)?,
        items: [LearningResourceItem]
    ) -> some View {
        let isDark = colorScheme == .dark
        let videoCount = items.filter { $0.format == .video || $0.format == .tipsAndMethod }.count

        return VStack(alignment: .leading, spacing: 14) {
            Button {
                onToggle?()
            } label: {
                HStack(spacing: 10) {
                    Text(badge)
                        .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                        .foregroundStyle(accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background(
                            Capsule()
                                .fill(accent.opacity(0.15))
                                .overlay(Capsule().strokeBorder(accent.opacity(0.35), lineWidth: 1))
                        )

                    Text(subtitle)
                        .lvFont(15.5, weight: .bold)
                        .foregroundStyle(.primary)

                    Spacer(minLength: 8)

                    Text(videoCount > 0 ? "\(videoCount) video\(videoCount == 1 ? "" : "s") · \(count) total" : "\(count) item\(count == 1 ? "" : "s")")
                        .scaledFont(size: 11.5, weight: .semibold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)

                    if onToggle != nil {
                        Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.primary.opacity(isDark ? 0.05 : 0.04)))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !isCollapsed {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: AppTypography.scaledGridMinimum(360, scale: fontScale)), spacing: 14)],
                    spacing: 14
                ) {
                    ForEach(items) { item in
                        resourceCard(item)
                    }
                }
            }
        }
    }

    private func resourceCard(_ item: LearningResourceItem) -> some View {
        let isDark = colorScheme == .dark
        let accent = resourceAccentColor(for: item.format, scheme: colorScheme)
        let rec = store.resourceRecord(for: item.id)
        let amber = LVPalette.flameAmber(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)
        let sky = LVPalette.skyGlow(for: colorScheme)

        return Button {
            activeStudioResource = item
        } label: {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: item.format.systemImage)
                            .font(.system(size: 10, weight: .bold))
                        Text(item.format.badgeLabel)
                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    }
                    .foregroundStyle(accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(accent.opacity(0.13))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(accent.opacity(0.26), lineWidth: 1)
                            )
                    )

                    Text(item.cefrRangeLabel)
                        .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                        .foregroundStyle(.primary.opacity(0.88))
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3.5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.primary.opacity(isDark ? 0.07 : 0.06))
                        )

                    if rec.hasNotes {
                        HStack(spacing: 3) {
                            Image(systemName: "note.text")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("Notes")
                                .scaledFont(size: 10, weight: .bold, design: .monospaced)
                        }
                        .foregroundStyle(sky)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(sky.opacity(0.11))
                        )
                    }

                    Spacer(minLength: 4)

                    // Bookmark toggle
                    Button {
                        store.toggleResourceBookmark(item.id)
                    } label: {
                        Image(systemName: rec.isBookmarked ? "star.fill" : "star")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(rec.isBookmarked ? amber : .secondary)
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(rec.isBookmarked ? amber.opacity(0.14) : Color.primary.opacity(isDark ? 0.05 : 0.04))
                                    .overlay(Circle().strokeBorder(rec.isBookmarked ? amber.opacity(0.40) : LVPalette.hairline(for: colorScheme), lineWidth: 1))
                            )
                    }
                    .buttonStyle(.plain)
                    .help(rec.isBookmarked ? "Remove bookmark" : "Save resource")

                    // Completed toggle
                    Button {
                        store.toggleResourceCompleted(item.id)
                    } label: {
                        Image(systemName: rec.isCompleted ? "checkmark" : "circle")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(rec.isCompleted ? emerald : .secondary)
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(rec.isCompleted ? emerald.opacity(0.14) : Color.primary.opacity(isDark ? 0.05 : 0.04))
                                    .overlay(Circle().strokeBorder(rec.isCompleted ? emerald.opacity(0.42) : LVPalette.hairline(for: colorScheme), lineWidth: 1))
                            )
                    }
                    .buttonStyle(.plain)
                    .help(rec.isCompleted ? "Mark uncompleted" : "Mark completed")
                }

                Text(item.title)
                    .lvFont(16, weight: .bold)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)

                Text(item.summary)
                    .scaledFont(size: 13, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 0)

                Rectangle()
                    .fill(LVPalette.hairline(for: colorScheme))
                    .frame(height: 1)

                HStack(spacing: 8) {
                    Text("\(item.provider) · \(item.durationLabel)")
                        .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer(minLength: 6)

                    if !rec.watchedEpisodeIds.isEmpty {
                        Text("\(rec.watchedEpisodeIds.count) watched · Resume →")
                            .scaledFont(size: 11.5, weight: .bold, design: .rounded)
                            .foregroundStyle(emerald)
                    } else {
                        Text("\(item.isLocalPDF ? "Open Reader" : (item.youtubePlaylistId != nil && item.youtubeVideoId == nil ? "Episodes" : item.format.primaryActionLabel)) →")
                            .scaledFont(size: 12, weight: .bold, design: .rounded)
                            .foregroundStyle(sky)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 184, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.primary.opacity(isDark ? 0.032 : 0.025))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                    )
            )
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [.clear, accent.opacity(0.75), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 1.5)
                .padding(.horizontal, 18)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .silkyHover(cornerRadius: 18, glowColor: accent, hoverScale: 1.01)
        }
        .silkyTactile(pressedScale: 0.985)
        .contextMenu {
            Button {
                activeStudioResource = item
            } label: {
                Label("Open in Study Studio", systemImage: "play.rectangle")
            }
            Button {
                store.toggleResourceBookmark(item.id)
            } label: {
                Label(rec.isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: rec.isBookmarked ? "star.slash" : "star")
            }
            Button {
                store.toggleResourceCompleted(item.id)
            } label: {
                Label(rec.isCompleted ? "Mark Uncompleted" : "Mark Completed", systemImage: "checkmark.circle")
            }
            if !item.isCurated {
                Divider()
                Button(role: .destructive) {
                    store.deleteCustomResource(item.id)
                } label: {
                    Label("Delete My Material", systemImage: "trash")
                }
            }
        }
    }
}

// MARK: - Add Custom Material Sheet (YouTube / HTTPS Link or Local PDF Import)

public struct AddCustomResourceSheetView: View {
    private enum ImportMode: String, CaseIterable, Identifiable {
        case webLink = "YouTube / Web Link"
        case localPDF = "Local PDF Textbook"
        var id: String { rawValue }
    }

    @Bindable var store: CurriculumStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var mode: ImportMode = .webLink
    @State private var title: String = ""
    @State private var urlString: String = ""
    @State private var summary: String = ""
    @State private var cefrLevel: CEFRLevel = .A1
    @State private var format: LearningResourceFormat = .video
    @State private var pickedPDFURL: URL? = nil
    @State private var showPDFImporter: Bool = false
    @State private var errorMessage: String? = nil

    public init(store: CurriculumStore) {
        self.store = store
    }

    private var detectedYouTubeId: String? {
        LearningResourceURLValidator.extractYouTubeVideoID(from: urlString)
    }

    private var detectedYouTubePlaylistId: String? {
        LearningResourceURLValidator.extractYouTubePlaylistID(from: urlString)
    }

    public var body: some View {
        let sky = LVPalette.skyGlow(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)

        NavigationStack {
            Form {
                Section {
                    Picker("Source Type", selection: $mode) {
                        ForEach(ImportMode.allCases) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Details") {
                    TextField("Title (e.g. Menschen A1.2 Arbeitsbuch or Easy German #412)", text: $title)

                    Picker("CEFR Level", selection: $cefrLevel) {
                        ForEach(CEFRLevel.allCases) { level in
                            Text(level.rawValue).tag(level)
                        }
                    }

                    if mode == .webLink {
                        TextField("https://youtube.com/watch?v=... or https://...", text: $urlString)
                            .autocorrectionDisabled()

                        if let ytId = detectedYouTubeId {
                            Label("YouTube video detected (\(ytId)) — will play natively inside LinguaVerve", systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(emerald)
                        } else if detectedYouTubePlaylistId != nil {
                            Label("YouTube playlist detected — all episodes will play natively inside LinguaVerve", systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(emerald)
                        }

                        Picker("Format", selection: $format) {
                            Text("Video").tag(LearningResourceFormat.video)
                            Text("Tips & Method").tag(LearningResourceFormat.tipsAndMethod)
                            Text("Podcast").tag(LearningResourceFormat.podcast)
                            Text("Workbook / PDF").tag(LearningResourceFormat.workbookPDF)
                            Text("Graded News / Reading").tag(LearningResourceFormat.gradedNews)
                            Text("Reference Tool").tag(LearningResourceFormat.referenceTool)
                        }
                    } else {
                        HStack {
                            if let pickedPDFURL {
                                Label(pickedPDFURL.lastPathComponent, systemImage: "doc.fill")
                                    .foregroundStyle(sky)
                                    .lineLimit(1)
                            } else {
                                Text("No PDF selected yet")
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Choose PDF…") {
                                showPDFImporter = true
                            }
                        }

                        Text("Imported PDFs are copied safely into Application Support and open natively with Apple PDFKit offline.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    TextField("Optional short note (e.g. Chapters 1–4 grammar drills)", text: $summary)
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Add German Material")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveMaterial() }
                        .fontWeight(.semibold)
                }
            }
            .fileImporter(
                isPresented: $showPDFImporter,
                allowedContentTypes: [.pdf],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let first = urls.first {
                        pickedPDFURL = first
                        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            title = first.deletingPathExtension().lastPathComponent
                        }
                        errorMessage = nil
                    }
                case .failure(let err):
                    errorMessage = err.localizedDescription
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 500, idealWidth: 540, minHeight: 420, idealHeight: 460)
        #endif
    }

    private func saveMaterial() {
        errorMessage = nil
        if mode == .webLink {
            let res = store.addCustomLinkResource(
                title: title,
                summary: summary,
                cefrLevel: cefrLevel,
                format: format,
                urlString: urlString,
                languageId: "german"
            )
            switch res {
            case .success:
                dismiss()
            case .failure(let err):
                errorMessage = err.localizedDescription
            }
        } else {
            guard let pickedPDFURL else {
                errorMessage = "Please choose a local .pdf file first."
                return
            }
            let res = store.addCustomPDFResource(
                title: title,
                summary: summary,
                cefrLevel: cefrLevel,
                sourceURL: pickedPDFURL,
                languageId: "german"
            )
            switch res {
            case .success:
                dismiss()
            case .failure(let err):
                errorMessage = err.localizedDescription
            }
        }
    }
}
