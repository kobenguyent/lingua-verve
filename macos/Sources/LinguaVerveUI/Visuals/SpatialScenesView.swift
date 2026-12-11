import SwiftUI
import LinguaVerveCore

// MARK: - 1. German Two-Way Prepositions Animated Doorway Scene (Wohin? vs Wo?)

public struct TwoWayDoorwaySceneView: View {
    @State private var isMotion: Bool = true

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FlowLayout(spacing: 8, lineSpacing: 8) {
                Button {
                    NativeAudioEngine.shared.playClickSound()
                    withAnimation(.spring(response: 0.48, dampingFraction: 0.78)) {
                        isMotion = true
                    }
                } label: {
                    Label("Wohin? (Motion) → Akkusativ", systemImage: "figure.walk")
                        .scaledFont(.caption, weight: .bold)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(isMotion ? Color.orange : Color.primary.opacity(0.06)))
                        .foregroundStyle(isMotion ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)

                Button {
                    NativeAudioEngine.shared.playClickSound()
                    withAnimation(.spring(response: 0.48, dampingFraction: 0.78)) {
                        isMotion = false
                    }
                } label: {
                    Label("Wo? (Static) → Dativ", systemImage: "mappin.and.ellipse")
                        .scaledFont(.caption, weight: .bold)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(!isMotion ? Color.teal : Color.primary.opacity(0.06)))
                        .foregroundStyle(!isMotion ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)
            }

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let gateX = w * 0.41
                let personX = isMotion ? w * 0.17 : w * 0.63

                ZStack {
                    Canvas { context, size in
                        // Ground line
                        var ground = Path()
                        ground.move(to: CGPoint(x: 16, y: size.height * 0.78))
                        ground.addLine(to: CGPoint(x: size.width - 16, y: size.height * 0.78))
                        context.stroke(ground, with: .color(.secondary.opacity(0.22)), lineWidth: 1.5)

                        // Park boundary container
                        let parkRect = CGRect(
                            x: gateX,
                            y: 12,
                            width: max(40, size.width - gateX - 14),
                            height: size.height - 24
                        )
                        let parkPath = Path(roundedRect: parkRect, cornerRadius: 18)
                        context.fill(parkPath, with: .color(BrandTheme.emeraldMint.opacity(0.11)))
                        context.stroke(parkPath, with: .color(BrandTheme.emeraldMint), lineWidth: 2)

                        // Park archway gate pillar
                        let gateRect = CGRect(x: gateX - 6, y: size.height * 0.30, width: 12, height: size.height * 0.48)
                        context.fill(Path(roundedRect: gateRect, cornerRadius: 4), with: .color(BrandTheme.emeraldMint.opacity(0.28)))
                        context.stroke(Path(roundedRect: gateRect, cornerRadius: 4), with: .color(BrandTheme.emeraldMint), lineWidth: 1.8)

                        // Stylized tree on right
                        let treeX = size.width * 0.87
                        let trunk = Path(roundedRect: CGRect(x: treeX - 3, y: size.height * 0.54, width: 6, height: size.height * 0.24), cornerRadius: 2)
                        context.fill(trunk, with: .color(BrandTheme.emeraldMint.opacity(0.75)))
                        let crown = Path(ellipseIn: CGRect(x: treeX - 18, y: size.height * 0.34, width: 36, height: 36))
                        context.fill(crown, with: .color(BrandTheme.emeraldMint.opacity(0.32)))
                        context.stroke(crown, with: .color(BrandTheme.emeraldMint), lineWidth: 1.5)

                        if isMotion {
                            // Motion arrow crossing threshold
                            var arrow = Path()
                            arrow.move(to: CGPoint(x: size.width * 0.23, y: size.height * 0.54))
                            arrow.addLine(to: CGPoint(x: size.width * 0.56, y: size.height * 0.54))
                            context.stroke(
                                arrow,
                                with: .color(.orange),
                                style: StrokeStyle(lineWidth: 4.5, lineCap: .round, dash: [8, 5])
                            )
                            var head = Path()
                            let tipX = size.width * 0.59
                            let midY = size.height * 0.54
                            head.move(to: CGPoint(x: tipX, y: midY))
                            head.addLine(to: CGPoint(x: tipX - 14, y: midY - 9))
                            head.addLine(to: CGPoint(x: tipX - 14, y: midY + 9))
                            head.closeSubpath()
                            context.fill(head, with: .color(.orange))
                        } else {
                            // Static location halo
                            let halo = Path(ellipseIn: CGRect(x: size.width * 0.63 - 34, y: size.height * 0.52 - 34, width: 68, height: 68))
                            context.fill(halo, with: .color(Color.teal.opacity(0.14)))
                            context.stroke(halo, with: .color(.teal), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                        }
                    }

                    // Illustrated Backpacker Character (smoothly glides across gate!)
                    VStack(spacing: 2) {
                        Image(systemName: isMotion ? "figure.walk.motion" : "figure.stand")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundStyle(BrandTheme.celestialSky)
                    }
                    .position(x: personX, y: h * 0.54)

                    // Clean non-overlapping labels
                    Text("DER PARK")
                        .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                        .foregroundStyle(BrandTheme.emeraldMint)
                        .position(x: gateX + (w - gateX) * 0.46, y: 26)

                    Text(isMotion ? "CROSSES BORDER" : "STAYS INSIDE")
                        .scaledFont(size: 10, weight: .bold, design: .monospaced)
                        .foregroundStyle(isMotion ? Color.orange : Color.teal)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill((isMotion ? Color.orange : Color.teal).opacity(0.16)))
                        .position(x: isMotion ? w * 0.36 : w * 0.63, y: isMotion ? h * 0.28 : h * 0.85)
                }
            }
            .frame(height: 175)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.03)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))

            HStack {
                Text(isMotion ? "Ich gehe in den Park." : "Ich bin im (in dem) Park.")
                    .scaledFont(.subheadline, weight: .bold, design: .monospaced)
                    .foregroundStyle(isMotion ? Color.orange : Color.teal)
                Spacer()
                Button {
                    NativeAudioEngine.shared.playClickSound()
                    NativeAudioEngine.shared.speak(
                        isMotion ? "Ich gehe in den Park." : "Ich bin im Park.",
                        languageId: "german"
                    )
                } label: {
                    Label("Listen", systemImage: "speaker.wave.2.fill")
                        .scaledFont(.caption, weight: .bold)
                }
                .buttonStyle(GoldenGateGlassPillButtonStyle())
            }
        }
    }
}

// MARK: - 2. English 3D AT · ON · IN Spatial Schema Scene

public struct EnglishAtOnIn3DSceneView: View {
    public init() {}

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                atCard
                onCard
                inCard
            }
            VStack(spacing: 10) {
                atCard
                onCard
                inCard
            }
        }
    }

    private var atCard: some View {
        schemaCard(title: "AT · Pinpoint", subtitle: "at 5 PM · at the station", accent: .teal) {
            Canvas { context, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let ring = Path(ellipseIn: CGRect(x: c.x - 24, y: c.y - 24, width: 48, height: 48))
                context.stroke(ring, with: .color(.teal.opacity(0.6)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                var cross = Path()
                cross.move(to: CGPoint(x: c.x - 30, y: c.y)); cross.addLine(to: CGPoint(x: c.x + 30, y: c.y))
                cross.move(to: CGPoint(x: c.x, y: c.y - 30)); cross.addLine(to: CGPoint(x: c.x, y: c.y + 30))
                context.stroke(cross, with: .color(.teal.opacity(0.35)), lineWidth: 1.2)
                context.fill(Path(ellipseIn: CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14)), with: .color(.teal))
            }
        }
    }

    private var onCard: some View {
        schemaCard(title: "ON · Surface", subtitle: "on the table · on Monday", accent: BrandTheme.celestialSky) {
            Canvas { context, size in
                let cx = size.width / 2
                let cy = size.height * 0.62
                var slab = Path()
                slab.move(to: CGPoint(x: cx - 36, y: cy))
                slab.addLine(to: CGPoint(x: cx, y: cy - 16))
                slab.addLine(to: CGPoint(x: cx + 36, y: cy))
                slab.addLine(to: CGPoint(x: cx, y: cy + 16))
                slab.closeSubpath()
                context.fill(slab, with: .color(BrandTheme.celestialSky.opacity(0.22)))
                context.stroke(slab, with: .color(BrandTheme.celestialSky), lineWidth: 1.8)
                context.fill(Path(ellipseIn: CGRect(x: cx - 10, y: cy - 24, width: 20, height: 20)), with: .color(BrandTheme.celestialSky))
            }
        }
    }

    private var inCard: some View {
        schemaCard(title: "IN · Enclosed 3D", subtitle: "in the box · in Berlin", accent: .indigo) {
            Canvas { context, size in
                let cx = size.width / 2
                let cy = size.height / 2
                var hex = Path()
                hex.move(to: CGPoint(x: cx - 24, y: cy - 14))
                hex.addLine(to: CGPoint(x: cx, y: cy - 26))
                hex.addLine(to: CGPoint(x: cx + 24, y: cy - 14))
                hex.addLine(to: CGPoint(x: cx + 24, y: cy + 16))
                hex.addLine(to: CGPoint(x: cx, y: cy + 28))
                hex.addLine(to: CGPoint(x: cx - 24, y: cy + 16))
                hex.closeSubpath()
                context.fill(hex, with: .color(Color.indigo.opacity(0.15)))
                context.stroke(hex, with: .color(.indigo), lineWidth: 1.8)
                context.fill(Path(ellipseIn: CGRect(x: cx - 9, y: cy - 6, width: 18, height: 18)), with: .color(.orange))
                var inner = Path()
                inner.move(to: CGPoint(x: cx - 24, y: cy - 14))
                inner.addLine(to: CGPoint(x: cx, y: cy - 2))
                inner.addLine(to: CGPoint(x: cx + 24, y: cy - 14))
                inner.move(to: CGPoint(x: cx, y: cy - 2))
                inner.addLine(to: CGPoint(x: cx, y: cy + 28))
                context.stroke(inner, with: .color(.indigo.opacity(0.8)), lineWidth: 1.5)
            }
        }
    }

    private func schemaCard<Graphic: View>(title: String, subtitle: String, accent: Color, @ViewBuilder graphic: () -> Graphic) -> some View {
        VStack(spacing: 6) {
            graphic()
                .frame(height: 76)
            Text(title)
                .scaledFont(.caption, weight: .bold)
                .foregroundStyle(accent)
            Text(subtitle)
                .scaledFont(.caption2, design: .monospaced)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(accent.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(accent.opacity(0.28), lineWidth: 1))
    }
}

// MARK: - 3. Japanese Two-Person Spatial Scene (こ・そ・あ & あげる・くれる)

public struct JapaneseTwoPersonSceneView: View {
    public let isGiving: Bool

    public init(isGiving: Bool) {
        self.isGiving = isGiving
    }

    public var body: some View {
        Canvas { context, size in
            let y = size.height * 0.52
            let x1 = size.width * 0.20
            let x2 = size.width * 0.58

            // Speaker zone
            let z1 = Path(ellipseIn: CGRect(x: x1 - 36, y: y - 36, width: 72, height: 72))
            context.fill(z1, with: .color(BrandTheme.emeraldMint.opacity(0.14)))
            context.stroke(z1, with: .color(BrandTheme.emeraldMint), style: StrokeStyle(lineWidth: 1.8, dash: [5, 4]))
            context.fill(Path(ellipseIn: CGRect(x: x1 - 11, y: y - 16, width: 22, height: 22)), with: .color(BrandTheme.emeraldMint))

            // Listener zone
            let z2 = Path(ellipseIn: CGRect(x: x2 - 36, y: y - 36, width: 72, height: 72))
            context.fill(z2, with: .color(BrandTheme.celestialSky.opacity(0.14)))
            context.stroke(z2, with: .color(BrandTheme.celestialSky), style: StrokeStyle(lineWidth: 1.8, dash: [5, 4]))
            context.fill(Path(ellipseIn: CGRect(x: x2 - 11, y: y - 16, width: 22, height: 22)), with: .color(BrandTheme.celestialSky))

            if isGiving {
                var outArc = Path()
                outArc.move(to: CGPoint(x: x1 + 36, y: y - 16))
                outArc.addQuadCurve(to: CGPoint(x: x2 - 36, y: y - 16), control: CGPoint(x: (x1 + x2) / 2, y: 12))
                context.stroke(outArc, with: .color(BrandTheme.celestialSky), lineWidth: 2.5)

                var inArc = Path()
                inArc.move(to: CGPoint(x: x2 - 36, y: y + 16))
                inArc.addQuadCurve(to: CGPoint(x: x1 + 36, y: y + 16), control: CGPoint(x: (x1 + x2) / 2, y: size.height - 12))
                context.stroke(inArc, with: .color(BrandTheme.emeraldMint), lineWidth: 2.5)
            } else {
                let x3 = size.width * 0.86
                let z3 = Path(ellipseIn: CGRect(x: x3 - 26, y: y - 26, width: 52, height: 52))
                context.fill(z3, with: .color(BrandTheme.deepGold.opacity(0.16)))
                context.stroke(z3, with: .color(BrandTheme.deepGold), lineWidth: 1.8)
            }
        }
        .frame(height: 118)
        .overlay(alignment: .bottom) {
            HStack {
                Text(isGiving ? "ME · あげる →" : "こ · Near Me")
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(BrandTheme.emeraldMint)
                Spacer()
                Text(isGiving ? "← くれる · OTHER" : "そ · Near You")
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(BrandTheme.celestialSky)
                if !isGiving {
                    Spacer()
                    Text("あ · Far")
                        .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                        .foregroundStyle(BrandTheme.deepGold)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.primary.opacity(0.03)))
    }
}
