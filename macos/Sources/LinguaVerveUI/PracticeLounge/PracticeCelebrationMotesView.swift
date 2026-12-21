import SwiftUI

/// Lightweight luminous floating motes celebration overlay (Canvas + TimelineView).
/// Zero confetti rectangles — calm, warm particles honoring `accessibilityReduceMotion`.
public struct PracticeCelebrationMotesView: View {
    public let triggerToken: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var launchDate: Date? = nil
    @State private var motes: [Mote] = []

    private struct Mote: Identifiable {
        let id: Int
        let startX: CGFloat
        let startY: CGFloat
        let vx: CGFloat
        let vy: CGFloat
        let radius: CGFloat
        let color: Color
        let duration: Double
    }

    public init(triggerToken: Int) {
        self.triggerToken = triggerToken
    }

    public var body: some View {
        Group {
            if !reduceMotion, let launchDate, !motes.isEmpty {
                TimelineView(.animation) { context in
                    let elapsed = context.date.timeIntervalSince(launchDate)
                    Canvas { graphicsContext, size in
                        for mote in motes {
                            let progress = elapsed / mote.duration
                            guard progress >= 0 && progress <= 1 else { continue }
                            let t = CGFloat(elapsed)
                            let x = size.width * mote.startX + mote.vx * t
                            let y = size.height * mote.startY + mote.vy * t + 110 * t * t
                            let fade = (1.0 - progress) * (progress < 0.08 ? progress / 0.08 : 1.0)
                            let rect = CGRect(
                                x: x - mote.radius,
                                y: y - mote.radius,
                                width: mote.radius * 2,
                                height: mote.radius * 2
                            )
                            var local = graphicsContext
                            local.opacity = max(0, min(0.88, fade))
                            local.fill(Path(ellipseIn: rect), with: .color(mote.color))
                        }
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .onChange(of: triggerToken) { _, newValue in
            guard newValue > 0, !reduceMotion else { return }
            spawnMotes(seed: newValue)
        }
    }

    private func spawnMotes(seed: Int) {
        let palette: [Color] = [
            Color(.sRGB, red: 0.38, green: 0.65, blue: 0.98, opacity: 1),
            Color(.sRGB, red: 0.20, green: 0.83, blue: 0.60, opacity: 1),
            Color(.sRGB, red: 0.98, green: 0.75, blue: 0.14, opacity: 1),
            Color(.sRGB, red: 0.75, green: 0.52, blue: 0.99, opacity: 1),
            Color(.sRGB, red: 0.96, green: 0.45, blue: 0.71, opacity: 1)
        ]

        var rng = UInt64(bitPattern: Int64(seed &* 2654435761 &+ 0xCAFE))
        func nextUnit() -> CGFloat {
            rng ^= rng << 13
            rng ^= rng >> 7
            rng ^= rng << 17
            return CGFloat(rng % 10_000) / 10_000.0
        }

        motes = (0..<36).map { idx in
            let angle = (nextUnit() * .pi * 1.1) - (.pi * 1.05)
            let speed = 135 + nextUnit() * 195
            return Mote(
                id: idx,
                startX: 0.26 + nextUnit() * 0.48,
                startY: 0.38,
                vx: cos(angle) * speed,
                vy: sin(angle) * speed - 40,
                radius: 2.8 + nextUnit() * 4.2,
                color: palette[idx % palette.count],
                duration: 1.55 + Double(nextUnit()) * 0.65
            )
        }
        launchDate = Date()

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_350_000_000)
            if let current = launchDate, Date().timeIntervalSince(current) >= 2.25 {
                motes = []
                launchDate = nil
            }
        }
    }
}
