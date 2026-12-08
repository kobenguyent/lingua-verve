import SwiftUI
import LinguaVerveCore

/// Clean, rounded, unboxed editorial Topic Guidebook Sheet (Spec 004).
/// Features inline sky-blue keyword highlights, a sky-bordered rounded pattern table,
/// left-accent Watch Out / Pronunciation callouts, and inline animated Listen + 0.75× audio orbs.
public struct TopicGuidebookSheetView: View {
    public let topic: PlayTopicUnit
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    public init(topic: PlayTopicUnit) {
        self.topic = topic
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
                    Divider().opacity(0.5)
                    patternTableSection
                    Divider().opacity(0.5)
                    trapAndPronunciationSection
                    Divider().opacity(0.5)
                    essentialPhrasesSection
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 22)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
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
            Text("\(topic.subStage) · TOPIC \(topic.topicNumber) OF 12 · GUIDEBOOK")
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
        VStack(alignment: .leading, spacing: 6) {
            Text("WATCH OUT")
                .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                .foregroundStyle(roseTint)

            Text(topic.guidebook.trapWrong)
                .scaledFont(size: 14, weight: .regular, design: .rounded)
                .strikethrough(true, color: roseTint.opacity(0.8))
                .foregroundStyle(.secondary)

            Text(topic.guidebook.trapRight)
                .scaledFont(size: 14.5, weight: .bold, design: .rounded)
                .foregroundStyle(.primary)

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
                        FancyAudioOrbButton(text: phrase.german, showLabel: false, includeSlowButton: false)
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
                            NativeAudioEngine.shared.speak(phrase.german, languageId: "german", slow: true)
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
