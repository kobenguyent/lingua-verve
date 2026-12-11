import SwiftUI
import LinguaVerveCore

/// Illustrated Aspect Filmstrip (Wave B): Ongoing Wave (Imparfait / Past Continuous)
/// pierced by a Lightning Flash (Passé Composé / Past Simple) with interactive clause spotlight.
public struct TenseFilmstripView: View {
    public let languageId: String
    @State private var focus: Int = 0 // 0 = both, 1 = wave, 2 = flash

    public init(languageId: String = "french") {
        self.languageId = languageId
    }

    private var isFrench: Bool { languageId == "french" }
    private var waveBadge: String { isFrench ? "Ongoing Scene (Imparfait)" : "Ongoing Wave (Past Cont.)" }
    private var flashBadge: String { isFrench ? "Sudden Event (Passé Composé)" : "Interruption (Past Simple)" }
    private var waveClause: String { isFrench ? "Il pleuvait" : "I was cooking dinner" }
    private var connector: String { isFrench ? "quand" : "when" }
    private var flashClause: String { isFrench ? "je suis sorti." : "the phone rang." }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FlowLayout(spacing: 8, lineSpacing: 6) {
                Button {
                    focus = (focus == 1) ? 0 : 1
                    NativeAudioEngine.shared.speak(waveClause, languageId: isFrench ? "french" : "english")
                } label: {
                    Label(waveBadge, systemImage: "cloud.rain.fill")
                        .scaledFont(.caption, weight: .bold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(BrandTheme.celestialSky.opacity(focus == 2 ? 0.08 : 0.18)))
                        .foregroundStyle(BrandTheme.celestialSky)
                }
                .buttonStyle(.plain)

                Button {
                    focus = (focus == 2) ? 0 : 2
                    NativeAudioEngine.shared.speak(flashClause, languageId: isFrench ? "french" : "english")
                } label: {
                    Label(flashBadge, systemImage: "bolt.fill")
                        .scaledFont(.caption, weight: .bold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(BrandTheme.deepGold.opacity(focus == 1 ? 0.08 : 0.18)))
                        .foregroundStyle(BrandTheme.deepGold)
                }
                .buttonStyle(.plain)
            }

            Canvas { context, size in
                let axisY = size.height * 0.78
                let waveY = size.height * 0.50

                // Axis
                var axis = Path()
                axis.move(to: CGPoint(x: 16, y: axisY))
                axis.addLine(to: CGPoint(x: size.width - 16, y: axisY))
                context.stroke(axis, with: .color(.secondary.opacity(0.32)), lineWidth: 2)

                // NOW line
                let nowX = size.width * 0.86
                var nowLine = Path()
                nowLine.move(to: CGPoint(x: nowX, y: 18))
                nowLine.addLine(to: CGPoint(x: nowX, y: axisY + 10))
                context.stroke(nowLine, with: .color(.secondary.opacity(0.5)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))

                // Continuous Sine Wave (Imparfait / Past Continuous)
                var wavePath = Path()
                let startX = size.width * 0.08
                let endX = size.width * 0.72
                for step in 0...80 {
                    let t = CGFloat(step) / 80.0
                    let x = startX + (endX - startX) * t
                    let y = waveY + sin(t * .pi * 6.0) * 12.0
                    if step == 0 { wavePath.move(to: CGPoint(x: x, y: y)) } else { wavePath.addLine(to: CGPoint(x: x, y: y)) }
                }
                let waveOpacity: Double = focus == 2 ? 0.35 : 0.95
                context.stroke(wavePath, with: .color(BrandTheme.celestialSky.opacity(waveOpacity * 0.28)), style: StrokeStyle(lineWidth: 11, lineCap: .round))
                context.stroke(wavePath, with: .color(BrandTheme.celestialSky.opacity(waveOpacity)), style: StrokeStyle(lineWidth: 4, lineCap: .round))

                // Lightning Flash Interruption
                let bx = size.width * 0.46
                let flashOpacity: Double = focus == 1 ? 0.35 : 1.0
                let ring = Path(ellipseIn: CGRect(x: bx - 20, y: waveY - 20, width: 40, height: 40))
                context.fill(ring, with: .color(BrandTheme.deepGold.opacity(0.16 * flashOpacity)))
                context.stroke(ring, with: .color(BrandTheme.deepGold.opacity(flashOpacity)), lineWidth: 1.6)

                var bolt = Path()
                bolt.move(to: CGPoint(x: bx + 2, y: 16))
                bolt.addLine(to: CGPoint(x: bx - 12, y: waveY - 4))
                bolt.addLine(to: CGPoint(x: bx + 2, y: waveY - 4))
                bolt.addLine(to: CGPoint(x: bx - 9, y: axisY - 4))
                bolt.addLine(to: CGPoint(x: bx + 18, y: waveY - 12))
                bolt.addLine(to: CGPoint(x: bx + 4, y: waveY - 12))
                bolt.closeSubpath()
                context.fill(bolt, with: .color(BrandTheme.deepGold.opacity(flashOpacity)))
            }
            .frame(height: 126)
            .overlay(alignment: .bottomLeading) {
                Text("PAST")
                    .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 14)
                    .padding(.bottom, 4)
            }
            .overlay(alignment: .bottomTrailing) {
                Text("NOW → FUTURE")
                    .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 14)
                    .padding(.bottom, 4)
            }
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.primary.opacity(0.03)))

            HStack {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    Text(waveClause)
                        .scaledFont(.subheadline, weight: .bold, design: .monospaced)
                        .foregroundStyle(BrandTheme.celestialSky)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 7).fill(BrandTheme.celestialSky.opacity(focus == 2 ? 0.06 : 0.16)))
                    Text(connector)
                        .scaledFont(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                    Text(flashClause)
                        .scaledFont(.subheadline, weight: .bold, design: .monospaced)
                        .foregroundStyle(BrandTheme.deepGold)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 7).fill(BrandTheme.deepGold.opacity(focus == 1 ? 0.06 : 0.16)))
                }
                Spacer()
                Button {
                    focus = 0
                    NativeAudioEngine.shared.speak("\(waveClause) \(connector) \(flashClause)", languageId: isFrench ? "french" : "english")
                } label: {
                    Label("Listen", systemImage: "speaker.wave.2.fill")
                        .scaledFont(.caption, weight: .bold)
                }
                .buttonStyle(GoldenGateGlassPillButtonStyle())
            }
        }
    }
}
