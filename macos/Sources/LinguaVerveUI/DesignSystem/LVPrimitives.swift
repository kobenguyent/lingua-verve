import SwiftUI

// MARK: - 1. LVGlassCard (Prismatic Liquid Glass Shell)

public struct LVGlassCard<Content: View>: View {
    public let cornerRadius: CGFloat
    public let contentPadding: CGFloat
    public let useMaterial: Bool
    private let content: Content

    @Environment(\.colorScheme) private var colorScheme

    public init(
        cornerRadius: CGFloat = LVRadius.card,
        contentPadding: CGFloat = 0,
        useMaterial: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.contentPadding = contentPadding
        self.useMaterial = useMaterial
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let isDark = colorScheme == .dark
        content
            .padding(contentPadding)
            .background {
                if useMaterial {
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        shape.fill(
                            LinearGradient(
                                colors: isDark
                                    ? [Color.white.opacity(0.065), Color.white.opacity(0.018)]
                                    : [Color.white.opacity(0.74), Color.white.opacity(0.46)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        shape.fill(LVPalette.surfaceFill(for: colorScheme))
                    }
                } else {
                    ZStack {
                        shape.fill(
                            isDark
                                ? Color(.sRGB, red: 0.135, green: 0.142, blue: 0.155, opacity: 0.94)
                                : Color(.sRGB, red: 0.995, green: 0.997, blue: 1.0, opacity: 0.95)
                        )
                        shape.fill(
                            LinearGradient(
                                colors: isDark
                                    ? [Color.white.opacity(0.055), Color.clear]
                                    : [Color.white.opacity(0.42), Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            LVPalette.specularTopRim(for: colorScheme),
                            LVPalette.hairline(for: colorScheme)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            }
            .clipShape(shape)
            .shadow(
                color: Color.black.opacity(isDark ? 0.24 : 0.07),
                radius: isDark ? 14 : 12,
                y: isDark ? 6 : 5
            )
    }
}

// MARK: - 2. LVEdgeProgressBeam (4pt Top-Edge Luminous Beam — 100% GPU scaleEffect)

public struct LVEdgeProgressBeam: View {
    public let progress: Double
    public let isGold: Bool
    public let showMilestones: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(progress: Double, isGold: Bool = false, showMilestones: Bool = false) {
        self.progress = min(1.0, max(0.0, progress))
        self.isGold = isGold
        self.showMilestones = showMilestones
    }

    public var body: some View {
        let clamped = min(1.0, max(0.05, progress))
        ZStack(alignment: .leading) {
            Rectangle()
                .fill(LVPalette.hairline(for: colorScheme))

            Capsule(style: .continuous)
                .fill(
                    isGold
                        ? LVPalette.goldButtonGradient(for: colorScheme)
                        : LinearGradient(
                            colors: [
                                LVPalette.skyGlow(for: colorScheme),
                                LVPalette.sapphire(for: colorScheme),
                                Color(.sRGB, red: 0.65, green: 0.55, blue: 0.98, opacity: 1)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                )
                .scaleEffect(x: clamped, y: 1.0, anchor: .leading)
                .animation(reduceMotion ? .none : LVMotion.liquidMorph, value: clamped)

            if showMilestones {
                HStack {
                    Spacer()
                    milestoneDot(label: "20", reached: progress >= 0.5)
                    Spacer()
                    milestoneDot(label: "40", reached: progress >= 0.98)
                }
                .padding(.horizontal, 6)
            }
        }
        .frame(height: showMilestones ? 18 : 4)
    }

    private func milestoneDot(label: String, reached: Bool) -> some View {
        Text(label)
            .lvFont(10, weight: .bold, monospacedDigits: true)
            .foregroundStyle(reached ? Color.black : Color.secondary)
            .frame(width: 20, height: 20)
            .background(
                Circle()
                    .fill(reached ? LVPalette.gold(for: colorScheme) : LVPalette.surfaceElevated(for: colorScheme))
                    .overlay(Circle().strokeBorder(LVPalette.specularTopRim(for: colorScheme), lineWidth: 1))
            )
            .scaleEffect(reached ? 1.08 : 1.0)
            .animation(reduceMotion ? .none : LVMotion.snappyPill, value: reached)
    }
}

// MARK: - 3. LVHeroSpotlightDome (Illuminated Top Stage)

public struct LVHeroSpotlightDome<Header: View, Hero: View>: View {
    public let isGold: Bool
    private let header: Header
    private let hero: Hero

    @Environment(\.colorScheme) private var colorScheme

    public init(
        isGold: Bool = false,
        @ViewBuilder header: () -> Header,
        @ViewBuilder hero: () -> Hero
    ) {
        self.isGold = isGold
        self.header = header()
        self.hero = hero()
    }

    public var body: some View {
        VStack(spacing: 20) {
            header
            hero
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 26)
        .background(LVPalette.spotlightDomeGradient(isGold: isGold, for: colorScheme))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(LVPalette.hairline(for: colorScheme))
                .frame(height: 1)
        }
    }
}

// MARK: - 4. LVEyebrowPill (Crystal Icon + Label + Hairline + Subtitle)

public struct LVEyebrowPill: View {
    public let systemImage: String
    public let title: String
    public let subtitle: String?
    public let isGold: Bool

    @Environment(\.colorScheme) private var colorScheme

    public init(systemImage: String, title: String, subtitle: String? = nil, isGold: Bool = false) {
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
        self.isGold = isGold
    }

    public var body: some View {
        let tint = isGold ? LVPalette.gold(for: colorScheme) : LVPalette.sapphire(for: colorScheme)
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
                .background(Circle().fill(tint.opacity(0.16)))

            Text(title)
                .lvFont(LVTypography.eyebrowAndPill, weight: .semibold)
                .foregroundStyle(.primary)

            if let subtitle, !subtitle.isEmpty {
                Rectangle()
                    .fill(LVPalette.specularTopRim(for: colorScheme).opacity(0.65))
                    .frame(width: 1, height: 12)

                Text(subtitle)
                    .lvFont(LVTypography.eyebrowAndPill, weight: .medium)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 14)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(LVPalette.surfaceSubtle(for: colorScheme))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                )
        )
    }
}

// MARK: - 5. LVJewelFlamePill (Bespoke Vector Flame + Tabular Streak / XP · Zero Emojis)

private struct LVVectorFlameShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.52, y: h * 0.06))
        p.addCurve(
            to: CGPoint(x: w * 0.78, y: h * 0.52),
            control1: CGPoint(x: w * 0.52, y: h * 0.06),
            control2: CGPoint(x: w * 0.78, y: h * 0.26)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.49, y: h * 0.92),
            control1: CGPoint(x: w * 0.78, y: h * 0.74),
            control2: CGPoint(x: w * 0.65, y: h * 0.90)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.22, y: h * 0.62),
            control1: CGPoint(x: w * 0.32, y: h * 0.94),
            control2: CGPoint(x: w * 0.22, y: h * 0.80)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.36, y: h * 0.34),
            control1: CGPoint(x: w * 0.22, y: h * 0.48),
            control2: CGPoint(x: w * 0.30, y: h * 0.38)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.52, y: h * 0.06),
            control1: CGPoint(x: w * 0.38, y: h * 0.44),
            control2: CGPoint(x: w * 0.42, y: h * 0.24)
        )
        p.closeSubpath()
        return p
    }
}

public struct LVJewelFlamePill: View {
    public let primaryValue: String
    public let primaryLabel: String
    public let secondaryXP: Int?

    @Environment(\.colorScheme) private var colorScheme

    public init(primaryValue: String, primaryLabel: String, secondaryXP: Int? = nil) {
        self.primaryValue = primaryValue
        self.primaryLabel = primaryLabel
        self.secondaryXP = secondaryXP
    }

    public var body: some View {
        let amber = LVPalette.flameAmber(for: colorScheme)
        HStack(spacing: 7) {
            ZStack {
                LVVectorFlameShape()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(.sRGB, red: 1.0, green: 0.88, blue: 0.40, opacity: 1),
                                Color(.sRGB, red: 1.0, green: 0.58, blue: 0.00, opacity: 1),
                                Color(.sRGB, red: 1.0, green: 0.23, blue: 0.19, opacity: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 15, height: 16)
                    .shadow(color: amber.opacity(0.45), radius: 3)
            }

            HStack(spacing: 4) {
                Text(primaryValue)
                    .lvFont(LVTypography.eyebrowAndPill, weight: .bold, monospacedDigits: true)
                    .foregroundStyle(amber)
                if !primaryLabel.isEmpty {
                    Text(primaryLabel)
                        .lvFont(LVTypography.eyebrowAndPill, weight: .semibold)
                        .foregroundStyle(.primary)
                }
            }

            if let secondaryXP {
                Circle()
                    .fill(Color.secondary.opacity(0.5))
                    .frame(width: 3, height: 3)

                Text("\(secondaryXP) XP")
                    .lvFont(LVTypography.eyebrowAndPill, weight: .bold, monospacedDigits: true)
                    .foregroundStyle(LVPalette.gold(for: colorScheme))
            }
        }
        .padding(.leading, 9)
        .padding(.trailing, 13)
        .padding(.vertical, 5.5)
        .background(
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            amber.opacity(colorScheme == .dark ? 0.18 : 0.13),
                            Color(.sRGB, red: 1.0, green: 0.23, blue: 0.19, opacity: colorScheme == .dark ? 0.08 : 0.04)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(amber.opacity(0.36), lineWidth: 1)
                )
        )
    }
}

// MARK: - 6. LVSpeakerButton (Crisp SF speaker.wave.2.fill with Variable Color Pulse)

public struct LVSpeakerButton: View {
    public enum Style {
        case heroOrb
        case inline
    }

    public let style: Style
    public let isSpeaking: Bool
    public let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(style: Style = .heroOrb, isSpeaking: Bool, action: @escaping () -> Void) {
        self.style = style
        self.isSpeaking = isSpeaking
        self.action = action
    }

    public var body: some View {
        let size: CGFloat = style == .heroOrb ? 56 : 38
        let iconSize: CGFloat = style == .heroOrb ? 22 : 16
        let accent = LVPalette.sapphire(for: colorScheme)

        Button(action: action) {
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(style == .heroOrb ? Color.white : accent)
                .symbolEffect(.variableColor.iterative, isActive: isSpeaking && !reduceMotion)
                .frame(width: size, height: size)
                .background {
                    if style == .heroOrb {
                        Circle()
                            .fill(LVPalette.accentButtonGradient(for: colorScheme))
                            .overlay(
                                Circle().strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
                            )
                            .shadow(
                                color: accent.opacity(isSpeaking ? 0.52 : 0.30),
                                radius: isSpeaking ? 16 : 10,
                                y: 4
                            )
                    } else {
                        Circle()
                            .fill(accent.opacity(isSpeaking ? 0.24 : 0.14))
                            .overlay(
                                Circle().strokeBorder(accent.opacity(0.34), lineWidth: 1)
                            )
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Play audio")
    }
}

// MARK: - 7. LVAnswerShelf (Recessed Luminous Answer Well)

public struct LVAnswerShelf<Content: View>: View {
    public let hasSelection: Bool
    private let content: Content

    @Environment(\.colorScheme) private var colorScheme

    public init(hasSelection: Bool = false, @ViewBuilder content: () -> Content) {
        self.hasSelection = hasSelection
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: LVRadius.shelf, style: .continuous)
        content
            .frame(maxWidth: .infinity, minHeight: 66)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                shape
                    .fill(colorScheme == .dark ? Color.black.opacity(0.24) : Color.black.opacity(0.035))
            )
            .overlay {
                shape.strokeBorder(
                    hasSelection
                        ? LVPalette.skyGlow(for: colorScheme).opacity(0.42)
                        : LVPalette.hairline(for: colorScheme),
                    lineWidth: hasSelection ? 1.5 : 1
                )
            }
    }
}

// MARK: - 8. LVWordTile (Machined Liquid Glass Word Keycap)

public struct LVWordTile: View {
    public let text: String
    public let isSelected: Bool
    public let isUsed: Bool
    public let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered: Bool = false

    public init(
        text: String,
        isSelected: Bool = false,
        isUsed: Bool = false,
        action: @escaping () -> Void
    ) {
        self.text = text
        self.isSelected = isSelected
        self.isUsed = isUsed
        self.action = action
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: LVRadius.tile, style: .continuous)
        let accent = LVPalette.sapphire(for: colorScheme)

        Button(action: action) {
            Text(text)
                .lvFont(LVTypography.tileAndChoice, weight: .medium)
                .foregroundStyle(.primary)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background {
                    if isSelected {
                        shape.fill(accent.opacity(colorScheme == .dark ? 0.24 : 0.14))
                    } else {
                        shape.fill(
                            colorScheme == .dark
                                ? Color.white.opacity(isHovered ? 0.11 : 0.07)
                                : Color.white.opacity(isHovered ? 1.0 : 0.94)
                        )
                    }
                }
                .overlay {
                    shape.strokeBorder(
                        isSelected || isHovered
                            ? LVPalette.skyGlow(for: colorScheme).opacity(0.58)
                            : LVPalette.specularTopRim(for: colorScheme).opacity(colorScheme == .dark ? 0.55 : 0.9),
                        lineWidth: 1
                    )
                }
                .shadow(
                    color: Color.black.opacity(isUsed ? 0 : (colorScheme == .dark ? 0.22 : 0.06)),
                    radius: 6,
                    y: 3
                )
        }
        .buttonStyle(SilkyTactileButtonStyle(pressedScale: 0.96))
        .opacity(isUsed ? 0.20 : 1.0)
        .disabled(isUsed)
        #if os(macOS)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
        #endif
    }
}

// MARK: - 9. LVChoiceRow (Keycap Option Button)

public enum LVChoiceState: Equatable, Sendable {
    case idle
    case selected
    case correct
    case wrong
}

public struct LVChoiceRow: View {
    public let indexLabel: String
    public let title: String
    public let subtitle: String?
    public let state: LVChoiceState
    public let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered: Bool = false

    public init(
        indexLabel: String,
        title: String,
        subtitle: String? = nil,
        state: LVChoiceState = .idle,
        action: @escaping () -> Void
    ) {
        self.indexLabel = indexLabel
        self.title = title
        self.subtitle = subtitle
        self.state = state
        self.action = action
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
        let fill: Color = {
            switch state {
            case .idle:
                return isHovered ? LVPalette.surfaceHover(for: colorScheme) : LVPalette.surfaceSubtle(for: colorScheme)
            case .selected:
                return LVPalette.sapphire(for: colorScheme).opacity(colorScheme == .dark ? 0.18 : 0.12)
            case .correct:
                return LVPalette.emerald(for: colorScheme).opacity(colorScheme == .dark ? 0.18 : 0.13)
            case .wrong:
                return LVPalette.danger(for: colorScheme).opacity(colorScheme == .dark ? 0.18 : 0.12)
            }
        }()
        let border: Color = {
            switch state {
            case .idle: return LVPalette.hairline(for: colorScheme)
            case .selected: return LVPalette.sapphire(for: colorScheme)
            case .correct: return LVPalette.emerald(for: colorScheme)
            case .wrong: return LVPalette.danger(for: colorScheme)
            }
        }()

        Button(action: action) {
            HStack(spacing: 14) {
                Text(indexLabel)
                    .lvFont(12.5, weight: .semibold, monospacedDigits: true)
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: LVRadius.keycap, style: .continuous)
                            .fill(LVPalette.surfaceElevated(for: colorScheme))
                            .overlay(
                                RoundedRectangle(cornerRadius: LVRadius.keycap, style: .continuous)
                                    .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                            )
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .lvFont(LVTypography.tileAndChoice, weight: .medium)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .lvFont(13.5, weight: .regular)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 0)

                if state == .correct {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(LVPalette.emerald(for: colorScheme))
                } else if state == .wrong {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(LVPalette.danger(for: colorScheme))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(border, lineWidth: state == .idle ? 1 : 1.5))
        }
        .buttonStyle(SilkyTactileButtonStyle(pressedScale: 0.985))
        #if os(macOS)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
        #endif
    }
}

// MARK: - 10. LVFeedbackDock (Seamless Integrated Bottom Footer)

public enum LVFeedbackDockState: Equatable, Sendable {
    case neutral
    case correct
    case wrong
}

public struct LVFeedbackDock<Leading: View, Trailing: View>: View {
    public let state: LVFeedbackDockState
    private let leading: Leading
    private let trailing: Trailing

    @Environment(\.colorScheme) private var colorScheme

    public init(
        state: LVFeedbackDockState = .neutral,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.state = state
        self.leading = leading()
        self.trailing = trailing()
    }

    public var body: some View {
        let bg: Color = {
            switch state {
            case .neutral:
                return colorScheme == .dark ? Color.black.opacity(0.18) : Color.black.opacity(0.025)
            case .correct:
                return LVPalette.emerald(for: colorScheme).opacity(colorScheme == .dark ? 0.16 : 0.11)
            case .wrong:
                return LVPalette.danger(for: colorScheme).opacity(colorScheme == .dark ? 0.16 : 0.11)
            }
        }()
        let topBorder: Color = {
            switch state {
            case .neutral: return LVPalette.hairline(for: colorScheme)
            case .correct: return LVPalette.emerald(for: colorScheme).opacity(0.42)
            case .wrong: return LVPalette.danger(for: colorScheme).opacity(0.42)
            }
        }()

        HStack(alignment: .center, spacing: 14) {
            leading
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
        .background(bg)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(topBorder)
                .frame(height: 1)
        }
    }
}

// MARK: - 11. LVSegmentedControl (Gliding Liquid Glass Pill)

public struct LVSegmentedOption<ID: Hashable & Sendable>: Identifiable, Sendable {
    public let id: ID
    public let title: String
    public let systemImage: String?
    public let badgeCount: Int?

    public init(id: ID, title: String, systemImage: String? = nil, badgeCount: Int? = nil) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.badgeCount = badgeCount
    }
}

public struct LVSegmentedControl<ID: Hashable & Sendable>: View {
    public let options: [LVSegmentedOption<ID>]
    @Binding public var selection: ID

    @Namespace private var thumbNamespace
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(options: [LVSegmentedOption<ID>], selection: Binding<ID>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 3) {
            ForEach(options) { option in
                let isSelected = option.id == selection
                Button {
                    withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                        selection = option.id
                    }
                } label: {
                    HStack(spacing: 5) {
                        if let icon = option.systemImage {
                            Image(systemName: icon)
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        Text(option.title)
                            .lvFont(LVTypography.eyebrowAndPill, weight: isSelected ? .semibold : .medium)
                        if let badge = option.badgeCount, badge > 0 {
                            Text("\(badge)")
                                .lvFont(11, weight: .bold, monospacedDigits: true)
                                .foregroundStyle(LVPalette.danger(for: colorScheme))
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(LVPalette.danger(for: colorScheme).opacity(0.16))
                                )
                        }
                    }
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6.5)
                    .background {
                        if isSelected {
                            Capsule(style: .continuous)
                                .fill(LVPalette.surfaceElevated(for: colorScheme))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(LVPalette.specularTopRim(for: colorScheme).opacity(0.55), lineWidth: 1)
                                )
                                .shadow(color: Color.black.opacity(0.16), radius: 6, y: 2)
                                .matchedGeometryEffect(id: "lvSegThumb", in: thumbNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3.5)
        .background(lvGlassCapsuleBackground)
    }

    @ViewBuilder
    private var lvGlassCapsuleBackground: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, iOS 26.0, *) {
            Capsule(style: .continuous)
                .fill(.clear)
                .glassEffect(.regular, in: Capsule(style: .continuous))
        } else {
            fallbackCapsule
        }
        #else
        fallbackCapsule
        #endif
    }

    private var fallbackCapsule: some View {
        Capsule(style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay(
                Capsule(style: .continuous)
                    .fill(LVPalette.surfaceSubtle(for: colorScheme))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
            )
    }
}

// MARK: - 12. LVScorecardGrid (Clickable Flip-to-Reveal Review Tiles)

public struct LVScorecardTileItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let templateTitle: String
    public let promptSummary: String
    public let solution: String
    public let meaning: String
    public let wasFirstTryCorrect: Bool

    public init(
        id: String,
        templateTitle: String,
        promptSummary: String,
        solution: String,
        meaning: String,
        wasFirstTryCorrect: Bool
    ) {
        self.id = id
        self.templateTitle = templateTitle
        self.promptSummary = promptSummary
        self.solution = solution
        self.meaning = meaning
        self.wasFirstTryCorrect = wasFirstTryCorrect
    }
}

public struct LVScorecardGrid: View {
    public let items: [LVScorecardTileItem]

    @State private var flippedIds: Set<String> = []
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(items: [LVScorecardTileItem]) {
        self.items = items
    }

    public var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 205), spacing: 12)], spacing: 12) {
            ForEach(items) { item in
                let isFlipped = flippedIds.contains(item.id)
                let statusColor = item.wasFirstTryCorrect
                    ? LVPalette.emerald(for: colorScheme)
                    : LVPalette.danger(for: colorScheme)

                Button {
                    withAnimation(reduceMotion ? .none : LVMotion.snappyPill) {
                        if isFlipped {
                            flippedIds.remove(item.id)
                        } else {
                            flippedIds.insert(item.id)
                        }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text(item.templateTitle)
                                .lvFont(12.5, weight: .semibold)
                                .foregroundStyle(statusColor)
                            Spacer()
                            Image(systemName: item.wasFirstTryCorrect ? "checkmark" : "xmark")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(statusColor)
                        }

                        if isFlipped {
                            Text(item.solution)
                                .lvFont(14.5, weight: .semibold)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                            if !item.meaning.isEmpty && item.meaning != item.solution {
                                Text(item.meaning)
                                    .lvFont(13, weight: .regular)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } else {
                            Text(item.promptSummary)
                                .lvFont(14.5, weight: .medium)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("Tap to reveal solution")
                                .lvFont(11.5, weight: .regular)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                            .fill(isFlipped ? statusColor.opacity(0.10) : LVPalette.surfaceSubtle(for: colorScheme))
                            .overlay(
                                RoundedRectangle(cornerRadius: LVRadius.choice, style: .continuous)
                                    .strokeBorder(
                                        isFlipped ? statusColor.opacity(0.45) : LVPalette.hairline(for: colorScheme),
                                        lineWidth: 1
                                    )
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Shared Capsule Action Button Style

public struct LVPrimaryPillButtonStyle: ButtonStyle {
    public let isGold: Bool
    @Environment(\.colorScheme) private var colorScheme

    public init(isGold: Bool = false) {
        self.isGold = isGold
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .lvFont(LVTypography.bodyAndDock, weight: .semibold)
            .foregroundStyle(isGold ? Color(.sRGB, red: 0.11, green: 0.08, blue: 0.01, opacity: 1) : Color.white)
            .padding(.horizontal, 22)
            .padding(.vertical, 11)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        isGold
                            ? LVPalette.goldButtonGradient(for: colorScheme)
                            : LVPalette.accentButtonGradient(for: colorScheme)
                    )
            )
            .shadow(
                color: (isGold ? LVPalette.gold(for: colorScheme) : LVPalette.sapphire(for: colorScheme)).opacity(0.32),
                radius: 10,
                y: 4
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(LVMotion.snappyPill, value: configuration.isPressed)
    }
}
