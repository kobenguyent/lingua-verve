import SwiftUI
import LinguaVerveCore

/// Interactive German V2 Crown & Subordinate Verb-Kicker Syntax Machine (Golden Gate Editorial).
/// Features 60fps flowing syntactic arcs, exact slot-aligned badges, and spring tile choreography.
public struct InteractiveSyntaxMachineView: View {
    public enum SyntaxMode: String, CaseIterable, Identifiable {
        case normal = "1. Normal: Ich …"
        case heute = "2. Time First: Heute …"
        case weil = "3. Kicker: …, weil …"
        public var id: String { rawValue }
    }

    @State private var mode: SyntaxMode
    @State private var lockPulse: Bool = false
    @Namespace private var tileNamespace

    public init(initialMode: SyntaxMode = .normal) {
        _mode = State(initialValue: initialMode)
    }

    private struct WordSlot: Identifiable {
        let id: String
        let word: String
        let role: String
        let color: Color
        let slotLabel: String
    }

    private var slots: [WordSlot] {
        switch mode {
        case .normal:
            return [
                WordSlot(id: "ich", word: "Ich", role: "Subject", color: BrandTheme.celestialSky, slotLabel: "Slot 1"),
                WordSlot(id: "muss", word: "muss", role: "Conjugated Verb", color: BrandTheme.deepGold, slotLabel: "Slot 2 (V2)"),
                WordSlot(id: "heute", word: "heute Deutsch", role: "Time / Object", color: .indigo, slotLabel: "Midfield"),
                WordSlot(id: "lernen", word: "lernen.", role: "End Verb", color: BrandTheme.emeraldMint, slotLabel: "End"),
            ]
        case .heute:
            return [
                WordSlot(id: "heute", word: "Heute", role: "Time / Object", color: .indigo, slotLabel: "Slot 1"),
                WordSlot(id: "muss", word: "muss", role: "Conjugated Verb", color: BrandTheme.deepGold, slotLabel: "Slot 2 (V2)"),
                WordSlot(id: "ich", word: "ich Deutsch", role: "Subject", color: BrandTheme.celestialSky, slotLabel: "Midfield"),
                WordSlot(id: "lernen", word: "lernen.", role: "End Verb", color: BrandTheme.emeraldMint, slotLabel: "End"),
            ]
        case .weil:
            return [
                WordSlot(id: "weil", word: "…, weil", role: "Verb-Kicker", color: .pink, slotLabel: "Slot 0"),
                WordSlot(id: "ich", word: "ich heute", role: "Subject", color: BrandTheme.celestialSky, slotLabel: "Midfield"),
                WordSlot(id: "heute", word: "Deutsch lernen", role: "Object + Inf.", color: .indigo, slotLabel: "Rest"),
                WordSlot(id: "muss", word: "muss.", role: "Kicked Verb", color: BrandTheme.deepGold, slotLabel: "END"),
            ]
        }
    }

    private var spokenSentence: String {
        switch mode {
        case .normal: return "Ich muss heute Deutsch lernen."
        case .heute: return "Heute muss ich Deutsch lernen."
        case .weil: return "Ich bleibe hier, weil ich heute Deutsch lernen muss."
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(SyntaxMode.allCases) { item in
                    Button {
                        NativeAudioEngine.shared.playClickSound()
                        withAnimation(.spring(response: 0.44, dampingFraction: 0.78)) {
                            mode = item
                            lockPulse = true
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                            withAnimation(.easeOut(duration: 0.25)) {
                                lockPulse = false
                            }
                        }
                    } label: {
                        Text(item.rawValue)
                            .scaledFont(.caption, weight: .semibold)
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: mode == item, accent: BrandTheme.editorialBlue))
                }

                Button {
                    NativeAudioEngine.shared.playClickSound()
                    NativeAudioEngine.shared.speak(spokenSentence, languageId: "german")
                } label: {
                    Label("Listen", systemImage: "speaker.wave.2.fill")
                        .scaledFont(.caption, weight: .semibold)
                }
                .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: false, accent: BrandTheme.editorialBlue))
            }

            VStack(spacing: 8) {
                // Exact Slot-Aligned 60fps Flowing Syntactic Arch
                GeometryReader { geo in
                    let w = geo.size.width
                    let colW = w / 4.0
                    let c0 = colW * 0.5
                    let c1 = colW * 1.5
                    let c3 = colW * 3.5

                    ZStack {
                        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                            let phase = CGFloat((timeline.date.timeIntervalSinceReferenceDate * 34.0).truncatingRemainder(dividingBy: 24.0))

                            Canvas { context, size in
                                let bottomY = size.height - 5

                                if mode == .weil {
                                    var kickPath = Path()
                                    kickPath.move(to: CGPoint(x: c0, y: bottomY))
                                    kickPath.addQuadCurve(
                                        to: CGPoint(x: c3, y: bottomY),
                                        control: CGPoint(x: size.width * 0.5, y: 10)
                                    )
                                    context.stroke(
                                        kickPath,
                                        with: .color(.pink.opacity(0.22)),
                                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                                    )
                                    context.stroke(
                                        kickPath,
                                        with: .color(.pink),
                                        style: StrokeStyle(lineWidth: 2.8, lineCap: .round, dash: [8, 5], dashPhase: -phase)
                                    )
                                    context.fill(Path(ellipseIn: CGRect(x: c0 - 4, y: bottomY - 4, width: 8, height: 8)), with: .color(.pink))
                                    context.fill(Path(ellipseIn: CGRect(x: c3 - 4.5, y: bottomY - 4.5, width: 9, height: 9)), with: .color(BrandTheme.deepGold))
                                } else {
                                    // Vertical drop line centered dead-on Slot 2
                                    var v2Pin = Path()
                                    v2Pin.move(to: CGPoint(x: c1, y: 24))
                                    v2Pin.addLine(to: CGPoint(x: c1, y: bottomY))
                                    context.stroke(
                                        v2Pin,
                                        with: .color(BrandTheme.deepGold.opacity(0.85)),
                                        style: StrokeStyle(lineWidth: 2, dash: [3, 3])
                                    )

                                    // Smooth flowing Satzklammer arch from Slot 2 center to Slot 4 center
                                    var arch = Path()
                                    arch.move(to: CGPoint(x: c1, y: bottomY))
                                    arch.addQuadCurve(
                                        to: CGPoint(x: c3, y: bottomY),
                                        control: CGPoint(x: (c1 + c3) * 0.5, y: 14)
                                    )
                                    context.stroke(
                                        arch,
                                        with: .linearGradient(
                                            Gradient(colors: [BrandTheme.deepGold.opacity(0.18), BrandTheme.emeraldMint.opacity(0.18)]),
                                            startPoint: CGPoint(x: c1, y: 0),
                                            endPoint: CGPoint(x: c3, y: 0)
                                        ),
                                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                                    )
                                    context.stroke(
                                        arch,
                                        with: .linearGradient(
                                            Gradient(colors: [BrandTheme.deepGold, BrandTheme.emeraldMint]),
                                            startPoint: CGPoint(x: c1, y: 0),
                                            endPoint: CGPoint(x: c3, y: 0)
                                        ),
                                        style: StrokeStyle(lineWidth: 2.8, lineCap: .round, dash: [8, 6], dashPhase: -phase)
                                    )

                                    context.fill(Path(ellipseIn: CGRect(x: c1 - 4, y: bottomY - 4, width: 8, height: 8)), with: .color(BrandTheme.deepGold))
                                    context.fill(Path(ellipseIn: CGRect(x: c3 - 4, y: bottomY - 4, width: 8, height: 8)), with: .color(BrandTheme.emeraldMint))
                                }
                            }
                        }

                        if mode == .weil {
                            Label("WEIL KICKS VERB TO END", systemImage: "bolt.fill")
                                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                                .foregroundStyle(.pink)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.pink.opacity(0.16)))
                                .overlay(Capsule().strokeBorder(Color.pink.opacity(0.45), lineWidth: 1))
                                .position(x: w * 0.5, y: 14)
                        } else {
                            Label("V2 LOCKED", systemImage: "crown.fill")
                                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                                .foregroundStyle(BrandTheme.deepGold)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(BrandTheme.deepGold.opacity(0.18)))
                                .overlay(Capsule().strokeBorder(BrandTheme.deepGold.opacity(0.45), lineWidth: 1))
                                .scaleEffect(lockPulse ? 1.09 : 1.0)
                                .position(x: c1, y: 14)

                            Text("Verb Bracket")
                                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                                .foregroundStyle(BrandTheme.emeraldMint)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(BrandTheme.emeraldMint.opacity(0.16)))
                                .overlay(Capsule().strokeBorder(BrandTheme.emeraldMint.opacity(0.40), lineWidth: 1))
                                .position(x: (c1 + c3) * 0.5, y: 14)
                        }
                    }
                }
                .frame(height: 58)

                // Animated 4-Slot Track
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        ForEach(slots) { slot in
                            slotCard(slot)
                        }
                    }
                    VStack(spacing: 8) {
                        ForEach(slots) { slot in
                            slotCard(slot)
                        }
                    }
                }
            }
            .padding(14)
            .goldenGateSurface(cornerRadius: GoldenGateMetrics.nestedCornerRadius)
        }
    }

    private func slotCard(_ slot: WordSlot) -> some View {
        let isKingVerb = slot.id == "muss"
        return VStack(spacing: 6) {
            VStack(spacing: 3) {
                Text(slot.word)
                    .scaledFont(.subheadline, weight: .bold)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(slot.role)
                    .scaledFont(size: 10, weight: .bold, design: .monospaced)
                    .foregroundStyle(slot.color)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(slot.color.opacity(isKingVerb ? 0.18 : 0.12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(slot.color.opacity(isKingVerb ? 0.72 : 0.42), lineWidth: isKingVerb ? 2 : 1.2)
            )
            .shadow(color: isKingVerb ? slot.color.opacity(lockPulse ? 0.35 : 0.14) : .clear, radius: lockPulse ? 10 : 4)
            .scaleEffect(isKingVerb && lockPulse ? 1.03 : 1.0)
            .matchedGeometryEffect(id: slot.id, in: tileNamespace)

            Text(slot.slotLabel)
                .scaledFont(size: 10, weight: .semibold, design: .monospaced)
                .foregroundStyle(isKingVerb && mode != .weil ? BrandTheme.deepGold : .secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
