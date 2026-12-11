import SwiftUI
import LinguaVerveCore

/// Unified Golden Gate Editorial renderer for all 8 declarative `ExplanationVisual` primitives.
public struct ExplanationVisualView: View {
    public let visual: ExplanationVisual
    public let languageId: String
    @State private var selectedPhonemeIndex: Int = 0

    public init(visual: ExplanationVisual, languageId: String = "english") {
        self.visual = visual
        self.languageId = languageId
    }

    private var kindHeader: (label: String, icon: String) {
        switch visual.kind {
        case .tenseTimeline: return ("Time & Aspect Map", "clock.arrow.2.circlepath")
        case .sentenceBracket: return ("Sentence Architecture", "square.stack.3d.up.fill")
        case .decisionFlow: return ("Decision Map", "arrow.triangle.branch")
        case .spatialMap: return ("Spatial Mental Model", "scope")
        case .phoneticArticulatory: return ("Sound & Articulation", "waveform")
        case .registerLadder: return ("Formality Ladder", "slider.vertical.3")
        case .contrastMatrix: return ("Visual Contrast", "square.grid.2x2.fill")
        case .wordAnatomy: return ("Word Anatomy", "puzzlepiece.extension.fill")
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Label(kindHeader.label.uppercased(), systemImage: kindHeader.icon)
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(BrandTheme.editorialBlue)

                Text(visual.title)
                    .scaledFont(.headline, weight: .bold, design: .serif)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let subtitle = visual.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .scaledFont(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let preset = visual.scenePreset {
                scenePresetView(preset)
            } else {
                switch visual.kind {
                case .tenseTimeline:
                    tenseTimelineBody
                case .sentenceBracket:
                    sentenceBracketBody
                case .decisionFlow:
                    decisionFlowBody
                case .spatialMap:
                    spatialMapBody
                case .phoneticArticulatory:
                    phoneticArticulatoryBody
                case .registerLadder:
                    registerLadderBody
                case .contrastMatrix:
                    contrastMatrixBody
                case .wordAnatomy:
                    wordAnatomyBody
                }
            }

            if let caption = visual.caption, !caption.isEmpty {
                Divider().opacity(0.45)
                Text(caption)
                    .scaledFont(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(visual.title). \(visual.caption ?? visual.subtitle ?? "")")
    }

    @ViewBuilder
    private func scenePresetView(_ preset: VisualScenePreset) -> some View {
        switch preset {
        case .germanV2Machine:
            InteractiveSyntaxMachineView(
                initialMode: visual.title.lowercased().contains("kicker") ? .weil : .normal
            )
        case .germanTwoWayDoorway:
            TwoWayDoorwaySceneView()
        case .englishAtOnIn3D:
            EnglishAtOnIn3DSceneView()
        case .japaneseKosoadoPeople:
            JapaneseTwoPersonSceneView(isGiving: false)
        case .japaneseGivingArrows:
            JapaneseTwoPersonSceneView(isGiving: true)
        case .tenseWaveFlash:
            TenseFilmstripView(languageId: languageId)
        case .vocalTractSagittal:
            VocalTractSceneView(languageId: languageId)
        case .japaneseMoraPitch:
            phoneticArticulatoryBody
        case .separableVerbLaunch:
            wordAnatomyBody
        }
    }

    // MARK: - 1. Tense Timeline (SwiftUI Canvas Axis + Legend Cards)

    private var tenseTimelineBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            Canvas { context, size in
                let padX: CGFloat = 20
                let axisY: CGFloat = size.height * 0.54
                let usableW = max(1, size.width - padX * 2)
                let mapX: (Double) -> CGFloat = { pos in
                    padX + CGFloat(max(0, min(100, pos)) / 100.0) * usableW
                }

                // Baseline
                var baseLine = Path()
                baseLine.move(to: CGPoint(x: padX, y: axisY))
                baseLine.addLine(to: CGPoint(x: size.width - padX, y: axisY))
                context.stroke(baseLine, with: .color(.secondary.opacity(0.4)), lineWidth: 2)

                // NOW vertical dashed marker
                let nowX = mapX(50)
                var nowLine = Path()
                nowLine.move(to: CGPoint(x: nowX, y: 12))
                nowLine.addLine(to: CGPoint(x: nowX, y: size.height - 14))
                context.stroke(
                    nowLine,
                    with: .color(.secondary.opacity(0.5)),
                    style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])
                )

                for (idx, item) in visual.items.enumerated() {
                    let color = VisualTonePalette.accent(for: item.tone)
                    let start = item.position ?? Double((idx + 1) * 100 / max(2, visual.items.count + 1))
                    let x1 = mapX(start)
                    let y = axisY + (idx % 2 == 0 ? -12 : 12)

                    if let end = item.spanEnd, end > start {
                        let x2 = mapX(end)
                        let rect = CGRect(x: x1, y: y - 5, width: max(10, x2 - x1), height: 10)
                        let pill = Path(roundedRect: rect, cornerRadius: 5)
                        context.fill(pill, with: .color(color.opacity(0.24)))
                        context.stroke(pill, with: .color(color), lineWidth: 2)
                    } else {
                        let dot = Path(ellipseIn: CGRect(x: x1 - 6, y: axisY - 6, width: 12, height: 12))
                        context.fill(dot, with: .color(color.opacity(0.22)))
                        context.stroke(dot, with: .color(color), lineWidth: 2.5)
                    }
                }
            }
            .frame(height: 66)
            .overlay(alignment: .top) {
                Text("NOW")
                    .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
            }
            .overlay(alignment: .bottomLeading) {
                Text("PAST")
                    .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 8)
            }
            .overlay(alignment: .bottomTrailing) {
                Text("FUTURE")
                    .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 8)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.03)))

            itemGrid(visual.items)
        }
    }

    // MARK: - 2. Sentence Bracket (Overhead Arcs + Slot Row)

    private var sentenceBracketBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let arcs = visual.arcs, !arcs.isEmpty {
                let count = max(1, visual.items.count)
                Canvas { context, size in
                    for arc in arcs {
                        let x1 = (CGFloat(arc.from) + 0.5) / CGFloat(count) * size.width
                        let x2 = (CGFloat(arc.to) + 0.5) / CGFloat(count) * size.width
                        let midX = (x1 + x2) / 2
                        let color = VisualTonePalette.accent(for: arc.tone ?? .amber)

                        var path = Path()
                        path.move(to: CGPoint(x: x1, y: size.height - 4))
                        path.addQuadCurve(
                            to: CGPoint(x: x2, y: size.height - 4),
                            control: CGPoint(x: midX, y: 6)
                        )
                        context.stroke(
                            path,
                            with: .color(color),
                            style: StrokeStyle(lineWidth: 2.2, dash: [5, 3])
                        )
                    }
                }
                .frame(height: 36)
                .overlay(alignment: .top) {
                    if let firstArc = arcs.first {
                        let color = VisualTonePalette.accent(for: firstArc.tone ?? .amber)
                        Text(firstArc.label)
                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(color)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(color.opacity(0.14)))
                    }
                }
            }

            itemGrid(visual.items)
        }
    }

    // MARK: - 3. Decision Flow

    private var decisionFlowBody: some View {
        itemGrid(visual.items, prefixCondition: true)
    }

    // MARK: - 4. Spatial Map (Concentric Vector Rings + Legend)

    private var spatialMapBody: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 14) {
                spatialRingsCanvas.frame(width: 140, height: 120)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(visual.items) { item in
                        compactItemRow(item)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 10) {
                spatialRingsCanvas.frame(height: 110)
                ForEach(visual.items) { item in
                    compactItemRow(item)
                }
            }
        }
    }

    private var spatialRingsCanvas: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let maxR = min(size.width, size.height) * 0.44
            let visible = Array(visual.items.prefix(4))
            for (idx, item) in visible.enumerated() {
                let color = VisualTonePalette.accent(for: item.tone)
                let r = max(12, maxR - CGFloat(idx) * (maxR / CGFloat(max(2, visible.count + 1))))
                let circle = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
                context.fill(circle, with: .color(color.opacity(0.14)))
                context.stroke(circle, with: .color(color), lineWidth: 2)
            }
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.03)))
    }

    // MARK: - 5. Phonetic Articulatory (Interactive Selector + Detail)

    private var phoneticArticulatoryBody: some View {
        let safeIdx = min(selectedPhonemeIndex, max(0, visual.items.count - 1))
        return VStack(alignment: .leading, spacing: 10) {
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(Array(visual.items.enumerated()), id: \.offset) { idx, item in
                    let isSel = idx == safeIdx
                    Button {
                        NativeAudioEngine.shared.playClickSound()
                        selectedPhonemeIndex = idx
                    } label: {
                        Text(item.badge ?? item.label)
                            .scaledFont(.caption, weight: isSel ? .bold : .medium, design: .monospaced)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isSel ? BrandTheme.editorialBlue.opacity(0.20) : Color.primary.opacity(0.05))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(isSel ? BrandTheme.editorialBlue : Color.primary.opacity(0.10), lineWidth: 1)
                            )
                            .foregroundStyle(isSel ? BrandTheme.editorialBlue : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }

            if safeIdx < visual.items.count {
                compactItemRow(visual.items[safeIdx])
            }
        }
    }

    // MARK: - 6. Register Ladder

    private var registerLadderBody: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(visual.items) { item in
                compactItemRow(item)
            }
        }
    }

    // MARK: - 7. Contrast Matrix

    private var contrastMatrixBody: some View {
        itemGrid(visual.items)
    }

    // MARK: - 8. Word Anatomy

    private var wordAnatomyBody: some View {
        FlowLayout(spacing: 8, lineSpacing: 8) {
            ForEach(Array(visual.items.enumerated()), id: \.offset) { idx, item in
                let color = VisualTonePalette.accent(for: item.tone)
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let badge = item.badge {
                            Text(badge.uppercased())
                                .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                                .foregroundStyle(color)
                        }
                        Text(item.label)
                            .scaledFont(.subheadline, weight: .bold, design: .monospaced)
                        if let detail = item.detail {
                            Text(detail)
                                .scaledFont(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(color.opacity(0.11)))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(color.opacity(0.30), lineWidth: 1))

                    if idx < visual.items.count - 1 {
                        Text("+")
                            .scaledFont(.subheadline, weight: .bold)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: - Shared Item Cards

    private func itemGrid(_ items: [ExplanationVisualItem], prefixCondition: Bool = false) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(items) { item in
                    itemCard(item, prefixCondition: prefixCondition)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                ForEach(items) { item in
                    itemCard(item, prefixCondition: prefixCondition)
                }
            }
        }
    }

    private func itemCard(_ item: ExplanationVisualItem, prefixCondition: Bool) -> some View {
        let color = VisualTonePalette.accent(for: item.tone)
        return VStack(alignment: .leading, spacing: 5) {
            if let badge = item.badge {
                Text(prefixCondition ? "IF: \(badge)" : badge)
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(color)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(color.opacity(0.15)))
            }
            Text(prefixCondition ? "→ \(item.label)" : item.label)
                .scaledFont(.subheadline, weight: .bold)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = item.detail {
                Text(detail)
                    .scaledFont(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let example = item.example {
                HStack(spacing: 6) {
                    Text(example)
                        .scaledFont(.caption, weight: .semibold, design: .monospaced)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if let prompt = item.audioPrompt {
                        speakButton(prompt)
                    }
                }
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(color.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(color.opacity(0.28), lineWidth: 1))
    }

    private func compactItemRow(_ item: ExplanationVisualItem) -> some View {
        let color = VisualTonePalette.accent(for: item.tone)
        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    if let badge = item.badge {
                        Text(badge)
                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(color)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(color.opacity(0.15)))
                    }
                    Text(item.label)
                        .scaledFont(.subheadline, weight: .bold)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let detail = item.detail {
                    Text(detail)
                        .scaledFont(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let example = item.example {
                    Text(example)
                        .scaledFont(.caption, weight: .semibold, design: .monospaced)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            if let prompt = item.audioPrompt {
                speakButton(prompt)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(color.opacity(0.09)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(color.opacity(0.26), lineWidth: 1))
    }

    private func speakButton(_ prompt: String) -> some View {
        Button {
            NativeAudioEngine.shared.playClickSound()
            NativeAudioEngine.shared.speak(prompt, languageId: languageId)
        } label: {
            Image(systemName: "speaker.wave.2.fill")
                .scaledFont(.caption)
                .foregroundStyle(BrandTheme.editorialBlue)
                .padding(6)
                .background(Circle().fill(BrandTheme.editorialBlue.opacity(0.14)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Listen to \(prompt)")
    }
}
