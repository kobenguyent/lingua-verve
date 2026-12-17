import SwiftUI
import LinguaVerveCore

/// Clean, rounded, unboxed editorial Topic Guidebook Sheet (Spec 004).
/// Features inline sky-blue keyword highlights, a sky-bordered rounded pattern table,
/// left-accent Watch Out / Pronunciation callouts, and inline animated Listen + 0.75× audio orbs.
public struct TopicGuidebookSheetView: View {
    public let topic: PlayTopicUnit
    private var store: CurriculumStore?
    private let totalTopicsInLevel: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var aiPhrases: [GuidebookPhrase] = []
    @State private var selectedContext: PlayRemixVibe = .everyday
    @State private var customContext: String = ""
    @State private var isGeneratingPhrases: Bool = false
    @State private var generationError: String? = nil
    @State private var showAISettingsSheet: Bool = false
    @State private var activeStudioResource: LearningResourceItem? = nil

    public init(topic: PlayTopicUnit, store: CurriculumStore? = nil, totalTopicsInLevel: Int = 12) {
        self.topic = topic
        self.store = store
        self.totalTopicsInLevel = totalTopicsInLevel
    }

    private var skyTint: Color { PlayPalette.readableSky(for: colorScheme) }
    private var roseTint: Color { PlayPalette.readableRose(for: colorScheme) }
    private var amberTint: Color { PlayPalette.readableAmber(for: colorScheme) }
    private var tableBorder: Color { skyTint.opacity(colorScheme == .dark ? 0.34 : 0.28) }
    private var tableHeaderFill: Color { skyTint.opacity(colorScheme == .dark ? 0.14 : 0.09) }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    headerSection
                    Divider().opacity(0.5)
                    coreIdeaSection
                    if let visual = topic.guidebook.visual {
                        ExplanationVisualView(visual: visual, languageId: topic.languageId)
                    }
                    Divider().opacity(0.5)
                    patternTableSection
                    Divider().opacity(0.5)
                    trapAndPronunciationSection
                    Divider().opacity(0.5)
                    essentialPhrasesSection
                    if store != nil {
                        Divider().opacity(0.5)
                        aiPhraseLabSection
                        if !recommendedTopicResources.isEmpty {
                            Divider().opacity(0.5)
                            watchAndStudyMoreSection
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 22)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .onAppear {
                if let store {
                    aiPhrases = store.aiGuidebookPhrases(for: topic.id)
                }
            }
            .sheet(isPresented: $showAISettingsSheet) {
                if let store {
                    AIProviderSheetView(store: store)
                        .applyAppFontScale(store)
                }
            }
            .sheet(item: $activeStudioResource) { resource in
                if let store {
                    ResourceStudyStudioSheetView(store: store, resource: resource)
                        .applyAppFontScale(store)
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .scaledFont(size: 13.5, weight: .semibold, design: .rounded)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 580, idealWidth: 660, minHeight: 560, idealHeight: 680)
        #endif
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(topic.subStage) · TOPIC \(topic.topicNumber) OF \(totalTopicsInLevel) · GUIDEBOOK")
                .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                .foregroundStyle(skyTint)

            Text(topic.title)
                .scaledFont(size: 24, weight: .bold, design: .rounded)
                .foregroundStyle(.primary)

            Text(topic.englishTitle)
                .scaledFont(size: 14.5, weight: .medium, design: .rounded)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 01 · Core Idea (Inline Sky-Blue Highlighted Prose)

    private var coreIdeaSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(topic.guidebook.conceptHeading)
                .scaledFont(size: 18, weight: .bold, design: .rounded)
                .foregroundStyle(.primary)

            Text(highlightedPlainExplanation)
                .scaledFont(size: 15, weight: .regular, design: .rounded)
                .lineSpacing(5)
                .foregroundStyle(.primary.opacity(0.92))
        }
    }

    private var highlightedPlainExplanation: AttributedString {
        var attributed = AttributedString(topic.guidebook.plainExplanation)
        for term in topic.guidebook.highlightedTerms where !term.isEmpty {
            var searchStart = attributed.startIndex
            while searchStart < attributed.endIndex,
                  let range = attributed[searchStart..<attributed.endIndex].range(of: term, options: .caseInsensitive) {
                attributed[range].foregroundColor = skyTint
                attributed[range].inlinePresentationIntent = .stronglyEmphasized
                searchStart = range.upperBound
            }
        }
        return attributed
    }

    // MARK: - 02 · Clean Rounded Sky-Bordered Grammar Table

    private var patternTableSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Word Order & Pattern")
                .scaledFont(size: 18, weight: .bold, design: .rounded)
                .foregroundStyle(.primary)

            VStack(spacing: 0) {
                // Header row
                let colCount = max(1, topic.guidebook.patternHeaders.count)
                HStack(spacing: 0) {
                    ForEach(0..<colCount, id: \.self) { idx in
                        Text(topic.guidebook.patternHeaders[idx])
                            .scaledFont(size: 13, weight: .bold, design: .rounded)
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .overlay(alignment: .leading) {
                                if idx > 0 {
                                    Rectangle().fill(tableBorder).frame(width: 1)
                                }
                            }
                    }
                }
                .background(tableHeaderFill)

                // Body rows
                ForEach(Array(topic.guidebook.patternRows.enumerated()), id: \.offset) { _, row in
                    Rectangle().fill(tableBorder).frame(height: 1)
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(0..<colCount, id: \.self) { cIdx in
                            let cellText = cIdx < row.count ? row[cIdx] : ""
                            Text(cellText)
                                .scaledFont(size: 14, weight: cIdx == 1 ? .bold : .regular, design: .rounded)
                                .foregroundStyle(cIdx == 1 ? skyTint : .primary.opacity(0.92))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)
                                .overlay(alignment: .leading) {
                                    if cIdx > 0 {
                                        Rectangle().fill(tableBorder).frame(width: 1)
                                    }
                                }
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(tableBorder, lineWidth: 1.5)
            )
        }
    }

    // MARK: - Watch Out & Pronunciation Left-Accent Callouts

    private var trapAndPronunciationSection: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 24) {
                trapCallout.frame(maxWidth: .infinity, alignment: .leading)
                earCallout.frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 18) {
                trapCallout
                earCallout
            }
        }
    }

    private var trapCallout: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("WATCH OUT")
                .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                .foregroundStyle(roseTint)

            CorrectionDiffView(
                original: topic.guidebook.trapWrong,
                corrected: topic.guidebook.trapRight
            )

            Text(topic.guidebook.trapReason)
                .scaledFont(size: 13, weight: .regular, design: .rounded)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
        }
        .padding(.leading, 14)
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(roseTint.opacity(0.75))
                .frame(width: 3)
        }
    }

    private var earCallout: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("PRONUNCIATION & EAR")
                .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                .foregroundStyle(amberTint)

            Text(topic.guidebook.pronunciationTip)
                .scaledFont(size: 14, weight: .regular, design: .rounded)
                .foregroundStyle(.primary.opacity(0.9))
                .lineSpacing(4)
        }
        .padding(.leading, 14)
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(amberTint.opacity(0.75))
                .frame(width: 3)
        }
    }

    // MARK: - 03 · Essential Phrases (Borderless Inline Left Audio Orb)

    private var essentialPhrasesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Essential Phrases")
                    .scaledFont(size: 18, weight: .bold, design: .rounded)
                    .foregroundStyle(.primary)
                Spacer()
                Text("Tap orb for normal or 0.75× slow")
                    .scaledFont(size: 12, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 0) {
                ForEach(Array(topic.guidebook.phrases.enumerated()), id: \.element.id) { idx, phrase in
                    if idx > 0 {
                        Divider().opacity(0.45)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        FancyAudioOrbButton(text: phrase.german, languageId: topic.languageId, showLabel: false, includeSlowButton: false)
                            .padding(.top, 2)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(phrase.german)
                                .scaledFont(size: 15.5, weight: .bold, design: .rounded)
                                .foregroundStyle(.primary)
                            Text(phrase.english)
                                .scaledFont(size: 13.5, weight: .regular, design: .rounded)
                                .foregroundStyle(.secondary)
                            Text(phrase.grammarNote)
                                .scaledFont(size: 12, weight: .medium, design: .rounded)
                                .foregroundStyle(skyTint)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Button {
                            NativeAudioEngine.shared.speak(phrase.german, languageId: topic.languageId, slow: true)
                        } label: {
                            Text("0.75×")
                                .scaledFont(size: 11.5, weight: .semibold, design: .monospaced)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule()
                                        .fill(Color.primary.opacity(0.05))
                                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
                                )
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 2)
                    }
                    .padding(.vertical, 12)
                }
            }
        }
    }

    // MARK: - 04 · AI Phrase Lab (Pillar 3 — On-Demand Contextual Examples)

    private var aiPhraseLabSection: some View {
        let aiReady = store?.isPlayAIReady(for: topic.languageId) ?? false
        let modelLabel = store?.activePlayAIModelLabel(for: topic.languageId) ?? ""

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Label("AI Phrase Lab", systemImage: "sparkles")
                    .scaledFont(size: 18, weight: .bold, design: .rounded)
                    .foregroundStyle(.primary)
                Spacer()
                if aiReady {
                    Text(modelLabel)
                        .scaledFont(size: 11.5, weight: .semibold, design: .monospaced)
                        .foregroundStyle(skyTint)
                        .lineLimit(1)
                } else {
                    Button {
                        showAISettingsSheet = true
                    } label: {
                        Text("Connect AI")
                            .scaledFont(size: 12, weight: .semibold, design: .rounded)
                            .foregroundStyle(skyTint)
                    }
                    .buttonStyle(.plain)
                }
            }

            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach([PlayRemixVibe.everyday, .work, .travel, .witty, .academic], id: \.self) { vibe in
                    let isSelected = selectedContext == vibe
                    Button {
                        selectedContext = vibe
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: vibe.iconName)
                                .font(.system(size: 11, weight: .semibold))
                            Text(vibe.label)
                                .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                        }
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(isSelected ? skyTint : Color.primary.opacity(0.06))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 10) {
                TextField("Optional custom scene (e.g. ordering espresso, tech interview)…", text: $customContext)
                    .textFieldStyle(.plain)
                    .scaledFont(size: 13.5, weight: .regular, design: .rounded)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.045))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                            )
                    )

                Button {
                    if aiReady {
                        generateFreshPhrases()
                    } else {
                        showAISettingsSheet = true
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isGeneratingPhrases {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "sparkles")
                                .font(.system(size: 12, weight: .bold))
                        }
                        Text(isGeneratingPhrases ? "Generating…" : "3 Fresh Phrases")
                            .scaledFont(size: 13, weight: .bold, design: .rounded)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(skyTint))
                }
                .buttonStyle(.plain)
                .disabled(isGeneratingPhrases)
            }

            if let err = generationError {
                Text(err)
                    .scaledFont(size: 12.5, weight: .medium, design: .rounded)
                    .foregroundStyle(roseTint)
            }

            if !aiPhrases.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(aiPhrases.enumerated()), id: \.element.id) { idx, phrase in
                        if idx > 0 {
                            Divider().opacity(0.45)
                        }
                        HStack(alignment: .top, spacing: 12) {
                            FancyAudioOrbButton(text: phrase.german, languageId: topic.languageId, showLabel: false, includeSlowButton: false)
                                .padding(.top, 2)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(phrase.german)
                                    .scaledFont(size: 15.5, weight: .bold, design: .rounded)
                                    .foregroundStyle(.primary)
                                Text(phrase.english)
                                    .scaledFont(size: 13.5, weight: .regular, design: .rounded)
                                    .foregroundStyle(.secondary)
                                Text(phrase.grammarNote)
                                    .scaledFont(size: 12, weight: .medium, design: .rounded)
                                    .foregroundStyle(skyTint)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Button {
                                NativeAudioEngine.shared.speak(phrase.german, languageId: topic.languageId, slow: true)
                            } label: {
                                Text("0.75×")
                                    .scaledFont(size: 11.5, weight: .semibold, design: .monospaced)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(
                                        Capsule()
                                            .fill(Color.primary.opacity(0.05))
                                            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
                                    )
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 2)
                        }
                        .padding(.vertical, 12)
                    }
                }
            }
        }
    }

    // MARK: - Contextual "Watch & Study More" Shelf (Issue #2)

    private var recommendedTopicResources: [LearningResourceItem] {
        guard let store else { return [] }
        return store.recommendedResources(for: topic, limit: 2)
    }

    private var watchAndStudyMoreSection: some View {
        let isDark = colorScheme == .dark
        let picks = recommendedTopicResources

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(skyTint)
                        .frame(width: 5.5, height: 5.5)
                    Text("WATCH & STUDY MORE FOR \(topic.subStage)")
                        .scaledFont(size: 11, weight: .bold, design: .monospaced)
                        .tracking(1.0)
                        .foregroundStyle(skyTint)
                }
                Spacer()
                Text("Curated German Immersion")
                    .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                ForEach(picks) { item in
                    let accent = resourceAccentColor(for: item.format, scheme: colorScheme)
                    Button {
                        activeStudioResource = item
                    } label: {
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(spacing: 6) {
                                HStack(spacing: 4) {
                                    Image(systemName: item.format.systemImage)
                                        .font(.system(size: 9.5, weight: .bold))
                                    Text(item.format.badgeLabel)
                                        .scaledFont(size: 10, weight: .bold, design: .monospaced)
                                }
                                .foregroundStyle(accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(accent.opacity(0.13))
                                )

                                Text(item.cefrRangeLabel)
                                    .scaledFont(size: 10, weight: .bold, design: .monospaced)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 6.5)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(Color.primary.opacity(isDark ? 0.07 : 0.05))
                                    )

                                Spacer()
                            }

                            Text(item.title)
                                .scaledFont(size: 14, weight: .bold, design: .rounded)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)

                            HStack {
                                Text(item.provider)
                                    .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                Spacer()
                                Text("Open →")
                                    .scaledFont(size: 11.5, weight: .bold, design: .rounded)
                                    .foregroundStyle(skyTint)
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.primary.opacity(isDark ? 0.04 : 0.03))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                                )
                        )
                        .overlay(alignment: .top) {
                            LinearGradient(
                                colors: [.clear, accent.opacity(0.70), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(height: 1.5)
                            .padding(.horizontal, 14)
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .silkyHover(cornerRadius: 14, glowColor: accent, hoverScale: 1.015)
                    }
                    .silkyTactile(pressedScale: 0.98)
                }
            }
        }
    }

    private func generateFreshPhrases() {
        guard let store else { return }
        isGeneratingPhrases = true
        generationError = nil
        let contextHint = customContext.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? selectedContext.promptDirective
            : customContext.trimmingCharacters(in: .whitespacesAndNewlines)
        let avoid = topic.guidebook.phrases.map(\.german) + aiPhrases.map(\.german)

        Task {
            do {
                let fresh = try await store.aiPlayService.generateGuidebookPhrases(
                    config: store.aiConfig,
                    topic: topic,
                    contextHint: contextHint,
                    avoidPhrases: avoid
                )
                await MainActor.run {
                    aiPhrases = store.appendAIGuidebookPhrases(fresh, topicId: topic.id, languageId: topic.languageId)
                    isGeneratingPhrases = false
                }
            } catch {
                await MainActor.run {
                    generationError = error.localizedDescription
                    isGeneratingPhrases = false
                }
            }
        }
    }
}
