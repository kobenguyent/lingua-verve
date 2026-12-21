import SwiftUI
import LinguaVerveCore

// MARK: - Bespoke Animated Game Card Miniatures (Spec 005 · Zero Emoji Clutter)

public struct PracticeCardMiniature: View {
    public let kind: PracticeLoungeGameKind
    public let languageId: String
    public let isHovered: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(kind: PracticeLoungeGameKind, languageId: String, isHovered: Bool) {
        self.kind = kind
        self.languageId = languageId
        self.isHovered = isHovered
    }

    public var body: some View {
        Group {
            switch kind {
            case .crossword:
                crosswordScene
            case .audioBingo:
                bingoScene
            case .wordConnections:
                connectionsScene
            case .storyLounge:
                storyScene
            }
        }
        .frame(width: 100, height: 80)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(LVPalette.surfaceSubtle(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                )
        )
        .accessibilityHidden(true)
    }

    // 1. Crossword: Staggered letter tile float & soft illumination
    private var crosswordScene: some View {
        let letters: [String] = {
            switch LearningLanguage.normalize(languageId) {
            case "french": return ["L", "I", "V", "R"]
            case "english": return ["B", "R", "I", "D"]
            case "japanese": return ["あ", "り", "が", "と"]
            default: return ["K", "A", "F", "F"]
            }
        }()
        let sapphire = LVPalette.sapphire(for: colorScheme)
        let activeLift = isHovered && !reduceMotion

        return VStack(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(Array(letters.enumerated()), id: \.offset) { idx, letter in
                    let isFocal = idx == 1
                    Text(letter)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(isFocal ? Color.white : sapphire)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isFocal ? sapphire : sapphire.opacity(0.14))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .strokeBorder(sapphire.opacity(0.28), lineWidth: 0.75)
                                )
                        )
                        .offset(y: activeLift ? -2.5 : 0)
                        .shadow(color: activeLift && isFocal ? sapphire.opacity(0.45) : .clear, radius: 5, y: 3)
                        .animation(
                            reduceMotion ? .none : LVMotion.silkGlide.delay(Double(idx) * 0.05),
                            value: isHovered
                        )
                }
            }
            .frame(height: 19)

            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(sapphire.opacity(0.14))
                    .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(sapphire.opacity(0.26), lineWidth: 0.75))
                    .offset(y: activeLift ? -2 : 0)
                    .animation(reduceMotion ? .none : LVMotion.silkGlide.delay(0.16), value: isHovered)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(sapphire.opacity(0.14))
                    .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(sapphire.opacity(0.26), lineWidth: 0.75))
                    .offset(y: activeLift ? -2 : 0)
                    .animation(reduceMotion ? .none : LVMotion.silkGlide.delay(0.22), value: isHovered)
            }
            .frame(height: 19)
        }
    }

    // 2. Audio Bingo: 3×3 ink-bloom dots + diagonal draw line + calm breathing soundwave
    private var bingoScene: some View {
        let emerald = LVPalette.emerald(for: colorScheme)
        let amber = LVPalette.flameAmber(for: colorScheme)
        let stamped: Set<Int> = [0, 4, 8]
        let bars: [CGFloat] = [10, 18, 14, 22, 12]

        return HStack(spacing: 8) {
            ZStack {
                VStack(spacing: 7) {
                    ForEach(0..<3, id: \.self) { row in
                        HStack(spacing: 7) {
                            ForEach(0..<3, id: \.self) { col in
                                let idx = row * 3 + col
                                let isWin = stamped.contains(idx)
                                Circle()
                                    .fill(isWin ? (idx == 4 ? amber : emerald) : Color.primary.opacity(0.18))
                                    .frame(width: isWin ? 8 : 6.5, height: isWin ? 8 : 6.5)
                                    .scaleEffect(isWin && isHovered && !reduceMotion ? 1.16 : 1.0)
                                    .animation(
                                        reduceMotion ? .none : LVMotion.softBloom.delay(Double(idx) * 0.03),
                                        value: isHovered
                                    )
                            }
                        }
                    }
                }

                Path { path in
                    path.move(to: CGPoint(x: 6, y: 6))
                    path.addLine(to: CGPoint(x: 34, y: 34))
                }
                .trim(from: 0, to: (isHovered && !reduceMotion) ? 1.0 : 0.0)
                .stroke(emerald, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 40, height: 40)
                .animation(reduceMotion ? .none : .easeInOut(duration: 0.55), value: isHovered)
            }

            HStack(alignment: .bottom, spacing: 2.5) {
                ForEach(Array(bars.enumerated()), id: \.offset) { idx, h in
                    Capsule()
                        .fill(emerald.opacity(isHovered ? 0.95 : 0.62))
                        .frame(width: 2.5, height: (isHovered && !reduceMotion) ? h * (idx.isMultiple(of: 2) ? 1.15 : 0.78) : h)
                        .animation(
                            reduceMotion ? .none : LVMotion.silkGlide.delay(Double(idx) * 0.045),
                            value: isHovered
                        )
                }
            }
            .frame(height: 26, alignment: .bottom)
        }
    }

    // 3. Connections: 4 color bars magnetically gliding into crisp alignment
    private var connectionsScene: some View {
        let rows: [(color: Color, shift: CGFloat, width: CGFloat)] = [
            (LVPalette.flameAmber(for: colorScheme), -5, 76),
            (LVPalette.emerald(for: colorScheme), 5, 66),
            (LVPalette.sapphire(for: colorScheme), -4, 72),
            (LVPalette.plum(for: colorScheme), 4, 60)
        ]

        return VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { idx, item in
                Capsule()
                    .fill(item.color.opacity(isHovered ? 0.94 : 0.72))
                    .frame(width: (isHovered && !reduceMotion) ? 78 : item.width, height: 7.5)
                    .offset(x: (isHovered && !reduceMotion) ? 0 : item.shift)
                    .animation(
                        reduceMotion ? .none : LVMotion.silkGlide.delay(Double(idx) * 0.04),
                        value: isHovered
                    )
            }
        }
        .frame(width: 78, alignment: .leading)
    }

    // 4. Stories: Soft ink wash + floating gloss whisper pill
    private var storyScene: some View {
        let plum = LVPalette.plum(for: colorScheme)
        let gloss: (word: String, meaning: String) = {
            switch LearningLanguage.normalize(languageId) {
            case "french": return ("flâner", "to stroll")
            case "english": return ("chuffed", "delighted")
            case "japanese": return ("こころ", "heart")
            default: return ("gemütlich", "cozy")
            }
        }()

        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Spacer(minLength: 0)
                Text(gloss.meaning)
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(plum)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(plum.opacity(0.14))
                            .overlay(Capsule().strokeBorder(plum.opacity(0.28), lineWidth: 0.75))
                    )
                    .opacity((isHovered || reduceMotion) ? 1.0 : 0.25)
                    .offset(y: (isHovered && !reduceMotion) ? 0 : 4)
                    .animation(reduceMotion ? .none : LVMotion.silkGlide, value: isHovered)
            }

            VStack(alignment: .leading, spacing: 5) {
                Capsule()
                    .fill(Color.primary.opacity(0.14))
                    .frame(width: 74, height: 5)
                HStack(spacing: 4) {
                    Text(gloss.word)
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundStyle(plum)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(plum.opacity((isHovered && !reduceMotion) ? 0.20 : 0.08))
                        )
                        .animation(reduceMotion ? .none : LVMotion.softBloom, value: isHovered)
                    Capsule()
                        .fill(Color.primary.opacity(0.14))
                        .frame(height: 5)
                }
                Capsule()
                    .fill(Color.primary.opacity(0.09))
                    .frame(width: 52, height: 5)
            }
        }
    }
}
