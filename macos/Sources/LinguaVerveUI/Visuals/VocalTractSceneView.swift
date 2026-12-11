import SwiftUI
import LinguaVerveCore

/// 60fps Living Dual-View Anatomical Vocal-Tract Simulator (Golden Gate Editorial).
/// Renders a centered, sculpted sagittal head profile, blinking eye, animated tongue/velum/lips,
/// Cupid's-bow Front Lip Mirror inset, comet-tail laminar/turbulent airflow, radiating sound waves,
/// non-overlapping anatomical callouts, live acoustic oscilloscope, and frame scrubber.
public struct VocalTractSceneView: View {
    public enum PhonemePreset: String, CaseIterable, Identifiable {
        case thVoiceless = "EN /θ/ think"
        case thVoiced = "EN /ð/ this"
        case deUe = "DE Ü [y] über"
        case frNasal = "FR [ɑ̃] sans"

        public var id: String { rawValue }

        var title: String {
            switch self {
            case .thVoiceless: return "EN /θ/ Voiceless TH — Air Only"
            case .thVoiced: return "EN /ð/ Voiced TH — Tongue + Throat Vibration"
            case .deUe: return "DE Ü [y] — Rounded 'OO' Lips + High Front 'EE' Tongue"
            case .frNasal: return "FR [ɑ̃] Nasal Vowel — Soft Palate Drops Open"
            }
        }

        var cue: String {
            switch self {
            case .thVoiceless: return "Slide the tongue tip lightly between your incisors and exhale steady air while your throat stays quiet."
            case .thVoiced: return "Hold the exact same tongue spot between your teeth and engage vocal-fold vibration."
            case .deUe: return "Arch the front tongue high toward the hard palate while protruding your lips into a tight whistle ring."
            case .frNasal: return "Lower the soft palate (velum) so warm air resonates simultaneously through both nose and mouth."
            }
        }

        var words: String {
            switch self {
            case .thVoiceless: return "think · three · bath"
            case .thVoiced: return "this · that · brother"
            case .deUe: return "über · Küche · grün"
            case .frNasal: return "sans · bon · vin"
            }
        }

        var languageId: String {
            switch self {
            case .thVoiceless, .thVoiced: return "english"
            case .deUe: return "german"
            case .frNasal: return "french"
            }
        }

        var tipX: CGFloat {
            switch self {
            case .thVoiceless, .thVoiced: return 82
            case .deUe: return 108
            case .frNasal: return 112
            }
        }
        var tipY: CGFloat {
            switch self {
            case .thVoiceless, .thVoiced: return 147
            case .deUe: return 158
            case .frNasal: return 168
            }
        }
        var archX: CGFloat {
            switch self {
            case .thVoiceless, .thVoiced: return 146
            case .deUe: return 132
            case .frNasal: return 162
            }
        }
        var archY: CGFloat {
            switch self {
            case .thVoiceless, .thVoiced: return 142
            case .deUe: return 118
            case .frNasal: return 158
            }
        }
        var jawDrop: CGFloat {
            switch self {
            case .thVoiceless, .thVoiced: return 3
            case .deUe: return 4
            case .frNasal: return 10
            }
        }
        var lipRound: CGFloat {
            switch self {
            case .thVoiceless, .thVoiced: return 0
            case .deUe: return 1.0
            case .frNasal: return 0.25
            }
        }
        var velumOpen: CGFloat { self == .frNasal ? 1.0 : 0.0 }
        var isVoiced: CGFloat { self == .thVoiceless ? 0.0 : 1.0 }
    }

    @State private var selected: PhonemePreset
    @State private var speed: Double = 1.0
    @State private var manualProgress: Double = 0.55
    @Environment(\.colorScheme) private var colorScheme

    public init(languageId: String = "english") {
        let initial: PhonemePreset =
            languageId == "german" ? .deUe : languageId == "french" ? .frNasal : .thVoiceless
        _selected = State(initialValue: initial)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(PhonemePreset.allCases) { preset in
                    Button {
                        NativeAudioEngine.shared.playClickSound()
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                            selected = preset
                        }
                    } label: {
                        Text(preset.rawValue)
                            .scaledFont(.caption, weight: .semibold)
                    }
                    .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: selected == preset, accent: BrandTheme.editorialBlue))
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 18) {
                    simulatorBox
                        .frame(width: 400)
                    infoColumn
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 14) {
                    simulatorBox
                    infoColumn
                }
            }
        }
    }

    private var simulatorBox: some View {
        VStack(spacing: 10) {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: speed == 0)) { timeline in
                let tSec = timeline.date.timeIntervalSinceReferenceDate
                let cycle = speed > 0 ? (tSec * (speed / 3.4)).truncatingRemainder(dividingBy: 1.0) : manualProgress
                let act = activationFor(cycle: cycle)
                let phaseText = phaseName(for: cycle)

                VStack(spacing: 6) {
                    Canvas { context, size in
                        let baseW: CGFloat = 400.0
                        let baseH: CGFloat = 320.0
                        let scale = min(size.width / baseW, size.height / baseH)
                        let offsetX = (size.width - baseW * scale) * 0.5
                        let offsetY = (size.height - baseH * scale) * 0.5
                        context.translateBy(x: offsetX, y: offsetY)
                        context.scaleBy(x: scale, y: scale)
                        drawVocalTract(context: &context, tSec: tSec, activation: act)
                    }
                    .frame(height: 288)

                    HStack {
                        Text(speed == 0 ? "Manual Scrubber" : phaseText)
                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(BrandTheme.editorialBlue)
                        Spacer()
                        Text(selected.isVoiced > 0 ? (selected.velumOpen > 0 ? "140 Hz · Nasal Harmonic" : "155 Hz · Voiced") : "0 Hz · Turbulent Air")
                            .scaledFont(size: 10.5, weight: .medium, design: .monospaced)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)
                }
            }

            HStack(spacing: 8) {
                speedButton(1.0, label: "1× Live")
                speedButton(0.4, label: "0.4× Slow")
                speedButton(0.0, label: "Freeze")
                Slider(value: $manualProgress, in: 0...1) { editing in
                    if editing { speed = 0 }
                }
                .tint(BrandTheme.editorialBlue)
            }
        }
        .padding(14)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.nestedCornerRadius)
    }

    private var infoColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(selected.title)
                .scaledFont(.headline, weight: .bold, design: .serif)
                .foregroundStyle(BrandTheme.editorialBlue)
                .fixedSize(horizontal: false, vertical: true)

            Text(selected.cue)
                .scaledFont(.subheadline)
                .lineSpacing(3)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            FlowLayout(spacing: 10, lineSpacing: 8) {
                Text(selected.words)
                    .scaledFont(.footnote, weight: .bold, design: .monospaced)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.06)))

                Button {
                    NativeAudioEngine.shared.playClickSound()
                    NativeAudioEngine.shared.speak(
                        selected.words.replacingOccurrences(of: "·", with: ","),
                        languageId: selected.languageId,
                        slow: true
                    )
                } label: {
                    Label("Hear Pronunciation", systemImage: "speaker.wave.2.fill")
                        .scaledFont(.caption, weight: .bold)
                }
                .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: true, accent: BrandTheme.editorialBlue))
            }
        }
    }

    private func speedButton(_ value: Double, label: String) -> some View {
        Button {
            NativeAudioEngine.shared.playClickSound()
            speed = value
        } label: {
            Text(label)
                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 7).fill(speed == value ? BrandTheme.editorialBlue : Color.primary.opacity(0.07)))
                .foregroundStyle(speed == value ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func phaseName(for cycle: Double) -> String {
        if cycle < 0.14 { return "1. Relaxed Rest" }
        if cycle < 0.36 { return "2. Shaping Mouth…" }
        if cycle < 0.80 { return "3. Sustaining Sound" }
        return "4. Release"
    }

    private func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = max(0, min(1, (x - e0) / (e1 - e0)))
        return t * t * (3 - 2 * t)
    }

    private func activationFor(cycle: Double) -> CGFloat {
        if cycle < 0.14 { return 0.05 }
        if cycle < 0.36 { return CGFloat(smoothstep(0.14, 0.36, cycle)) }
        if cycle < 0.80 { return 1.0 }
        return CGFloat(1.0 - smoothstep(0.80, 0.97, cycle))
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ k: CGFloat) -> CGFloat {
        a + (b - a) * k
    }

    private func cubic(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, _ t: CGFloat) -> CGPoint {
        let u = 1 - t
        let x = u*u*u*p0.x + 3*u*u*t*p1.x + 3*u*t*t*p2.x + t*t*t*p3.x
        let y = u*u*u*p0.y + 3*u*u*t*p1.y + 3*u*t*t*p2.y + t*t*t*p3.y
        return CGPoint(x: x, y: y)
    }

    private func drawVocalTract(context: inout GraphicsContext, tSec: Double, activation: CGFloat) {
        let isDark = colorScheme == .dark
        let tipX = lerp(112, selected.tipX, activation)
        let tipY = lerp(162, selected.tipY, activation)
        let archX = lerp(152, selected.archX, activation)
        let archY = lerp(154, selected.archY, activation)
        let jaw = lerp(1, selected.jawDrop, activation)
        let lipRound = lerp(0, selected.lipRound, activation)
        let velumOpen = lerp(0, selected.velumOpen, activation)
        let voiced = selected.isVoiced * CGFloat(smoothstep(0.32, 0.72, Double(activation)))
        let airflow = CGFloat(smoothstep(0.22, 0.65, Double(activation)))
        let lipPush = lipRound * 12
        let breathY = CGFloat(sin(tSec * 2.1) * 0.9)

        var headContext = context
        headContext.translateBy(x: 0, y: breathY)

        // 1. Sculpted Human Head Silhouette with Radial Warm Shading
        var head = Path()
        head.move(to: CGPoint(x: 164, y: 14))
        head.addCurve(to: CGPoint(x: 105, y: 68), control1: CGPoint(x: 124, y: 16), control2: CGPoint(x: 108, y: 42))
        head.addCurve(to: CGPoint(x: 80, y: 117), control1: CGPoint(x: 103, y: 84), control2: CGPoint(x: 84, y: 106))
        head.addCurve(to: CGPoint(x: 99, y: 127), control1: CGPoint(x: 78, y: 123), control2: CGPoint(x: 90, y: 126))
        head.addCurve(to: CGPoint(x: 93 - lipPush * 0.85, y: 142), control1: CGPoint(x: 95 - lipPush, y: 131), control2: CGPoint(x: 89 - lipPush, y: 137))
        head.addLine(to: CGPoint(x: 106, y: 143))
        head.addLine(to: CGPoint(x: 106, y: 153 + jaw))
        head.addCurve(to: CGPoint(x: 93 - lipPush * 0.85, y: 156 + jaw), control1: CGPoint(x: 102, y: 153 + jaw), control2: CGPoint(x: 97 - lipPush * 0.4, y: 153 + jaw))
        head.addCurve(to: CGPoint(x: 103, y: 172 + jaw), control1: CGPoint(x: 90 - lipPush, y: 162 + jaw), control2: CGPoint(x: 96 - lipPush * 0.6, y: 168 + jaw))
        head.addCurve(to: CGPoint(x: 114, y: 204 + jaw), control1: CGPoint(x: 94, y: 184 + jaw), control2: CGPoint(x: 96, y: 198 + jaw))
        head.addCurve(to: CGPoint(x: 144, y: 256), control1: CGPoint(x: 130, y: 208 + jaw), control2: CGPoint(x: 142, y: 214))
        head.addLine(to: CGPoint(x: 268, y: 256))
        head.addCurve(to: CGPoint(x: 278, y: 80), control1: CGPoint(x: 276, y: 204), control2: CGPoint(x: 290, y: 140))
        head.addCurve(to: CGPoint(x: 164, y: 14), control1: CGPoint(x: 266, y: 26), control2: CGPoint(x: 212, y: 10))
        head.closeSubpath()

        let headGrad = Gradient(colors: isDark
            ? [Color(red: 0.36, green: 0.35, blue: 0.44), Color(red: 0.16, green: 0.19, blue: 0.28)]
            : [Color(red: 0.97, green: 0.90, blue: 0.84), Color(red: 0.82, green: 0.70, blue: 0.61)])
        headContext.fill(head, with: .radialGradient(headGrad, center: CGPoint(x: 150, y: 108), startRadius: 15, endRadius: 160))
        headContext.stroke(head, with: .color(.secondary.opacity(0.45)), lineWidth: 1.8)

        // Vermilion Lip Edges (seamlessly part of profile)
        var lipEdge = Path()
        lipEdge.move(to: CGPoint(x: 95 - lipPush * 0.8, y: 136))
        lipEdge.addQuadCurve(to: CGPoint(x: 98 - lipPush * 0.5, y: 143), control: CGPoint(x: 92 - lipPush, y: 140))
        lipEdge.move(to: CGPoint(x: 98 - lipPush * 0.5, y: 154 + jaw))
        lipEdge.addQuadCurve(to: CGPoint(x: 97 - lipPush * 0.6, y: 164 + jaw), control: CGPoint(x: 92 - lipPush, y: 158 + jaw))
        headContext.stroke(lipEdge, with: .color(Color.pink.opacity(0.75)), style: StrokeStyle(lineWidth: 3, lineCap: .round))

        // Blinking Eye + Brow
        var brow = Path()
        brow.move(to: CGPoint(x: 110, y: 72))
        brow.addQuadCurve(to: CGPoint(x: 132, y: 72), control: CGPoint(x: 121, y: 66))
        headContext.stroke(brow, with: .color(.secondary.opacity(0.6)), style: StrokeStyle(lineWidth: 2, lineCap: .round))

        let blink = tSec.truncatingRemainder(dividingBy: 3.9)
        let eyeOpen: CGFloat = blink > 3.74 ? CGFloat(abs(cos(((blink - 3.74) / 0.16) * .pi))) : 1.0
        let eyeH = max(1.0, 8.2 * eyeOpen)
        headContext.fill(Path(ellipseIn: CGRect(x: 114, y: 83 - eyeH / 2, width: 14, height: eyeH)), with: .color(.white))
        if eyeOpen > 0.35 {
            headContext.fill(Path(ellipseIn: CGRect(x: 115, y: 80, width: 5.5, height: 5.5)), with: .color(.black))
            headContext.fill(Path(ellipseIn: CGRect(x: 116, y: 81, width: 1.8, height: 1.8)), with: .color(.white))
        }

        // 2. Dark Anatomical Airway
        let airwayColor: Color = isDark ? Color(red: 0.03, green: 0.05, blue: 0.10) : Color.black.opacity(0.20)
        var nasal = Path()
        nasal.move(to: CGPoint(x: 94, y: 117))
        nasal.addCurve(to: CGPoint(x: 218, y: 94), control1: CGPoint(x: 112, y: 74), control2: CGPoint(x: 178, y: 64))
        nasal.addCurve(to: CGPoint(x: 230, y: 154), control1: CGPoint(x: 232, y: 106), control2: CGPoint(x: 234, y: 132))
        nasal.addLine(to: CGPoint(x: 214, y: 150))
        nasal.addCurve(to: CGPoint(x: 184, y: 94), control1: CGPoint(x: 216, y: 122), control2: CGPoint(x: 206, y: 100))
        nasal.addCurve(to: CGPoint(x: 102, y: 121), control1: CGPoint(x: 152, y: 86), control2: CGPoint(x: 120, y: 98))
        nasal.closeSubpath()
        headContext.fill(nasal, with: .color(airwayColor))

        var oral = Path()
        oral.move(to: CGPoint(x: 104, y: 138))
        oral.addCurve(to: CGPoint(x: 220, y: 126), control1: CGPoint(x: 130, y: 106), control2: CGPoint(x: 188, y: 104))
        oral.addCurve(to: CGPoint(x: 234, y: 254), control1: CGPoint(x: 234, y: 140), control2: CGPoint(x: 236, y: 184))
        oral.addLine(to: CGPoint(x: 196, y: 254))
        oral.addCurve(to: CGPoint(x: 176, y: 180), control1: CGPoint(x: 198, y: 210), control2: CGPoint(x: 194, y: 186))
        oral.addCurve(to: CGPoint(x: 104, y: 156 + jaw), control1: CGPoint(x: 146, y: 176), control2: CGPoint(x: 118, y: 170 + jaw))
        oral.closeSubpath()
        headContext.fill(oral, with: .color(airwayColor))

        // 3. Hard Palate + Articulated Soft Palate (Velum)
        let velumDrop = velumOpen * 23
        var palate = Path()
        palate.move(to: CGPoint(x: 118, y: 131))
        palate.addQuadCurve(to: CGPoint(x: 188, y: 115), control: CGPoint(x: 154, y: 107))
        headContext.stroke(palate, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))

        var velum = Path()
        velum.move(to: CGPoint(x: 188, y: 115))
        velum.addQuadCurve(
            to: CGPoint(x: 221 - velumDrop * 0.68, y: 133 + velumDrop),
            control: CGPoint(x: 208, y: 120 + velumDrop * 0.45)
        )
        headContext.stroke(velum, with: .color(velumOpen > 0.25 ? .pink : Color.pink.opacity(0.65)), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))

        // 4. Gums & Enamel Teeth
        headContext.fill(Path(roundedRect: CGRect(x: 106, y: 125, width: 11, height: 7), cornerRadius: 3), with: .color(Color.pink.opacity(0.75)))
        headContext.fill(Path(roundedRect: CGRect(x: 107, y: 163 + jaw, width: 10, height: 6), cornerRadius: 3), with: .color(Color.pink.opacity(0.75)))
        headContext.fill(Path(roundedRect: CGRect(x: 107, y: 130, width: 8.5, height: 13.5), cornerRadius: 3), with: .color(.white))
        headContext.fill(Path(roundedRect: CGRect(x: 108, y: 153 + jaw, width: 8, height: 12), cornerRadius: 3), with: .color(.white))

        // 5. Shaded Muscular Tongue
        var tongue = Path()
        tongue.move(to: CGPoint(x: 202, y: 206))
        tongue.addCurve(to: CGPoint(x: archX + 22, y: archY), control1: CGPoint(x: 206, y: 168), control2: CGPoint(x: archX + 44, y: archY))
        tongue.addCurve(to: CGPoint(x: tipX + 22, y: tipY), control1: CGPoint(x: archX, y: archY), control2: CGPoint(x: tipX + 34, y: tipY - 2))
        tongue.addCurve(to: CGPoint(x: 176, y: 184), control1: CGPoint(x: tipX + 26, y: tipY + 9), control2: CGPoint(x: 136, y: 176 + jaw * 0.55))
        tongue.addQuadCurve(to: CGPoint(x: 194, y: 212), control: CGPoint(x: 192, y: 192))
        tongue.closeSubpath()
        let tongueGrad = Gradient(colors: [Color(red: 0.99, green: 0.64, blue: 0.69), Color(red: 0.88, green: 0.11, blue: 0.28), Color(red: 0.53, green: 0.07, blue: 0.22)])
        headContext.fill(tongue, with: .radialGradient(tongueGrad, center: CGPoint(x: 145, y: 148), startRadius: 8, endRadius: 72))
        headContext.stroke(tongue, with: .color(Color.white.opacity(0.45)), lineWidth: 1.2)

        // 6. Vocal Folds Wave
        var fold = Path()
        for step in 0...17 {
            let x = 198.0 + Double(step) * 2.0
            let amp = Double(voiced) * 5.5
            let y = 232.0 + sin(Double(step) * 0.75 + tSec * 30.0) * amp
            if step == 0 { fold.move(to: CGPoint(x: x, y: y)) } else { fold.addLine(to: CGPoint(x: x, y: y)) }
        }
        headContext.stroke(fold, with: .color(voiced > 0.2 ? .orange : .secondary.opacity(0.35)), lineWidth: voiced > 0.2 ? 3.2 : 1.6)

        // 7. Comet-Tail Airflow Particles + Radiating Sound Waves
        let channelY = min(120, archY - 11)
        let o0 = CGPoint(x: 215, y: 248), o1 = CGPoint(x: 214, y: min(138, channelY + 12))
        let o2 = CGPoint(x: 152, y: channelY), o3 = CGPoint(x: 34, y: 147 + jaw * 0.25)
        let n0 = CGPoint(x: 215, y: 248), n1 = CGPoint(x: 224, y: 112)
        let n2 = CGPoint(x: 162, y: 74), n3 = CGPoint(x: 46, y: 116)

        if airflow > 0.08 {
            for idx in 0..<44 {
                let rawT = (Double(idx) / 44.0 + tSec * 0.52).truncatingRemainder(dividingBy: 1.0)
                let pt = CGFloat(rawT)
                let prevPt = max(0, pt - 0.055)
                let useNasal = (idx % 3 == 0) && velumOpen > 0.32
                let pos = useNasal ? cubic(n0, n1, n2, n3, pt) : cubic(o0, o1, o2, o3, pt)
                let tail = useNasal ? cubic(n0, n1, n2, n3, prevPt) : cubic(o0, o1, o2, o3, prevPt)
                let alpha = sin(Double(pt) * .pi) * Double(airflow) * 0.92
                let col: Color = useNasal ? .pink : (voiced > 0.4 && pt < 0.4 ? .orange : BrandTheme.celestialSky)

                var streak = Path()
                streak.move(to: tail)
                streak.addLine(to: pos)
                headContext.stroke(streak, with: .color(col.opacity(alpha * 0.55)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                headContext.fill(Path(ellipseIn: CGRect(x: pos.x - 2.2, y: pos.y - 2.2, width: 4.4, height: 4.4)), with: .color(col.opacity(alpha)))
            }

            // Radiating Sound-Wave Arcs outside lips
            for w in 0..<3 {
                let wp = CGFloat(((tSec * 1.45 + Double(w) * 0.33)).truncatingRemainder(dividingBy: 1.0))
                let rad = 14 + wp * 28
                let wa = Double(1 - wp) * Double(airflow) * 0.7
                var arc = Path()
                arc.addArc(center: CGPoint(x: 82 - lipPush, y: 148 + jaw * 0.25), radius: rad, startAngle: .degrees(130), endAngle: .degrees(230), clockwise: false)
                headContext.stroke(arc, with: .color((voiced > 0.35 ? Color.orange : BrandTheme.celestialSky).opacity(wa)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }

        // 8. Sculpted Cupid's-Bow Front "LIP MIRROR" Inset
        let mirrorRect = CGRect(x: 6, y: 8, width: 88, height: 74)
        headContext.fill(Path(roundedRect: mirrorRect, cornerRadius: 12), with: .color(isDark ? Color.black.opacity(0.60) : Color.white.opacity(0.92)))
        headContext.stroke(Path(roundedRect: mirrorRect, cornerRadius: 12), with: .color(.secondary.opacity(0.35)), lineWidth: 1.2)
        headContext.draw(Text("LIP MIRROR").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundColor(.secondary), at: CGPoint(x: 50, y: 20))

        let mCx: CGFloat = 50, mCy: CGFloat = 50
        let mW = lerp(23, 10.5, lipRound)
        let mH = lerp(5.5 + jaw * 0.65, 9.8, lipRound)
        headContext.fill(Path(ellipseIn: CGRect(x: mCx - mW * 0.82, y: mCy - mH * 0.88, width: mW * 1.64, height: mH * 1.76)), with: .color(.black))
        if mH > 5 {
            headContext.fill(Path(roundedRect: CGRect(x: mCx - mW * 0.56, y: mCy - mH * 0.80, width: mW * 1.12, height: 4), cornerRadius: 1.5), with: .color(.white))
        }
        if tipX < 94 {
            headContext.fill(Path(ellipseIn: CGRect(x: mCx - mW * 0.52, y: mCy - 1, width: mW * 1.04, height: 7)), with: .color(Color.pink.opacity(0.9)))
        }
        var upperLip = Path()
        upperLip.move(to: CGPoint(x: mCx - mW, y: mCy))
        upperLip.addCurve(to: CGPoint(x: mCx, y: mCy - mH - 3.5), control1: CGPoint(x: mCx - mW * 0.55, y: mCy - mH - 7), control2: CGPoint(x: mCx - mW * 0.18, y: mCy - mH - 7))
        upperLip.addCurve(to: CGPoint(x: mCx + mW, y: mCy), control1: CGPoint(x: mCx + mW * 0.18, y: mCy - mH - 7), control2: CGPoint(x: mCx + mW * 0.55, y: mCy - mH - 7))
        upperLip.addQuadCurve(to: CGPoint(x: mCx - mW, y: mCy), control: CGPoint(x: mCx, y: mCy - mH * 0.72))
        headContext.fill(upperLip, with: .color(.pink))

        var lowerLip = Path()
        lowerLip.move(to: CGPoint(x: mCx - mW, y: mCy))
        lowerLip.addQuadCurve(to: CGPoint(x: mCx + mW, y: mCy), control: CGPoint(x: mCx, y: mCy + mH * 0.78))
        lowerLip.addCurve(to: CGPoint(x: mCx - mW, y: mCy), control1: CGPoint(x: mCx + mW * 0.65, y: mCy + mH + 9), control2: CGPoint(x: mCx - mW * 0.65, y: mCy + mH + 9))
        headContext.fill(lowerLip, with: .color(.pink))

        // 9. Clean Non-Overlapping Anatomical Callouts
        let labelCol: Color = isDark ? Color.white.opacity(0.72) : Color.black.opacity(0.65)
        func drawCallout(lx: CGFloat, ly: CGFloat, tx: CGFloat, ty: CGFloat, label: String, color: Color) {
            var line = Path()
            line.move(to: CGPoint(x: lx - 4, y: ly))
            line.addLine(to: CGPoint(x: tx, y: ty))
            headContext.stroke(line, with: .color(.secondary.opacity(0.35)), lineWidth: 1)
            headContext.draw(Text(label).font(.system(size: 10.5, weight: .bold, design: .monospaced)).foregroundColor(color), at: CGPoint(x: lx + 24, y: ly))
        }
        drawCallout(lx: 310, ly: 66, tx: 188, ty: 86, label: "Nasal", color: velumOpen > 0.4 ? .pink : labelCol)
        drawCallout(lx: 310, ly: 130, tx: 218, ty: 128 + velumDrop * 0.5, label: "Velum", color: velumOpen > 0.4 ? .pink : labelCol)
        drawCallout(lx: 310, ly: 234, tx: 234, ty: 232, label: voiced > 0.35 ? "Voice ⚡" : "Quiet", color: voiced > 0.35 ? .orange : labelCol)

        // 10. Acoustic Oscilloscope Strip (Bottom)
        let oscRect = CGRect(x: 10, y: 270, width: 380, height: 42)
        context.fill(Path(roundedRect: oscRect, cornerRadius: 10), with: .color(Color.primary.opacity(0.06)))
        context.stroke(Path(roundedRect: oscRect, cornerRadius: 10), with: .color(Color.primary.opacity(0.10)), lineWidth: 1)
        var wave = Path()
        for step in 0...170 {
            let norm = Double(step) / 170.0
            let env = sin(norm * .pi) * Double(airflow)
            let yOff = voiced > 0.25
                ? (sin(norm * 26 - tSec * 14) * 8.5 + sin(norm * 52 - tSec * 22) * 3) * env
                : sin(norm * 95 - tSec * 38) * cos(norm * 47 + tSec * 19) * 7 * env
            let pt = CGPoint(x: 22 + norm * 356, y: 291 + yOff)
            if step == 0 { wave.move(to: pt) } else { wave.addLine(to: pt) }
        }
        let waveColor: Color = velumOpen > 0.4 ? .pink : (voiced > 0.3 ? .orange : BrandTheme.celestialSky)
        context.stroke(wave, with: .color(waveColor), lineWidth: 2.2)
    }
}
