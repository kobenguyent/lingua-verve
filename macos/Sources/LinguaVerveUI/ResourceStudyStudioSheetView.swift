import SwiftUI
import WebKit
import PDFKit
import LinguaVerveCore

#if os(macOS)
import AppKit
#else
import UIKit
#endif

// MARK: - Study Studio Sheet (In-App Video + MasterClass Episode Browser / Native PDFKit Reader + Personal Notes)

public struct ResourceStudyStudioSheetView: View {
    private enum StudioRailTab: String, CaseIterable, Identifiable {
        case episodes = "Episodes"
        case notes = "Notes"
        var id: String { rawValue }
    }

    @Bindable var store: CurriculumStore
    public let resource: LearningResourceItem

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme

    @State private var notesDraft: String = ""
    @State private var showRightRail: Bool = true
    @State private var railTab: StudioRailTab = .notes

    // Playlist episodes state
    @State private var episodes: [YouTubePlaylistEpisode] = []
    @State private var isLoadingEpisodes: Bool = false
    @State private var selectedEpisodeId: String? = nil
    @State private var episodeSearchText: String = ""
    @State private var showUnwatchedOnly: Bool = false

    public init(store: CurriculumStore, resource: LearningResourceItem) {
        self.store = store
        self.resource = resource
    }

    private var record: ResourceUserRecord {
        store.resourceRecord(for: resource.id)
    }

    private var isPlaylistCourse: Bool {
        resource.youtubePlaylistId != nil && resource.youtubeVideoId == nil
    }

    private var selectedEpisode: YouTubePlaylistEpisode? {
        guard let id = selectedEpisodeId else { return episodes.first }
        return episodes.first(where: { $0.videoId == id }) ?? episodes.first
    }

    private var selectedEpisodeIndex: Int? {
        guard let current = selectedEpisode else { return nil }
        return episodes.firstIndex(where: { $0.videoId == current.videoId })
    }

    private var filteredEpisodes: [YouTubePlaylistEpisode] {
        let q = episodeSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return episodes.filter { ep in
            if showUnwatchedOnly && record.isEpisodeWatched(ep.videoId) {
                return false
            }
            if !q.isEmpty {
                let blob = "\(ep.index) \(ep.title)".lowercased()
                guard blob.contains(q) else { return false }
            }
            return true
        }
    }

    private var watchedCountInPlaylist: Int {
        guard !episodes.isEmpty else { return record.watchedEpisodeIds.count }
        let validIds = Set(episodes.map(\.videoId))
        return record.watchedEpisodeIds.filter { validIds.contains($0) }.count
    }

    private var playlistProgressFraction: Double {
        guard !episodes.isEmpty else { return 0 }
        return min(1.0, Double(watchedCountInPlaylist) / Double(episodes.count))
    }

    private var formatAccent: Color {
        resourceAccentColor(for: resource.format, scheme: colorScheme)
    }

    private var activeBrowserURL: URL? {
        if let ep = selectedEpisode, let url = URL(string: "https://www.youtube.com/watch?v=\(ep.videoId)") {
            return url
        }
        return resource.resolvedWebURL
    }

    public var body: some View {
        let isDark = colorScheme == .dark

        ZStack {
            (isDark ? Color(red: 0.08, green: 0.09, blue: 0.115) : platformBackgroundColor)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar

                Rectangle()
                    .fill(LVPalette.hairline(for: colorScheme))
                    .frame(height: 1)

                GeometryReader { geo in
                    let isWide = geo.size.width >= 780 && showRightRail
                    if isWide {
                        HStack(spacing: 0) {
                            mediaStageColumn
                                .frame(maxWidth: .infinity, maxHeight: .infinity)

                            Rectangle()
                                .fill(LVPalette.hairline(for: colorScheme))
                                .frame(width: 1)

                            rightRailColumn
                                .frame(width: min(375, max(300, geo.size.width * 0.34)))
                        }
                    } else {
                        ScrollView {
                            VStack(spacing: 0) {
                                mediaStageColumn
                                    .frame(minHeight: resource.isLocalPDF ? 420 : 360)

                                if showRightRail {
                                    Rectangle()
                                        .fill(LVPalette.hairline(for: colorScheme))
                                        .frame(height: 1)
                                    rightRailColumn
                                        .frame(minHeight: 320)
                                }
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            notesDraft = record.personalNotes
            store.markResourceOpened(resource.id)
            if isPlaylistCourse {
                railTab = .episodes
            }
        }
        .task(id: resource.youtubePlaylistId) {
            guard let playlistId = resource.youtubePlaylistId, resource.youtubeVideoId == nil else { return }
            isLoadingEpisodes = true
            let loaded = await YouTubePlaylistService.shared.fetchEpisodes(for: playlistId)
            await MainActor.run {
                episodes = loaded
                isLoadingEpisodes = false
                if let saved = record.lastEpisodeVideoId,
                   loaded.contains(where: { $0.videoId == saved }) {
                    selectedEpisodeId = saved
                } else if let first = loaded.first {
                    selectedEpisodeId = first.videoId
                }
            }
        }
        .onDisappear {
            if notesDraft != record.personalNotes {
                store.setResourceNotes(notesDraft, for: resource.id)
            }
        }
        .trackLearningSession(
            store: store,
            activity: .resources,
            languageId: resource.languageId,
            cefrLevel: resource.cefrLevel
        )
        .playAdaptiveLessonSheetFrame()
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        let isDark = colorScheme == .dark
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(formatAccent)
                        .frame(width: 6, height: 6)
                        .shadow(color: formatAccent.opacity(0.8), radius: 5)
                    Text("\(resource.cefrRangeLabel)  ·  \(resource.provider.uppercased())")
                        .scaledFont(size: 11, weight: .bold, design: .monospaced)
                        .tracking(1.1)
                        .foregroundStyle(formatAccent)
                    if !episodes.isEmpty {
                        Text("· \(episodes.count) LESSONS")
                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(.secondary)
                    }
                }

                Text(resource.title)
                    .lvFont(18.5, weight: .bold)
                    .lineLimit(1)
            }

            Spacer(minLength: 10)

            Button {
                withAnimation(LVMotion.snappyPill) {
                    showRightRail.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: showRightRail ? "sidebar.right" : (isPlaylistCourse ? "list.bullet.rectangle" : "note.text"))
                        .font(.system(size: 12, weight: .semibold))
                    Text(showRightRail ? "Theater" : (isPlaylistCourse ? "Episodes & Notes" : "Notes"))
                        .scaledFont(size: 12, weight: .semibold, design: .rounded)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(Color.primary.opacity(isDark ? 0.06 : 0.05))
                        .overlay(Capsule().strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                )
            }
            .silkyTactile(pressedScale: 0.96)

            if let url = activeBrowserURL {
                Button {
                    openURL(url)
                } label: {
                    HStack(spacing: 5) {
                        Text("Browser")
                            .scaledFont(size: 12, weight: .semibold, design: .rounded)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(isDark ? 0.06 : 0.05))
                            .overlay(Capsule().strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                    )
                }
                .silkyTactile(pressedScale: 0.96)
            }

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
                    .background(
                        Circle()
                            .fill(Color.primary.opacity(isDark ? 0.06 : 0.05))
                            .overlay(Circle().strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                    )
                    .contentShape(Circle())
            }
            .silkyTactile(pressedScale: 0.92)
            .help("Close studio")
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }

    // MARK: - Media Stage Column

    private var mediaStageColumn: some View {
        let isDark = colorScheme == .dark
        let emerald = LVPalette.emerald(for: colorScheme)
        let amber = LVPalette.flameAmber(for: colorScheme)

        return VStack(spacing: 14) {
            // Main Player Viewport
            Group {
                if resource.hasEmbeddedYouTubePlayer {
                    if isPlaylistCourse && isLoadingEpisodes && episodes.isEmpty {
                        playlistLoadingStage
                    } else if let ep = selectedEpisode {
                        // Clean single-video embed — ZERO YouTube playlist overlay blocking subtitles!
                        YouTubeEmbedWebView(videoID: ep.videoId, playlistID: nil)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        YouTubeEmbedWebView(
                            videoID: resource.youtubeVideoId,
                            playlistID: resource.youtubePlaylistId
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else if resource.isLocalPDF, let pdfURL = store.localPDFURL(for: resource) {
                    NativePDFReaderView(fileURL: pdfURL)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if resource.isLocalPDF {
                    missingPDFPlaceholder
                } else {
                    officialPortalLaunchStage
                }
            }

            // Now Playing Episode Stepper Bar (for multi-episode courses)
            if let ep = selectedEpisode, let idx = selectedEpisodeIndex {
                nowPlayingEpisodeBar(episode: ep, index: idx)
            }

            // Bottom Studio Action Bar
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(emerald)
                        .frame(width: 7, height: 7)
                    Text("Active study time tracked")
                        .scaledFont(size: 12, weight: .semibold, design: .rounded)
                        .foregroundStyle(emerald)
                }

                Spacer(minLength: 8)

                Button {
                    store.toggleResourceBookmark(resource.id)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: record.isBookmarked ? "star.fill" : "star")
                            .font(.system(size: 12, weight: .bold))
                        Text(record.isBookmarked ? "Saved" : "Save")
                            .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                    }
                    .foregroundStyle(record.isBookmarked ? amber : .primary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(record.isBookmarked ? amber.opacity(0.14) : Color.primary.opacity(isDark ? 0.06 : 0.05))
                            .overlay(
                                Capsule().strokeBorder(
                                    record.isBookmarked ? amber.opacity(0.40) : LVPalette.hairline(for: colorScheme),
                                    lineWidth: 1
                                )
                            )
                    )
                }
                .silkyTactile(pressedScale: 0.96)

                if let ep = selectedEpisode {
                    let epWatched = record.isEpisodeWatched(ep.videoId)
                    Button {
                        store.toggleEpisodeWatched(ep.videoId, for: resource.id, totalEpisodes: episodes.count)
                        // Smart auto-advance to next episode when marking watched
                        if !epWatched, let idx = selectedEpisodeIndex, idx + 1 < episodes.count {
                            selectEpisode(episodes[idx + 1])
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: epWatched ? "checkmark.circle.fill" : "checkmark")
                                .font(.system(size: 12.5, weight: .bold))
                            Text(epWatched ? "Episode Watched" : "Complete & Next →")
                                .scaledFont(size: 13, weight: .bold, design: .rounded)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8.5)
                        .background(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: epWatched
                                            ? [PlayPalette.primaryColor(for: .emerald), PlayPalette.primaryColor(for: .emerald).opacity(0.8)]
                                            : [PlayPalette.primaryColor(for: .sky), PlayPalette.primaryColor(for: .emerald)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        )
                        .shadow(color: (epWatched ? emerald : PlayPalette.primaryColor(for: .sky)).opacity(0.32), radius: 8, y: 3)
                    }
                    .silkyTactile(pressedScale: 0.96)
                } else {
                    Button {
                        store.toggleResourceCompleted(resource.id)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: record.isCompleted ? "checkmark.circle.fill" : "checkmark")
                                .font(.system(size: 12.5, weight: .bold))
                            Text(record.isCompleted ? "Completed" : "Mark Completed")
                                .scaledFont(size: 13, weight: .bold, design: .rounded)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8.5)
                        .background(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: record.isCompleted
                                            ? [PlayPalette.primaryColor(for: .emerald), PlayPalette.primaryColor(for: .emerald).opacity(0.8)]
                                            : [PlayPalette.primaryColor(for: .sky), PlayPalette.primaryColor(for: .emerald)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        )
                        .shadow(color: (record.isCompleted ? emerald : PlayPalette.primaryColor(for: .sky)).opacity(0.32), radius: 8, y: 3)
                    }
                    .silkyTactile(pressedScale: 0.96)
                }
            }
        }
        .padding(20)
    }

    private func nowPlayingEpisodeBar(episode: YouTubePlaylistEpisode, index: Int) -> some View {
        let isDark = colorScheme == .dark
        let sky = LVPalette.skyGlow(for: colorScheme)
        let hasPrev = index > 0
        let hasNext = index + 1 < episodes.count

        return HStack(spacing: 12) {
            Text(String(format: "EP %02d / %02d", episode.index, episodes.count))
                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                .monospacedDigit()
                .foregroundStyle(sky)
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(
                    Capsule()
                        .fill(sky.opacity(0.14))
                        .overlay(Capsule().strokeBorder(sky.opacity(0.32), lineWidth: 1))
                )

            Text(episode.title)
                .scaledFont(size: 13.5, weight: .semibold, design: .rounded)
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Button {
                    if hasPrev { selectEpisode(episodes[index - 1]) }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(hasPrev ? Color.primary : Color.secondary.opacity(0.4))
                        .frame(width: 28, height: 28)
                        .background(
                            Circle()
                                .fill(Color.primary.opacity(isDark ? 0.06 : 0.05))
                                .overlay(Circle().strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!hasPrev)
                .help("Previous episode")

                Button {
                    if hasNext { selectEpisode(episodes[index + 1]) }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(hasNext ? Color.primary : Color.secondary.opacity(0.4))
                        .frame(width: 28, height: 28)
                        .background(
                            Circle()
                                .fill(Color.primary.opacity(isDark ? 0.06 : 0.05))
                                .overlay(Circle().strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!hasNext)
                .help("Next episode")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.primary.opacity(isDark ? 0.04 : 0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                )
        )
    }

    private var playlistLoadingStage: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
            Text("Loading \(resource.cefrRangeLabel) Course Episodes…")
                .lvFont(15, weight: .semibold)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.black.opacity(0.32))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                )
        )
    }

    private func selectEpisode(_ episode: YouTubePlaylistEpisode) {
        selectedEpisodeId = episode.videoId
        store.setLastPlayedEpisode(episode.videoId, for: resource.id)
    }

    // MARK: - Right Rail (Segmented Episodes + Personal Study Notes)

    private var rightRailColumn: some View {
        let isDark = colorScheme == .dark
        let sky = LVPalette.skyGlow(for: colorScheme)

        return VStack(spacing: 0) {
            if isPlaylistCourse {
                HStack(spacing: 6) {
                    ForEach(StudioRailTab.allCases) { tab in
                        let selected = railTab == tab
                        Button {
                            withAnimation(LVMotion.snappyPill) { railTab = tab }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tab == .episodes ? "list.bullet.rectangle.portrait" : "note.text")
                                    .font(.system(size: 11.5, weight: .semibold))
                                Text(tab == .episodes && !episodes.isEmpty ? "Episodes (\(episodes.count))" : tab.rawValue)
                                    .scaledFont(size: 12.5, weight: selected ? .bold : .semibold, design: .rounded)
                            }
                            .foregroundStyle(selected ? sky : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(selected ? sky.opacity(0.14) : Color.clear)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(selected ? sky.opacity(0.35) : Color.clear, lineWidth: 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
                .background(Color.black.opacity(isDark ? 0.14 : 0.02))
                .overlay(alignment: .bottom) {
                    Rectangle().fill(LVPalette.hairline(for: colorScheme)).frame(height: 1)
                }
            }

            if isPlaylistCourse && railTab == .episodes {
                episodesListRail
            } else {
                notesColumn
            }
        }
        .background(Color.black.opacity(isDark ? 0.18 : 0.02))
    }

    // MARK: - MasterClass Episodes Rail

    private var episodesListRail: some View {
        let isDark = colorScheme == .dark
        let sky = LVPalette.skyGlow(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)

        return VStack(spacing: 12) {
            // Course Progress Bar
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(watchedCountInPlaylist) of \(episodes.count) watched")
                        .scaledFont(size: 12, weight: .bold, design: .rounded)
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("\(Int((playlistProgressFraction * 100).rounded()))%")
                        .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(watchedCountInPlaylist > 0 ? emerald : .secondary)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(isDark ? 0.09 : 0.08))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [PlayPalette.primaryColor(for: .sky), PlayPalette.primaryColor(for: .emerald)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(playlistProgressFraction > 0 ? 10 : 0, geo.size.width * playlistProgressFraction))
                            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: playlistProgressFraction)
                    }
                }
                .frame(height: 6)
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)

            // Search + Unwatched Filter
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("Filter lessons…", text: $episodeSearchText)
                        .textFieldStyle(.plain)
                        .scaledFont(size: 12.5, weight: .medium, design: .rounded)
                    if !episodeSearchText.isEmpty {
                        Button { episodeSearchText = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(isDark ? 0.055 : 0.045))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                        )
                )

                Button {
                    withAnimation(LVMotion.snappyPill) { showUnwatchedOnly.toggle() }
                } label: {
                    Text(showUnwatchedOnly ? "Unwatched" : "All")
                        .scaledFont(size: 11.5, weight: .bold, design: .rounded)
                        .foregroundStyle(showUnwatchedOnly ? sky : .secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(showUnwatchedOnly ? sky.opacity(0.14) : Color.primary.opacity(isDark ? 0.055 : 0.045))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(showUnwatchedOnly ? sky.opacity(0.38) : LVPalette.hairline(for: colorScheme), lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)

            // Episode Rows
            if isLoadingEpisodes && episodes.isEmpty {
                Spacer()
                ProgressView("Fetching episodes…")
                Spacer()
            } else if filteredEpisodes.isEmpty {
                Spacer()
                ContentUnavailableView(
                    "No Matching Lessons",
                    systemImage: "play.rectangle.on.rectangle",
                    description: Text("Try clearing the lesson search or Unwatched filter.")
                )
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: true) {
                        LazyVStack(spacing: 8) {
                            ForEach(filteredEpisodes) { ep in
                                episodeRow(ep)
                                    .id(ep.videoId)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 16)
                    }
                    .onChange(of: selectedEpisodeId) { _, newId in
                        if let newId {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                proxy.scrollTo(newId, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
    }

    private func episodeRow(_ ep: YouTubePlaylistEpisode) -> some View {
        let isDark = colorScheme == .dark
        let sky = LVPalette.skyGlow(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)
        let isPlaying = selectedEpisode?.videoId == ep.videoId
        let isWatched = record.isEpisodeWatched(ep.videoId)

        return Button {
            selectEpisode(ep)
        } label: {
            HStack(spacing: 10) {
                // Crisp 16:9 Thumbnail with Duration Overlay
                ZStack(alignment: .bottomTrailing) {
                    AsyncImage(url: ep.thumbnailURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        default:
                            LinearGradient(
                                colors: [Color(red: 0.08, green: 0.12, blue: 0.18), Color(red: 0.12, green: 0.16, blue: 0.22)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .overlay(
                                Image(systemName: "play.fill")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.white.opacity(0.6))
                            )
                        }
                    }
                    .frame(width: 84, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    if !ep.durationLabel.isEmpty {
                        Text(ep.durationLabel)
                            .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.black.opacity(0.78)))
                            .padding(3)
                    }

                    if isPlaying {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(sky, lineWidth: 1.5)
                            .frame(width: 84, height: 48)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(String(format: "%02d", ep.index))
                            .scaledFont(size: 10, weight: .bold, design: .monospaced)
                            .monospacedDigit()
                            .foregroundStyle(isPlaying ? sky : .secondary)

                        if isPlaying {
                            Text("PLAYING")
                                .scaledFont(size: 9, weight: .bold, design: .monospaced)
                                .foregroundStyle(sky)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(sky.opacity(0.16)))
                        }
                    }

                    Text(ep.title)
                        .scaledFont(size: 12.5, weight: isPlaying ? .bold : .semibold, design: .rounded)
                        .foregroundStyle(isPlaying ? .primary : (isWatched ? .secondary : .primary))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                // Individual Episode Watched Checkmark
                Button {
                    store.toggleEpisodeWatched(ep.videoId, for: resource.id, totalEpisodes: episodes.count)
                } label: {
                    Image(systemName: isWatched ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(isWatched ? emerald : Color.secondary.opacity(0.5))
                }
                .buttonStyle(.plain)
                .help(isWatched ? "Mark unwatched" : "Mark episode watched")
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        isPlaying
                            ? sky.opacity(isDark ? 0.14 : 0.10)
                            : Color.primary.opacity(isDark ? 0.032 : 0.025)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                isPlaying ? sky.opacity(0.45) : LVPalette.hairline(for: colorScheme),
                                lineWidth: 1
                            )
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Official Portal Stage & Missing PDF

    private var officialPortalLaunchStage: some View {
        let isDark = colorScheme == .dark
        return VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(formatAccent.opacity(0.16))
                    .frame(width: 68, height: 68)
                Image(systemName: resource.format.systemImage)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(formatAccent)
            }

            VStack(spacing: 8) {
                Text(resource.title)
                    .lvFont(20, weight: .bold)
                    .multilineTextAlignment(.center)

                Text(resource.summary)
                    .scaledFont(size: 14, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
            }

            FlowLayout(spacing: 8) {
                ForEach(resource.skills) { skill in
                    Text(skill.displayName)
                        .scaledFont(size: 11.5, weight: .semibold, design: .monospaced)
                        .foregroundStyle(formatAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(formatAccent.opacity(0.12))
                                .overlay(Capsule().strokeBorder(formatAccent.opacity(0.28), lineWidth: 1))
                        )
                }
            }
            .frame(maxWidth: 420)

            if let url = resource.resolvedWebURL {
                Button {
                    openURL(url)
                } label: {
                    HStack(spacing: 8) {
                        Text("Open Official \(resource.format.badgeLabel)")
                            .scaledFont(size: 14.5, weight: .bold, design: .rounded)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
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
                    .shadow(color: PlayPalette.primaryColor(for: .sky).opacity(0.35), radius: 12, y: 4)
                }
                .silkyTactile(pressedScale: 0.96)
                .padding(.top, 4)

                Text("Opens natively in your browser so official audio players & exercises work smoothly — keep this window open to jot German notes.")
                    .scaledFont(size: 12, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 440)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [formatAccent.opacity(isDark ? 0.14 : 0.08), Color.primary.opacity(isDark ? 0.03 : 0.02)],
                        center: .top,
                        startRadius: 20,
                        endRadius: 360
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                )
        )
    }

    private var missingPDFPlaceholder: some View {
        ContentUnavailableView(
            "Local PDF Not Found on This Device",
            systemImage: "doc.questionmark",
            description: Text("This PDF was imported on another Mac/device or removed from Application Support. Re-import the PDF via + Add Material to read it offline here.")
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
    }

    // MARK: - Personal Study Notes Rail

    private var notesColumn: some View {
        let isDark = colorScheme == .dark
        let sky = LVPalette.skyGlow(for: colorScheme)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("PERSONAL STUDY NOTES")
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .tracking(1.0)
                    .foregroundStyle(sky)

                Spacer()

                Button {
                    let prefix = notesDraft.isEmpty ? "" : "\n"
                    if let ep = selectedEpisode {
                        notesDraft += "\(prefix)• [Ep \(String(format: "%02d", ep.index))] "
                    } else {
                        notesDraft += "\(prefix)• [Phrase] — "
                    }
                    store.setResourceNotes(notesDraft, for: resource.id)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .bold))
                        Text(selectedEpisode != nil ? "Ep Note" : "Phrase")
                            .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(isDark ? 0.07 : 0.06))
                            .overlay(Capsule().strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1))
                    )
                }
                .silkyTactile(pressedScale: 0.95)
            }

            ZStack(alignment: .topLeading) {
                if notesDraft.isEmpty {
                    Text("Jot down new German phrases, timestamps (e.g. 04:12 — \"Woher kommen Sie?\"), or grammar reminders…")
                        .scaledFont(size: 13, weight: .regular, design: .rounded)
                        .foregroundStyle(.secondary.opacity(0.75))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $notesDraft)
                    .scaledFont(size: 13.5, weight: .regular, design: .rounded)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .onChange(of: notesDraft) { _, updated in
                        store.setResourceNotes(updated, for: resource.id)
                    }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.primary.opacity(isDark ? 0.04 : 0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                    )
            )

            HStack(spacing: 6) {
                Image(systemName: "externaldrive.badge.checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("Saved locally & included in JSON backups")
                    .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
    }

    private var platformBackgroundColor: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemGroupedBackground)
        #endif
    }
}

// MARK: - Error-152/153-Safe Native YouTube Player (Videos & Playlists · macOS & iOS)

public struct YouTubeEmbedWebView: View {
    public let videoID: String?
    public let playlistID: String?

    public init(videoID: String? = nil, playlistID: String? = nil) {
        self.videoID = videoID
        self.playlistID = playlistID
    }

    private var cacheKey: String {
        "\(videoID ?? "")|\(playlistID ?? "")"
    }

    /// Validated direct embed URL request with explicit reverse-domain app `Referer` header
    /// (satisfies YouTube's embedder identity check and prevents Error 152-4 / 153 in WKWebView).
    public static func makeEmbedRequest(videoID: String? = nil, playlistID: String? = nil) -> URLRequest? {
        let urlString: String
        if let rawVideo = videoID, LearningResourceURLValidator.isValidYouTubeVideoID(rawVideo) {
            if let rawList = playlistID, LearningResourceURLValidator.isValidYouTubePlaylistID(rawList) {
                urlString = "https://www.youtube.com/embed/\(rawVideo)?list=\(rawList)&playsinline=1&rel=0&modestbranding=1&cc_load_policy=1"
            } else {
                urlString = "https://www.youtube.com/embed/\(rawVideo)?playsinline=1&rel=0&modestbranding=1&cc_load_policy=1"
            }
        } else if let rawList = playlistID, LearningResourceURLValidator.isValidYouTubePlaylistID(rawList) {
            urlString = "https://www.youtube.com/embed/videoseries?list=\(rawList)&playsinline=1&rel=0&modestbranding=1&cc_load_policy=1"
        } else {
            return nil
        }

        guard let url = URL(string: urlString) else { return nil }
        var request = URLRequest(url: url)
        request.setValue("https://com.linguaverve.app/", forHTTPHeaderField: "Referer")
        return request
    }

    public var body: some View {
        PlatformYouTubeWebView(videoID: videoID, playlistID: playlistID, cacheKey: cacheKey)
    }
}

#if os(macOS)
private struct PlatformYouTubeWebView: NSViewRepresentable {
    let videoID: String?
    let playlistID: String?
    let cacheKey: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var loadedKey: String?

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
        ) {
            if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }

    func makeNSView(context: Context) -> WKWebView {
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true

        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences = prefs
        config.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
        webView.setValue(false, forKey: "drawsBackground")
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        guard context.coordinator.loadedKey != cacheKey,
              let request = YouTubeEmbedWebView.makeEmbedRequest(videoID: videoID, playlistID: playlistID) else { return }
        context.coordinator.loadedKey = cacheKey
        nsView.load(request)
    }
}
#else
private struct PlatformYouTubeWebView: UIViewRepresentable {
    let videoID: String?
    let playlistID: String?
    let cacheKey: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var loadedKey: String?

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
        ) {
            if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }

    func makeUIView(context: Context) -> WKWebView {
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true

        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences = prefs
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        guard context.coordinator.loadedKey != cacheKey,
              let request = YouTubeEmbedWebView.makeEmbedRequest(videoID: videoID, playlistID: playlistID) else { return }
        context.coordinator.loadedKey = cacheKey
        uiView.load(request)
    }
}
#endif

// MARK: - Native Apple PDFKit Reader (macOS & iOS)

public struct NativePDFReaderView: View {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public var body: some View {
        PlatformPDFKitView(fileURL: fileURL)
    }
}

#if os(macOS)
private struct PlatformPDFKitView: NSViewRepresentable {
    let fileURL: URL

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.document = PDFDocument(url: fileURL)
        return view
    }

    func updateNSView(_ nsView: PDFView, context: Context) {
        if nsView.document?.documentURL != fileURL {
            nsView.document = PDFDocument(url: fileURL)
        }
    }
}
#else
private struct PlatformPDFKitView: UIViewRepresentable {
    let fileURL: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.document = PDFDocument(url: fileURL)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document?.documentURL != fileURL {
            uiView.document = PDFDocument(url: fileURL)
        }
    }
}
#endif

// MARK: - Shared Format Accent Helper

internal func resourceAccentColor(for format: LearningResourceFormat, scheme: ColorScheme) -> Color {
    switch format {
    case .video: return PlayPalette.readableSky(for: scheme)
    case .tipsAndMethod: return LVPalette.gold(for: scheme)
    case .podcast: return PlayPalette.readableFocusLilac(for: scheme)
    case .workbookPDF: return PlayPalette.readableAmber(for: scheme)
    case .gradedNews: return PlayPalette.readableEmerald(for: scheme)
    case .referenceTool: return LVPalette.sapphire(for: scheme)
    case .personalMaterial: return PlayPalette.readableRose(for: scheme)
    }
}
