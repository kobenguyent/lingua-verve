import SwiftUI
import LinguaVerveCore

/// Compact 4-skill diamond balance radar (Reading · Listening · Writing · Speaking)
/// rendered with native SwiftUI Canvas, showing current mastery vs. passing threshold.
public struct SkillBalanceRadarView: View {
    public let reading: Int
    public let listening: Int
    public let writing: Int
    public let speaking: Int
    public let passingThreshold: Int

    public init(
        reading: Int,
        listening: Int,
        writing: Int,
        speaking: Int,
        passingThreshold: Int = 60
    ) {
        self.reading = reading
        self.listening = listening
        self.writing = writing
        self.speaking = speaking
        self.passingThreshold = passingThreshold
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 16) {
                radarGraphic
                legendCopy
            }
            VStack(alignment: .leading, spacing: 10) {
                radarGraphic.frame(maxWidth: .infinity)
                legendCopy
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.nestedCornerRadius)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("4-Skill Balance Radar: Reading \(reading) percent, Listening \(listening) percent, Writing \(writing) percent, Speaking \(speaking) percent. Passing threshold \(passingThreshold) percent.")
    }

    private var radarGraphic: some View {
        ZStack {
            Canvas { context, size in
                let cx = size.width / 2
                let cy = size.height / 2
                let maxR = min(size.width, size.height) * 0.36
                let clamp: (Int) -> CGFloat = { CGFloat(max(0, min(100, $0))) / 100.0 }

                // Guide diamonds
                for step in [0.33, 0.66, 1.0] {
                    let r = maxR * CGFloat(step)
                    let diamond = diamondPath(cx: cx, cy: cy, top: r, right: r, bottom: r, left: r)
                    context.stroke(diamond, with: .color(.secondary.opacity(0.28)), lineWidth: 1)
                }

                // Axes
                var axes = Path()
                axes.move(to: CGPoint(x: cx, y: cy - maxR))
                axes.addLine(to: CGPoint(x: cx, y: cy + maxR))
                axes.move(to: CGPoint(x: cx - maxR, y: cy))
                axes.addLine(to: CGPoint(x: cx + maxR, y: cy))
                context.stroke(axes, with: .color(.secondary.opacity(0.28)), lineWidth: 1)

                // Passing threshold dashed diamond
                let passR = clamp(passingThreshold) * maxR
                let passDiamond = diamondPath(cx: cx, cy: cy, top: passR, right: passR, bottom: passR, left: passR)
                context.stroke(
                    passDiamond,
                    with: .color(BrandTheme.emeraldMint.opacity(0.85)),
                    style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])
                )

                // Score polygon
                let rTop = clamp(reading) * maxR
                let rRight = clamp(listening) * maxR
                let rBottom = clamp(writing) * maxR
                let rLeft = clamp(speaking) * maxR
                let scorePath = diamondPath(cx: cx, cy: cy, top: rTop, right: rRight, bottom: rBottom, left: rLeft)
                context.fill(scorePath, with: .color(BrandTheme.editorialBlue.opacity(0.22)))
                context.stroke(scorePath, with: .color(BrandTheme.editorialBlue), lineWidth: 2.2)

                // Vertex dots
                let pts = [
                    CGPoint(x: cx, y: cy - rTop),
                    CGPoint(x: cx + rRight, y: cy),
                    CGPoint(x: cx, y: cy + rBottom),
                    CGPoint(x: cx - rLeft, y: cy),
                ]
                for pt in pts {
                    let dot = Path(ellipseIn: CGRect(x: pt.x - 3.5, y: pt.y - 3.5, width: 7, height: 7))
                    context.fill(dot, with: .color(BrandTheme.editorialBlue))
                }
            }
            .frame(width: 190, height: 150)

            VStack {
                Text("Read \(reading)%")
                    .scaledFont(size: 10, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Write \(writing)%")
                    .scaledFont(size: 10, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 190, height: 150)

            HStack {
                Text("Speak")
                    .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Listen")
                    .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 190, height: 150)
        }
        .frame(width: 190, height: 150)
    }

    private var legendCopy: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("4-Skill Balance Profile")
                .scaledFont(.subheadline, weight: .bold, design: .serif)
            Text("The blue shape maps your balance across Reading, Listening, Writing, and Speaking against the dashed \(passingThreshold)% passing target.")
                .scaledFont(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func diamondPath(cx: CGFloat, cy: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat, left: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: cx, y: cy - top))
        path.addLine(to: CGPoint(x: cx + right, y: cy))
        path.addLine(to: CGPoint(x: cx, y: cy + bottom))
        path.addLine(to: CGPoint(x: cx - left, y: cy))
        path.closeSubpath()
        return path
    }
}
