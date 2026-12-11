import SwiftUI
import LinguaVerveCore

/// Architectural 2D Memory Palace Room (Issue #6 — Magnetic Memory Method).
/// Maps up to 6 clockwise stations with consistent Gender Anchors, Forward/Backward Palace Walk,
/// and tap-to-reveal spatial recall.
public struct MemoryPalaceRoomView: View {
    public enum WalkMode: String, CaseIterable, Identifiable {
        case explore = "Explore"
        case forward = "Walk 1→6"
        case backward = "Walk 6→1"
        public var id: String { rawValue }
    }

    public let deck: MemoryPalaceDeck
    @State private var mode: WalkMode = .explore
    @State private var activeIndex: Int = 0
    @State private var revealed: Bool = true
    @State private var strengths: [Int: Int] = [:]

    public init(deck: MemoryPalaceDeck) {
        self.deck = deck
    }

    private func genderColor(_ anchor: GenderAnchor) -> Color {
        switch anchor {
        case .masculine: return BrandTheme.celestialSky
        case .feminine: return .pink
        case .neuter: return BrandTheme.emeraldMint
        case .none: return .secondary
        }
    }

    public var body: some View {
        if deck.stations.isEmpty {
            EmptyView()
        } else {
            let safeIdx = min(activeIndex, deck.stations.count - 1)
            let active = deck.stations[safeIdx]
            let lockedCount = deck.stations.filter { (strengths[$0.index] ?? 0) >= 2 }.count

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("MEMORY PALACE · METHOD OF LOCI", systemImage: "map.fill")
                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(BrandTheme.editorialBlue)
                        Text(deck.title)
                            .scaledFont(.headline, weight: .bold, design: .serif)
                    }
                    Spacer()
                }

                FlowLayout(spacing: 8, lineSpacing: 6) {
                    ForEach(WalkMode.allCases) { item in
                        Button {
                            NativeAudioEngine.shared.playClickSound()
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                                mode = item
                                switch item {
                                case .explore:
                                    revealed = true
                                case .forward:
                                    activeIndex = 0
                                    revealed = false
                                case .backward:
                                    activeIndex = max(0, deck.stations.count - 1)
                                    revealed = false
                                }
                            }
                        } label: {
                            Text(item.rawValue)
                                .scaledFont(.caption, weight: .bold)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(mode == item ? BrandTheme.editorialBlue : Color.primary.opacity(0.06)))
                                .foregroundStyle(mode == item ? Color.white : Color.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) {
                        floorplanCard(active: active, safeIdx: safeIdx, lockedCount: lockedCount)
                            .frame(maxWidth: .infinity)
                        stationDetailCard(active: active, safeIdx: safeIdx)
                            .frame(maxWidth: .infinity)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        floorplanCard(active: active, safeIdx: safeIdx, lockedCount: lockedCount)
                        stationDetailCard(active: active, safeIdx: safeIdx)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
        }
    }

    private func floorplanCard(active: MemoryPalaceStation, safeIdx: Int, lockedCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height

                ZStack {
                    Canvas { context, size in
                        // Room perimeter
                        let roomRect = CGRect(x: 12, y: 12, width: size.width - 24, height: size.height - 24)
                        let roomPath = Path(roundedRect: roomRect, cornerRadius: 16)
                        context.fill(roomPath, with: .color(Color.primary.opacity(0.03)))
                        context.stroke(roomPath, with: .color(.secondary.opacity(0.35)), lineWidth: 2)

                        // Center dining table silhouette
                        let tableRect = CGRect(x: size.width * 0.36, y: size.height * 0.40, width: size.width * 0.28, height: size.height * 0.20)
                        context.fill(Path(roundedRect: tableRect, cornerRadius: 8), with: .color(Color.primary.opacity(0.06)))
                        context.stroke(Path(roundedRect: tableRect, cornerRadius: 8), with: .color(.secondary.opacity(0.28)), lineWidth: 1.2)

                        // Top kitchen counter & window accent
                        context.fill(Path(roundedRect: CGRect(x: size.width * 0.34, y: 16, width: size.width * 0.32, height: 14), cornerRadius: 4), with: .color(Color.primary.opacity(0.07)))
                        context.fill(Path(roundedRect: CGRect(x: size.width * 0.72, y: 10, width: size.width * 0.18, height: 5), cornerRadius: 2), with: .color(BrandTheme.celestialSky.opacity(0.8)))

                        // Clockwise non-crossing dashed walk path
                        var path = Path()
                        for (i, st) in deck.stations.enumerated() {
                            let pt = CGPoint(x: size.width * st.xPercent, y: size.height * st.yPercent)
                            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                        }
                        context.stroke(path, with: .color(BrandTheme.celestialSky.opacity(0.55)), style: StrokeStyle(lineWidth: 2.2, dash: [6, 5]))
                    }

                    // Active Walking Beacon
                    Circle()
                        .fill(BrandTheme.celestialSky.opacity(0.20))
                        .overlay(Circle().strokeBorder(BrandTheme.celestialSky, lineWidth: 2))
                        .frame(width: 50, height: 50)
                        .position(x: w * active.xPercent, y: h * active.yPercent)
                        .animation(.spring(response: 0.42, dampingFraction: 0.8), value: active.index)

                    // Interactive Station Pins
                    ForEach(Array(deck.stations.enumerated()), id: \.element.id) { idx, st in
                        let col = genderColor(st.genderAnchor)
                        let locked = (strengths[st.index] ?? 0) >= 2
                        let isSel = idx == safeIdx
                        Button {
                            NativeAudioEngine.shared.playClickSound()
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                                activeIndex = idx
                                revealed = (mode == .explore)
                            }
                        } label: {
                            VStack(spacing: 3) {
                                ZStack(alignment: .topTrailing) {
                                    Circle()
                                        .fill(locked ? BrandTheme.emeraldMint : Color.primary.opacity(0.08))
                                        .overlay(Circle().strokeBorder(col, lineWidth: isSel ? 3 : 2))
                                        .frame(width: 34, height: 34)
                                        .overlay {
                                            Image(systemName: locked ? "checkmark" : st.iconName)
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundStyle(locked ? Color.white : Color.primary)
                                        }

                                    Text("\(st.index)")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.white)
                                        .frame(width: 15, height: 15)
                                        .background(Circle().fill(col))
                                        .offset(x: 4, y: -4)
                                }

                                Text(st.displayLocus.components(separatedBy: ". ").last ?? st.displayLocus)
                                    .scaledFont(size: 10, weight: isSel ? .bold : .medium)
                                    .foregroundStyle(isSel ? .primary : .secondary)
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                        .position(x: w * st.xPercent, y: h * st.yPercent)
                    }
                }
            }
            .frame(height: 230)

            HStack {
                Text("Blue = Masc · Rose = Fem · Emerald = Neut")
                    .scaledFont(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(lockedCount)/\(deck.stations.count) Locked")
                    .scaledFont(.caption2, weight: .bold, design: .monospaced)
                    .foregroundStyle(BrandTheme.emeraldMint)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.03)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
    }

    private func stationDetailCard(active: MemoryPalaceStation, safeIdx: Int) -> some View {
        let col = genderColor(active.genderAnchor)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Station \(active.displayLocus)")
                    .scaledFont(.caption, weight: .bold, design: .monospaced)
                    .foregroundStyle(BrandTheme.editorialBlue)
                Spacer()
                Text(active.genderAnchor.badge(languageId: deck.languageId))
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(col.opacity(0.15)))
                    .foregroundStyle(col)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("VIVID SCENE · Keyword: \(active.acousticKeyword)")
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(BrandTheme.deepGold)
                Text(active.mnemonicScene)
                    .scaledFont(.footnote)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(BrandTheme.champagneGold.opacity(0.12)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(BrandTheme.deepGold.opacity(0.28), lineWidth: 1))

            if revealed {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(active.term)
                                .scaledFont(.title3, weight: .bold, design: .monospaced)
                            HStack(spacing: 6) {
                                Label(active.translation, systemImage: "checkmark.circle.fill")
                                    .scaledFont(.subheadline, weight: .semibold)
                                    .foregroundStyle(BrandTheme.emeraldMint)
                                if let trap = active.trapNote {
                                    Text("(\(trap))")
                                        .scaledFont(.caption)
                                        .foregroundStyle(.red)
                                }
                            }
                        }
                        Spacer()
                        Button {
                            NativeAudioEngine.shared.playClickSound()
                            NativeAudioEngine.shared.speak(active.term, languageId: deck.languageId)
                        } label: {
                            Label("Hear", systemImage: "speaker.wave.2.fill")
                        }
                        .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: true, accent: BrandTheme.editorialBlue))
                    }

                    if mode != .explore {
                        HStack(spacing: 8) {
                            Button {
                                gradeStation(index: active.index, score: 1, safeIdx: safeIdx)
                            } label: {
                                Text("Forgot")
                                    .scaledFont(.caption, weight: .bold)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.red.opacity(0.14)))
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)

                            Button {
                                gradeStation(index: active.index, score: 2, safeIdx: safeIdx)
                            } label: {
                                Text("Locked In ✓")
                                    .scaledFont(.caption, weight: .bold)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(BrandTheme.emeraldMint.opacity(0.16)))
                                    .foregroundStyle(BrandTheme.emeraldMint)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .goldenGateSurface(cornerRadius: 10)
            } else {
                Button {
                    NativeAudioEngine.shared.playClickSound()
                    withAnimation { revealed = true }
                } label: {
                    Text("Recall Aloud, then Tap to Reveal")
                        .scaledFont(.subheadline, weight: .bold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(GoldenGatePrimaryButtonStyle(accent: BrandTheme.editorialBlue))
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.03)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
    }

    private func gradeStation(index: Int, score: Int, safeIdx: Int) {
        NativeAudioEngine.shared.playClickSound()
        strengths[index] = score
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            if mode == .forward && safeIdx < deck.stations.count - 1 {
                activeIndex = safeIdx + 1
                revealed = false
            } else if mode == .backward && safeIdx > 0 {
                activeIndex = safeIdx - 1
                revealed = false
            }
        }
    }
}
