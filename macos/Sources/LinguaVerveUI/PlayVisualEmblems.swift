import SwiftUI
import LinguaVerveCore
#if os(macOS)
import AppKit
#endif

// MARK: - Silky Hover & Tactile Press Primitives (Zero-Jitter, Critically Damped)

/// Smooth micro-compression button style that feels responsive on both macOS clicks and iOS/iPadOS taps.
public struct SilkyTactileButtonStyle: ButtonStyle {
    public var pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.97) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .brightness(configuration.isPressed ? -0.025 : 0)
            .animation(.spring(response: 0.24, dampingFraction: 0.84), value: configuration.isPressed)
    }
}

/// Zero-jitter hover effect: outer hit-box never translates; inner visual gently blooms with a specular rim & soft shadow.
public struct SilkyHoverModifier: ViewModifier {
    public let cornerRadius: CGFloat
    public let glowColor: Color
    public let hoverScale: CGFloat
    public let showSheen: Bool
    public let isEnabled: Bool

    @State private var isHovered: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    public init(
        cornerRadius: CGFloat = 14,
        glowColor: Color = Color(red: 0.06, green: 0.65, blue: 0.91),
        hoverScale: CGFloat = 1.018,
        showSheen: Bool = true,
        isEnabled: Bool = true
    ) {
        self.cornerRadius = cornerRadius
        self.glowColor = glowColor
        self.hoverScale = hoverScale
        self.showSheen = showSheen
        self.isEnabled = isEnabled
    }

    public func body(content: Content) -> some View {
        let active = isEnabled && isHovered
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .overlay(
                Group {
                    if showSheen {
                        shape
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(colorScheme == .dark ? 0.09 : 0.26),
                                        glowColor.opacity(0.04),
                                        Color.clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .opacity(active ? 1 : 0)
                            .allowsHitTesting(false)
                    }
                }
            )
            .overlay(
                shape
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.34 : 0.65),
                                glowColor.opacity(0.45)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                    .opacity(active ? 1 : 0)
                    .allowsHitTesting(false)
            )
            .scaleEffect(active && !reduceMotion ? hoverScale : 1.0)
            .shadow(
                color: active ? glowColor.opacity(colorScheme == .dark ? 0.24 : 0.16) : .clear,
                radius: active ? 12 : 0,
                y: active ? 4 : 0
            )
            .animation(.spring(response: 0.36, dampingFraction: 0.86), value: active)
            .contentShape(shape)
            .onHover { hovering in
                guard isEnabled else { return }
                isHovered = hovering
                #if os(macOS)
                if hovering {
                    NSCursor.pointingHand.push()
                } else {
                    NSCursor.pop()
                }
                #endif
            }
            .onDisappear {
                #if os(macOS)
                if isHovered {
                    isHovered = false
                    NSCursor.pop()
                }
                #endif
            }
    }
}

public extension View {
    func silkyHover(
        cornerRadius: CGFloat = 14,
        glowColor: Color = Color(red: 0.06, green: 0.65, blue: 0.91),
        hoverScale: CGFloat = 1.018,
        showSheen: Bool = true,
        isEnabled: Bool = true
    ) -> some View {
        modifier(
            SilkyHoverModifier(
                cornerRadius: cornerRadius,
                glowColor: glowColor,
                hoverScale: hoverScale,
                showSheen: showSheen,
                isEnabled: isEnabled
            )
        )
    }

    func silkyTactile(pressedScale: CGFloat = 0.97) -> some View {
        buttonStyle(SilkyTactileButtonStyle(pressedScale: pressedScale))
    }
}

// MARK: - Playful Editorial Theme Tokens (Soft Eyes · High-Contrast Light & Dark)

public enum PlayPalette {
    public static func primaryColor(for tone: TopicAccentTone) -> Color {
        switch tone {
        case .emerald: return Color(red: 0.06, green: 0.72, blue: 0.51)
        case .teal:    return Color(red: 0.08, green: 0.72, blue: 0.65)
        case .sky:     return Color(red: 0.06, green: 0.65, blue: 0.91)
        case .royal:   return Color(red: 0.23, green: 0.51, blue: 0.96)
        case .gold:    return Color(red: 0.96, green: 0.62, blue: 0.04)
        case .rose:    return Color(red: 0.95, green: 0.25, blue: 0.37)
        }
    }

    public static func lipColor(for tone: TopicAccentTone) -> Color {
        switch tone {
        case .emerald: return Color(red: 0.02, green: 0.47, blue: 0.34)
        case .teal:    return Color(red: 0.06, green: 0.46, blue: 0.43)
        case .sky:     return Color(red: 0.01, green: 0.41, blue: 0.63)
        case .royal:   return Color(red: 0.11, green: 0.30, blue: 0.85)
        case .gold:    return Color(red: 0.71, green: 0.33, blue: 0.04)
        case .rose:    return Color(red: 0.75, green: 0.07, blue: 0.24)
        }
    }

    public static func bannerGradient(for tone: TopicAccentTone) -> LinearGradient {
        let start: Color
        let end: Color
        switch tone {
        case .emerald:
            start = Color(red: 0.02, green: 0.37, blue: 0.27)
            end   = Color(red: 0.02, green: 0.59, blue: 0.41)
        case .teal:
            start = Color(red: 0.07, green: 0.37, blue: 0.35)
            end   = Color(red: 0.05, green: 0.58, blue: 0.53)
        case .sky:
            start = Color(red: 0.03, green: 0.35, blue: 0.52)
            end   = Color(red: 0.01, green: 0.52, blue: 0.78)
        case .royal:
            start = Color(red: 0.12, green: 0.23, blue: 0.54)
            end   = Color(red: 0.15, green: 0.39, blue: 0.92)
        case .gold:
            start = Color(red: 0.57, green: 0.25, blue: 0.05)
            end   = Color(red: 0.85, green: 0.47, blue: 0.02)
        case .rose:
            start = Color(red: 0.62, green: 0.07, blue: 0.22)
            end   = Color(red: 0.88, green: 0.11, blue: 0.28)
        }
        return LinearGradient(colors: [start, end], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    public static func levelTone(for level: CEFRLevel) -> TopicAccentTone {
        switch level {
        case .A1: return .emerald
        case .A2: return .teal
        case .B1: return .sky
        case .B2: return .royal
        case .C1: return .gold
        case .C2: return .rose
        }
    }

    public static func readableSky(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.22, green: 0.74, blue: 0.97) : Color(red: 0.01, green: 0.41, blue: 0.63)
    }

    public static func readableEmerald(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.20, green: 0.83, blue: 0.60) : Color(red: 0.02, green: 0.47, blue: 0.34)
    }

    public static func readableAmber(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.98, green: 0.75, blue: 0.15) : Color(red: 0.71, green: 0.33, blue: 0.04)
    }

    public static func readableRose(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.98, green: 0.44, blue: 0.52) : Color(red: 0.75, green: 0.07, blue: 0.24)
    }

    public static func readableFocusLilac(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.75, green: 0.52, blue: 0.99) : Color(red: 0.49, green: 0.13, blue: 0.81)
    }

    public static func tierColor(for tier: LeagueTier) -> Color {
        switch tier {
        case .bronze:   return Color(red: 0.71, green: 0.33, blue: 0.04)
        case .silver:   return Color(red: 0.45, green: 0.52, blue: 0.60)
        case .gold:     return Color(red: 0.96, green: 0.62, blue: 0.04)
        case .sapphire: return Color(red: 0.15, green: 0.39, blue: 0.92)
        case .diamond:  return Color(red: 0.08, green: 0.72, blue: 0.65)
        }
    }
}

// MARK: - Bespoke Animated Streak Flame Emblem (Zero Emojis)

public struct AnimatedStreakFlameEmblem: View {
    public var size: CGFloat = 18
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse: Bool = false

    public init(size: CGFloat = 18) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            Image(systemName: "flame.fill")
                .font(.system(size: size, weight: .bold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(red: 0.98, green: 0.45, blue: 0.09), Color(red: 0.96, green: 0.62, blue: 0.04)],
                        startPoint: .bottom,
                        endPoint: .top
                    )
                )
                .scaleEffect(x: pulse ? 0.96 : 1.03, y: pulse ? 1.06 : 0.98, anchor: .bottom)

            Image(systemName: "flame.fill")
                .font(.system(size: size * 0.56, weight: .bold))
                .foregroundStyle(Color(red: 0.99, green: 0.88, blue: 0.28))
                .offset(y: size * 0.14)
                .scaleEffect(pulse ? 1.08 : 0.94, anchor: .bottom)
        }
        .frame(width: size, height: size)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

// MARK: - Bespoke XP Lightning Gem Emblem

public struct AnimatedXPGemEmblem: View {
    public var size: CGFloat = 17
    public init(size: CGFloat = 17) { self.size = size }

    public var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.96, green: 0.62, blue: 0.04).opacity(0.18))
                .frame(width: size * 1.15, height: size * 1.15)
            Image(systemName: "bolt.fill")
                .font(.system(size: size * 0.78, weight: .bold))
                .foregroundStyle(Color(red: 0.96, green: 0.62, blue: 0.04))
        }
        .frame(width: size * 1.15, height: size * 1.15)
    }
}

// MARK: - Original LinguaVerve Scholar Owl Companion (Vector SwiftUI)

public struct ScholarOwlCompanionView: View {
    public var size: CGFloat = 62
    public init(size: CGFloat = 62) { self.size = size }

    public var body: some View {
        ZStack {
            // Soft ambient shadow
            Ellipse()
                .fill(Color.secondary.opacity(0.18))
                .frame(width: size * 0.66, height: size * 0.14)
                .offset(y: size * 0.42)

            // Rounded sky body
            RoundedRectangle(cornerRadius: size * 0.34, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.06, green: 0.65, blue: 0.91), Color(red: 0.01, green: 0.52, blue: 0.78)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size * 0.66, height: size * 0.68)
                .offset(y: size * 0.04)

            // Soft belly highlight
            Ellipse()
                .fill(Color(red: 0.88, green: 0.95, blue: 0.99).opacity(0.92))
                .frame(width: size * 0.40, height: size * 0.34)
                .offset(y: size * 0.17)

            // Expressive Scholar Eyes
            HStack(spacing: size * 0.06) {
                owlEye
                owlEye
            }
            .offset(y: -size * 0.06)

            // Warm golden beak
            Image(systemName: "arrowtriangle.down.fill")
                .font(.system(size: size * 0.16))
                .foregroundStyle(Color(red: 0.96, green: 0.62, blue: 0.04))
                .offset(y: size * 0.05)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var owlEye: some View {
        ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: size * 0.21, height: size * 0.21)
            Circle()
                .fill(Color(red: 0.06, green: 0.09, blue: 0.16))
                .frame(width: size * 0.11, height: size * 0.11)
                .offset(x: size * 0.015)
            Circle()
                .fill(Color.white)
                .frame(width: size * 0.04, height: size * 0.04)
                .offset(x: size * 0.03, y: -size * 0.025)
        }
    }
}

// MARK: - 6 Bespoke Learner Crest Avatars

public struct PlayAvatarCrestView: View {
    public let avatarId: PlayAvatarID
    public var size: CGFloat = 32

    public init(avatarId: PlayAvatarID, size: CGFloat = 32) {
        self.avatarId = avatarId
        self.size = size
    }

    private var backgroundColor: Color {
        switch avatarId {
        case .owl:     return Color(red: 0.06, green: 0.65, blue: 0.91)
        case .bridge:  return Color(red: 0.92, green: 0.35, blue: 0.05)
        case .crown:   return Color(red: 0.85, green: 0.47, blue: 0.02)
        case .fox:     return Color(red: 0.06, green: 0.72, blue: 0.51)
        case .compass: return Color(red: 0.15, green: 0.39, blue: 0.92)
        case .feather: return Color(red: 0.88, green: 0.11, blue: 0.28)
        }
    }

    private var symbolName: String {
        switch avatarId {
        case .owl:     return "bird.fill"
        case .bridge:  return "building.columns.fill"
        case .crown:   return "crown.fill"
        case .fox:     return "pawprint.fill"
        case .compass: return "safari.fill"
        case .feather: return "pencil.and.outline"
        }
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(backgroundColor.gradient)
                .frame(width: size, height: size)
            Image(systemName: symbolName)
                .font(.system(size: size * 0.48, weight: .semibold))
                .foregroundStyle(.white)
        }
        .accessibilityLabel(avatarId.displayName)
    }
}

// MARK: - Fancy Animated Audio Sound-Orb & 0.75× Slow Controls

public struct FancyAudioOrbButton: View {
    public let text: String
    public var languageId: String = "german"
    public var showLabel: Bool = true
    public var includeSlowButton: Bool = true

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var audio = NativeAudioEngine.shared
    @State private var barPhase: Bool = false

    public init(text: String, languageId: String = "german", showLabel: Bool = true, includeSlowButton: Bool = true) {
        self.text = text
        self.languageId = languageId
        self.showLabel = showLabel
        self.includeSlowButton = includeSlowButton
    }

    private var isSpeakingThis: Bool {
        audio.currentlySpeakingText == text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var body: some View {
        HStack(spacing: 6) {
            Button {
                NativeAudioEngine.shared.speak(text, languageId: languageId, slow: false)
            } label: {
                HStack(spacing: 6) {
                    equalizerBars
                    if showLabel {
                        Text("Listen")
                            .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                    }
                }
                .padding(.horizontal, showLabel ? 11 : 8)
                .padding(.vertical, 6)
                .foregroundStyle(PlayPalette.readableSky(for: colorScheme))
                .background(
                    Capsule()
                        .fill(PlayPalette.readableSky(for: colorScheme).opacity(isSpeakingThis ? 0.22 : 0.13))
                        .overlay(
                            Capsule()
                                .strokeBorder(PlayPalette.readableSky(for: colorScheme).opacity(isSpeakingThis ? 0.65 : 0.30), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(SilkyTactileButtonStyle(pressedScale: 0.96))
            .silkyHover(cornerRadius: 999, glowColor: PlayPalette.readableSky(for: colorScheme), hoverScale: 1.03)
            .help("Listen at natural German speed")

            if includeSlowButton {
                Button {
                    NativeAudioEngine.shared.speak(text, languageId: languageId, slow: true)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "gauge.with.dots.needle.33percent")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("0.75×")
                            .scaledFont(size: 11.5, weight: .semibold, design: .monospaced)
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .foregroundStyle(.secondary)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(0.05))
                            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
                    )
                }
                .buttonStyle(SilkyTactileButtonStyle(pressedScale: 0.96))
                .silkyHover(cornerRadius: 999, glowColor: PlayPalette.readableSky(for: colorScheme), hoverScale: 1.03)
                .help("Listen slowly (0.75×)")
            }
        }
        .onChange(of: isSpeakingThis) { _, speaking in
            guard !reduceMotion else { return }
            if speaking {
                withAnimation(.easeInOut(duration: 0.45).repeatForever(autoreverses: true)) {
                    barPhase = true
                }
            } else {
                withAnimation(.easeOut(duration: 0.2)) {
                    barPhase = false
                }
            }
        }
    }

    private var equalizerBars: some View {
        let sky = PlayPalette.readableSky(for: colorScheme)
        return HStack(spacing: 2.5) {
            Capsule()
                .fill(sky)
                .frame(width: 2.6, height: isSpeakingThis && barPhase ? 12 : 6)
            Capsule()
                .fill(sky)
                .frame(width: 2.6, height: isSpeakingThis && barPhase ? 7 : 13)
            Capsule()
                .fill(sky)
                .frame(width: 2.6, height: isSpeakingThis && barPhase ? 13 : 8)
            Capsule()
                .fill(sky)
                .frame(width: 2.6, height: isSpeakingThis && barPhase ? 6 : 11)
        }
        .frame(width: 19, height: 15)
    }
}

// MARK: - Zero-Jitter Stationary-Hitbox 3D Stepping-Stone Medallion

public struct ZeroJitterMedallionButton: View {
    public let systemIcon: String
    public let tone: TopicAccentTone?
    public let isCompleted: Bool
    public let isActive: Bool
    public let isChest: Bool
    public let isClaimedChest: Bool
    public let action: () -> Void

    @State private var isHovered: Bool = false
    @State private var isPressed: Bool = false
    @State private var haloPulse: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        systemIcon: String,
        tone: TopicAccentTone?,
        isCompleted: Bool = false,
        isActive: Bool = false,
        isChest: Bool = false,
        isClaimedChest: Bool = false,
        action: @escaping () -> Void
    ) {
        self.systemIcon = systemIcon
        self.tone = tone
        self.isCompleted = isCompleted
        self.isActive = isActive
        self.isChest = isChest
        self.isClaimedChest = isClaimedChest
        self.action = action
    }

    private var resolvedFill: Color {
        if isChest {
            return isClaimedChest ? Color.secondary.opacity(0.18) : PlayPalette.primaryColor(for: .gold)
        }
        if isCompleted { return PlayPalette.primaryColor(for: .emerald) }
        if let tone { return PlayPalette.primaryColor(for: tone) }
        return Color.primary.opacity(0.08)
    }

    private var resolvedLip: Color {
        if isChest {
            return isClaimedChest ? Color.secondary.opacity(0.28) : PlayPalette.lipColor(for: .gold)
        }
        if isCompleted { return PlayPalette.lipColor(for: .emerald) }
        if let tone { return PlayPalette.lipColor(for: tone) }
        return Color.primary.opacity(0.16)
    }

    private var foregroundInk: Color {
        if isChest && isClaimedChest { return .secondary }
        if isCompleted || tone != nil || isChest { return .white }
        return .primary
    }

    public var body: some View {
        // Outer button hit-box NEVER translates on hover -> mathematically zero hover oscillation
        Button(action: action) {
            ZStack {
                // Soft breathing halo for the current "Up Next" medallion
                if isActive && !isChest {
                    Circle()
                        .strokeBorder(resolvedFill.opacity(haloPulse ? 0.16 : 0.45), lineWidth: 2.5)
                        .frame(width: haloPulse ? 68 : 61, height: haloPulse ? 68 : 61)
                        .allowsHitTesting(false)
                }

                // Stationary 3D base lip
                if isChest {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(resolvedLip)
                        .frame(width: 56, height: 56)
                        .offset(y: 4)
                } else {
                    Circle()
                        .fill(resolvedLip)
                        .frame(width: 56, height: 56)
                        .offset(y: 4)
                }

                // Inner gliding medallion face (only inner visual moves)
                Group {
                    if isChest {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(resolvedFill)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.white.opacity(isHovered ? 0.48 : 0.24), lineWidth: 1)
                            )
                    } else {
                        Circle()
                            .fill(resolvedFill)
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.white.opacity(isHovered ? 0.48 : 0.24), lineWidth: 1)
                            )
                    }
                }
                .frame(width: 56, height: 56)
                .overlay(
                    Image(systemName: systemIcon)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(foregroundInk)
                        .scaleEffect(isHovered && !reduceMotion ? 1.07 : 1.0)
                )
                .shadow(
                    color: resolvedFill.opacity(isHovered ? 0.44 : 0.22),
                    radius: isHovered ? 14 : 6,
                    y: isHovered ? 6 : 3
                )
                .offset(y: isPressed ? 3 : (isHovered && !reduceMotion ? -2 : 0))
            }
            .frame(width: 68, height: 68)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onAppear {
            guard isActive && !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.1).repeatForever(autoreverses: true)) {
                haloPulse = true
            }
        }
        .onHover { hovering in
            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                isHovered = hovering
            }
            #if os(macOS)
            if hovering {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
            #endif
        }
        .onDisappear {
            #if os(macOS)
            if isHovered {
                isHovered = false
                NSCursor.pop()
            }
            #endif
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        withAnimation(.easeOut(duration: 0.1)) { isPressed = true }
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) { isPressed = false }
                }
        )
    }
}

// MARK: - Bespoke Option A: Imperial Heraldic Crest Emblems (Bronze -> Diamond)

private struct HeraldicShieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.50, y: h * 0.13))
        p.addLine(to: CGPoint(x: w * 0.80, y: h * 0.25))
        p.addLine(to: CGPoint(x: w * 0.80, y: h * 0.53))
        p.addCurve(
            to: CGPoint(x: w * 0.50, y: h * 0.90),
            control1: CGPoint(x: w * 0.80, y: h * 0.70),
            control2: CGPoint(x: w * 0.66, y: h * 0.83)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.20, y: h * 0.53),
            control1: CGPoint(x: w * 0.34, y: h * 0.83),
            control2: CGPoint(x: w * 0.20, y: h * 0.70)
        )
        p.addLine(to: CGPoint(x: w * 0.20, y: h * 0.25))
        p.closeSubpath()
        return p
    }
}

private struct HeraldicInnerShieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.50, y: h * 0.21))
        p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.30))
        p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.52))
        p.addCurve(
            to: CGPoint(x: w * 0.50, y: h * 0.81),
            control1: CGPoint(x: w * 0.72, y: h * 0.65),
            control2: CGPoint(x: w * 0.61, y: h * 0.75)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.28, y: h * 0.52),
            control1: CGPoint(x: w * 0.39, y: h * 0.75),
            control2: CGPoint(x: w * 0.28, y: h * 0.65)
        )
        p.addLine(to: CGPoint(x: w * 0.28, y: h * 0.30))
        p.closeSubpath()
        return p
    }
}

private struct HeraldicWingsShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        // Left swept wing
        p.move(to: CGPoint(x: w * 0.20, y: h * 0.32))
        p.addLine(to: CGPoint(x: w * 0.04, y: h * 0.21))
        p.addLine(to: CGPoint(x: w * 0.10, y: h * 0.37))
        p.addLine(to: CGPoint(x: w * 0.05, y: h * 0.46))
        p.addLine(to: CGPoint(x: w * 0.20, y: h * 0.54))
        p.closeSubpath()
        // Right swept wing
        p.move(to: CGPoint(x: w * 0.80, y: h * 0.32))
        p.addLine(to: CGPoint(x: w * 0.96, y: h * 0.21))
        p.addLine(to: CGPoint(x: w * 0.90, y: h * 0.37))
        p.addLine(to: CGPoint(x: w * 0.95, y: h * 0.46))
        p.addLine(to: CGPoint(x: w * 0.80, y: h * 0.54))
        p.closeSubpath()
        return p
    }
}

private struct HeraldicLaurelShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.20, y: h * 0.63))
        p.addCurve(
            to: CGPoint(x: w * 0.20, y: h * 0.27),
            control1: CGPoint(x: w * 0.09, y: h * 0.53),
            control2: CGPoint(x: w * 0.09, y: h * 0.35)
        )
        p.move(to: CGPoint(x: w * 0.80, y: h * 0.63))
        p.addCurve(
            to: CGPoint(x: w * 0.80, y: h * 0.27),
            control1: CGPoint(x: w * 0.91, y: h * 0.53),
            control2: CGPoint(x: w * 0.91, y: h * 0.35)
        )
        return p
    }
}

private struct HeraldicCrownShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.33, y: h * 0.19))
        p.addLine(to: CGPoint(x: w * 0.39, y: h * 0.07))
        p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.14))
        p.addLine(to: CGPoint(x: w * 0.61, y: h * 0.07))
        p.addLine(to: CGPoint(x: w * 0.67, y: h * 0.19))
        p.closeSubpath()
        return p
    }
}

private struct HeraldicDiamondGemShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.50, y: h * 0.30))
        p.addLine(to: CGPoint(x: w * 0.67, y: h * 0.48))
        p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.72))
        p.addLine(to: CGPoint(x: w * 0.33, y: h * 0.48))
        p.closeSubpath()
        return p
    }
}

private struct HeraldicHexGemShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.50, y: h * 0.28))
        p.addLine(to: CGPoint(x: w * 0.66, y: h * 0.39))
        p.addLine(to: CGPoint(x: w * 0.66, y: h * 0.60))
        p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.72))
        p.addLine(to: CGPoint(x: w * 0.34, y: h * 0.60))
        p.addLine(to: CGPoint(x: w * 0.34, y: h * 0.39))
        p.closeSubpath()
        return p
    }
}

public extension LeagueTier {
    var crestSubtitle: String {
        switch self {
        case .bronze:   return "Ember Shield"
        case .silver:   return "Laurel Crest"
        case .gold:     return "Winged Crown"
        case .sapphire: return "Royal Prism"
        case .diamond:  return "Celestial Apex"
        }
    }
}

public struct LeagueTierTrophyEmblem: View {
    public let tier: LeagueTier
    public var size: CGFloat = 52
    public var isHighlighted: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shimmerPhase: CGFloat = -1.2
    @State private var sparklePulse: Bool = false

    public init(tier: LeagueTier, size: CGFloat = 52, isHighlighted: Bool = true) {
        self.tier = tier
        self.size = size
        self.isHighlighted = isHighlighted
    }

    private var palette: (highlight: Color, mid: Color, deep: Color, glow: Color, rim: Color) {
        switch tier {
        case .bronze:
            return (
                highlight: Color(red: 0.97, green: 0.76, blue: 0.59),
                mid:       Color(red: 0.79, green: 0.42, blue: 0.17),
                deep:      Color(red: 0.42, green: 0.18, blue: 0.05),
                glow:      Color(red: 0.92, green: 0.55, blue: 0.30),
                rim:       Color(red: 1.00, green: 0.85, blue: 0.72)
            )
        case .silver:
            return (
                highlight: Color(red: 1.00, green: 1.00, blue: 1.00),
                mid:       Color(red: 0.60, green: 0.66, blue: 0.73),
                deep:      Color(red: 0.28, green: 0.33, blue: 0.41),
                glow:      Color(red: 0.80, green: 0.85, blue: 0.91),
                rim:       Color(red: 0.97, green: 0.98, blue: 1.00)
            )
        case .gold:
            return (
                highlight: Color(red: 1.00, green: 0.94, blue: 0.54),
                mid:       Color(red: 0.96, green: 0.62, blue: 0.04),
                deep:      Color(red: 0.57, green: 0.25, blue: 0.05),
                glow:      Color(red: 0.98, green: 0.75, blue: 0.14),
                rim:       Color(red: 1.00, green: 0.98, blue: 0.76)
            )
        case .sapphire:
            return (
                highlight: Color(red: 0.58, green: 0.77, blue: 0.99),
                mid:       Color(red: 0.15, green: 0.39, blue: 0.92),
                deep:      Color(red: 0.12, green: 0.23, blue: 0.54),
                glow:      Color(red: 0.23, green: 0.51, blue: 0.96),
                rim:       Color(red: 0.75, green: 0.86, blue: 1.00)
            )
        case .diamond:
            return (
                highlight: Color(red: 0.88, green: 0.95, blue: 1.00),
                mid:       Color(red: 0.22, green: 0.74, blue: 0.97),
                deep:      Color(red: 0.51, green: 0.55, blue: 0.97),
                glow:      Color(red: 0.22, green: 0.74, blue: 0.97),
                rim:       Color.white
            )
        }
    }

    public var body: some View {
        let p = palette
        let grad = LinearGradient(colors: [p.highlight, p.mid, p.deep], startPoint: .topLeading, endPoint: .bottomTrailing)

        ZStack {
            // Soft collector aura behind active/hovered crest
            if isHighlighted {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [p.glow.opacity(0.42), p.glow.opacity(0.0)],
                            center: .center,
                            startRadius: size * 0.05,
                            endRadius: size * 0.64
                        )
                    )
                    .frame(width: size * 1.28, height: size * 1.28)
                    .scaleEffect(sparklePulse ? 1.07 : 0.95)
            }

            // Tier-specific flanking ornament: Laurel (Silver) or Swept Wings (Gold, Sapphire, Diamond)
            if tier == .silver {
                HeraldicLaurelShape()
                    .stroke(p.rim.opacity(0.85), style: StrokeStyle(lineWidth: max(2.0, size * 0.055), lineCap: .round))
                    .frame(width: size, height: size)
            } else if tier == .gold || tier == .sapphire || tier == .diamond {
                HeraldicWingsShape()
                    .fill(grad)
                    .opacity(0.92)
                    .frame(width: size, height: size)
            }

            // Royal Crown above Gold & Diamond shields
            if tier == .gold || tier == .diamond {
                HeraldicCrownShape()
                    .fill(LinearGradient(colors: [p.rim, p.highlight], startPoint: .top, endPoint: .bottom))
                    .overlay(HeraldicCrownShape().stroke(p.deep.opacity(0.45), lineWidth: max(0.6, size * 0.015)))
                    .frame(width: size, height: size)
            }

            // Main Heraldic Shield Body with Specular Shimmer
            HeraldicShieldShape()
                .fill(grad)
                .overlay(
                    HeraldicShieldShape()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.36), Color.clear, Color.clear],
                                startPoint: .topLeading,
                                endPoint: .center
                            )
                        )
                )
                .overlay(
                    Group {
                        if isHighlighted && !reduceMotion {
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [.clear, Color.white.opacity(0.55), .clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .rotationEffect(.degrees(26))
                                .offset(x: shimmerPhase * size)
                                .mask(HeraldicShieldShape())
                        }
                    }
                )
                .overlay(
                    HeraldicShieldShape()
                        .stroke(p.rim.opacity(isHighlighted ? 0.90 : 0.45), lineWidth: max(1.0, size * 0.03))
                )
                .frame(width: size, height: size)
                .shadow(color: p.deep.opacity(0.48), radius: 5, y: 3)

            // Recessed Inner Shield Plate
            HeraldicInnerShieldShape()
                .fill(Color.black.opacity(0.22))
                .overlay(
                    HeraldicInnerShieldShape()
                        .stroke(Color.white.opacity(0.28), lineWidth: max(0.6, size * 0.014))
                )
                .frame(width: size, height: size)

            // Evolving Centerpiece Jewel / Emblem
            centerpieceView(palette: p)

            // Floating 4-point Sparkle on Diamond / Highlighted crests
            if isHighlighted && size >= 34 && (tier == .diamond || tier == .gold) {
                Image(systemName: "sparkle")
                    .font(.system(size: size * 0.18, weight: .bold))
                    .foregroundStyle(.white)
                    .offset(x: size * 0.36, y: -size * 0.32)
                    .scaleEffect(sparklePulse ? 1.18 : 0.78)
                    .opacity(sparklePulse ? 1.0 : 0.45)
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            guard isHighlighted && !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                sparklePulse = true
            }
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: false)) {
                shimmerPhase = 1.4
            }
        }
    }

    @ViewBuilder
    private func centerpieceView(palette p: (highlight: Color, mid: Color, deep: Color, glow: Color, rim: Color)) -> some View {
        switch tier {
        case .bronze:
            Image(systemName: "flame.fill")
                .font(.system(size: size * 0.28, weight: .bold))
                .foregroundStyle(
                    LinearGradient(colors: [.white, Color(red: 1.0, green: 0.85, blue: 0.50)], startPoint: .top, endPoint: .bottom)
                )
                .offset(y: size * 0.01)

        case .silver:
            Image(systemName: "star.fill")
                .font(.system(size: size * 0.27, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: p.deep.opacity(0.45), radius: 2, y: 1)

        case .gold:
            HeraldicDiamondGemShape()
                .fill(LinearGradient(colors: [.white, Color(red: 1.0, green: 0.96, blue: 0.72)], startPoint: .top, endPoint: .bottom))
                .frame(width: size, height: size)

        case .sapphire:
            HeraldicHexGemShape()
                .fill(LinearGradient(colors: [Color(red: 0.88, green: 0.95, blue: 1.0), p.mid], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(HeraldicHexGemShape().stroke(.white.opacity(0.85), lineWidth: max(0.8, size * 0.02)))
                .frame(width: size, height: size)

        case .diamond:
            HeraldicDiamondGemShape()
                .fill(LinearGradient(colors: [.white, Color(red: 0.73, green: 0.90, blue: 0.99)], startPoint: .top, endPoint: .bottom))
                .overlay(HeraldicDiamondGemShape().stroke(.white, lineWidth: max(0.8, size * 0.02)))
                .frame(width: size, height: size)
        }
    }
}

// MARK: - Option B: Celestial Constellation & Orbital Nodes (Roadmap Path)

/// Seamless architectural dot-grid & localized active-node ambient glow that matches the macOS GoldenGate surface.
public struct CelestialStarfieldBackdrop: View {
    public let activeCenter: CGPoint?
    public let accentColor: Color

    @Environment(\.colorScheme) private var colorScheme

    public init(activeCenter: CGPoint? = nil, accentColor: Color = Color(red: 0.20, green: 0.83, blue: 0.60)) {
        self.activeCenter = activeCenter
        self.accentColor = accentColor
    }

    public var body: some View {
        ZStack {
            // Harmonized subtle surface tint (blends seamlessly with GoldenGate card, zero harsh navy seam)
            (colorScheme == .dark
                ? Color.black.opacity(0.16)
                : Color.black.opacity(0.015))

            // Localized ambient glow anchored directly behind the active orbital node
            if let center = activeCenter {
                GeometryReader { geo in
                    let unit = UnitPoint(
                        x: max(0.05, min(0.95, center.x / max(1, geo.size.width))),
                        y: max(0.05, min(0.95, center.y / max(1, geo.size.height)))
                    )
                    RadialGradient(
                        colors: [
                            accentColor.opacity(colorScheme == .dark ? 0.14 : 0.09),
                            Color(red: 0.22, green: 0.74, blue: 0.97).opacity(colorScheme == .dark ? 0.05 : 0.03),
                            .clear
                        ],
                        center: unit,
                        startRadius: 6,
                        endRadius: 210
                    )
                }
            }

            // Ultra-fine architectural 24pt dot-grid (subtle depth without visual noise)
            Canvas { context, size in
                let spacing: CGFloat = 24
                let dotColor = colorScheme == .dark
                    ? Color.white.opacity(0.042)
                    : Color.black.opacity(0.045)
                var y: CGFloat = 14
                while y < size.height {
                    var x: CGFloat = 14
                    while x < size.width {
                        let rect = CGRect(x: x - 0.75, y: y - 0.75, width: 1.5, height: 1.5)
                        context.fill(Path(ellipseIn: rect), with: .color(dotColor))
                        x += spacing
                    }
                    y += spacing
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Smooth cubic Bézier star-map filament, waypoint stars, and animated shooting comet spark connecting lesson nodes.
public struct CelestialConstellationTrack: View {
    public let nodeCenters: [CGPoint]
    /// Index of the furthest reached/active node (segments `0..<activeNodeIndex` are illuminated).
    public let activeNodeIndex: Int
    public let accentEmerald: Color
    public let accentSky: Color

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        nodeCenters: [CGPoint],
        activeNodeIndex: Int,
        accentEmerald: Color = Color(red: 0.20, green: 0.83, blue: 0.60),
        accentSky: Color = Color(red: 0.22, green: 0.74, blue: 0.97)
    ) {
        self.nodeCenters = nodeCenters
        self.activeNodeIndex = activeNodeIndex
        self.accentEmerald = accentEmerald
        self.accentSky = accentSky
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            // 1. Static 72-node Cubic Bézier Filament + Waypoint Stars (rendered ONCE, zero 60fps Canvas redraws!)
            Canvas { context, _ in
                guard nodeCenters.count >= 2 else { return }

                let fullPath = Self.cubicSplinePath(through: nodeCenters)
                let baseColor = colorScheme == .dark
                    ? Color.white.opacity(0.16)
                    : Color.black.opacity(0.16)
                context.stroke(
                    fullPath,
                    with: .color(baseColor),
                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round, dash: [4, 7])
                )

                let litEnd = min(max(0, activeNodeIndex), nodeCenters.count - 1)
                if litEnd > 0 {
                    let activePoints = Array(nodeCenters.prefix(litEnd + 1))
                    let activePath = Self.cubicSplinePath(through: activePoints)
                    let topY = activePoints.first?.y ?? 0
                    let botY = activePoints.last?.y ?? 100
                    let grad = Gradient(colors: [accentEmerald, accentSky])
                    let shading = GraphicsContext.Shading.linearGradient(
                        grad,
                        startPoint: CGPoint(x: 0, y: topY),
                        endPoint: CGPoint(x: 0, y: botY)
                    )

                    context.stroke(
                        activePath,
                        with: .color(accentSky.opacity(colorScheme == .dark ? 0.22 : 0.16)),
                        style: StrokeStyle(lineWidth: 7.5, lineCap: .round)
                    )
                    context.stroke(
                        activePath,
                        with: shading,
                        style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
                    )
                }

                for i in 0..<(nodeCenters.count - 1) {
                    let mid = Self.cubicPoint(from: nodeCenters[i], to: nodeCenters[i + 1], t: 0.5)
                    let isLit = i < litEnd
                    if isLit {
                        let haloRect = CGRect(x: mid.x - 7, y: mid.y - 7, width: 14, height: 14)
                        context.fill(Path(ellipseIn: haloRect), with: .color(accentSky.opacity(0.28)))
                        let starRect = CGRect(x: mid.x - 3.3, y: mid.y - 3.3, width: 6.6, height: 6.6)
                        context.fill(Path(ellipseIn: starRect), with: .color(Color(red: 0.56, green: 0.87, blue: 1.0)))
                    } else {
                        let dimRect = CGRect(x: mid.x - 2.1, y: mid.y - 2.1, width: 4.2, height: 4.2)
                        context.fill(Path(ellipseIn: dimRect), with: .color(baseColor))
                    }
                }
            }

            // 2. Ultra-lightweight Comet Spark Overlay (moves 1 tiny SwiftUI Circle — zero full-canvas rasterization!)
            if !reduceMotion && nodeCenters.count >= 2 {
                let litEnd = min(max(0, activeNodeIndex), nodeCenters.count - 1)
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                    let tNow = timeline.date.timeIntervalSinceReferenceDate
                    if litEnd > 0 {
                        let cycleSeconds: Double = max(1.8, Double(litEnd) * 0.65)
                        let rawProgress = tNow.truncatingRemainder(dividingBy: cycleSeconds) / cycleSeconds
                        let headDist = rawProgress * Double(litEnd)
                        let segIdx = min(litEnd - 1, max(0, Int(floor(headDist))))
                        let localT = CGFloat(headDist - Double(segIdx))
                        let pt = Self.cubicPoint(from: nodeCenters[segIdx], to: nodeCenters[segIdx + 1], t: localT)

                        ZStack {
                            Circle()
                                .fill(accentSky.opacity(0.38))
                                .frame(width: 16, height: 16)
                            Circle()
                                .fill(Color(red: 0.88, green: 0.96, blue: 1.0))
                                .frame(width: 6.4, height: 6.4)
                        }
                        .position(x: pt.x, y: pt.y)
                    } else {
                        let cycleSeconds: Double = 2.6
                        let rawT = tNow.truncatingRemainder(dividingBy: cycleSeconds) / cycleSeconds
                        let pt = Self.cubicPoint(from: nodeCenters[0], to: nodeCenters[1], t: CGFloat(rawT))
                        let fade = sin(rawT * .pi)

                        ZStack {
                            Circle()
                                .fill(accentEmerald.opacity(0.28 * fade))
                                .frame(width: 12, height: 12)
                            Circle()
                                .fill(accentEmerald.opacity(0.85 * fade))
                                .frame(width: 4.4, height: 4.4)
                        }
                        .position(x: pt.x, y: pt.y)
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    private static func cubicSplinePath(through points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for i in 0..<(points.count - 1) {
            let p0 = points[i]
            let p1 = points[i + 1]
            let midY = (p0.y + p1.y) / 2
            path.addCurve(
                to: p1,
                control1: CGPoint(x: p0.x, y: midY),
                control2: CGPoint(x: p1.x, y: midY)
            )
        }
        return path
    }

    private static func cubicPoint(from p0: CGPoint, to p1: CGPoint, t: CGFloat) -> CGPoint {
        let midY = (p0.y + p1.y) / 2
        let c1 = CGPoint(x: p0.x, y: midY)
        let c2 = CGPoint(x: p1.x, y: midY)
        let u = 1 - t
        let tt = t * t
        let uu = u * u
        let uuu = uu * u
        let ttt = tt * t

        let x = uuu * p0.x + 3 * uu * t * c1.x + 3 * u * tt * c2.x + ttt * p1.x
        let y = uuu * p0.y + 3 * uu * t * c1.y + 3 * u * tt * c2.y + ttt * p1.y
        return CGPoint(x: x, y: y)
    }
}

/// Orbital star medallion with twin counter-rotating astrolabe rings for active lessons,
/// luminous emerald star for mastered lessons, and frosted slate lock for locked lessons.
public struct CelestialOrbitalNodeButton: View {
    public let systemIcon: String
    public let isAudioEqualizer: Bool
    public let isCompleted: Bool
    public let isActive: Bool
    public let isUnlocked: Bool
    public let isChest: Bool
    public let isClaimedChest: Bool
    public let completedSubSteps: Int
    public let totalSubSteps: Int
    public let action: () -> Void

    @State private var isHovered: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        systemIcon: String,
        isAudioEqualizer: Bool = false,
        isCompleted: Bool,
        isActive: Bool,
        isUnlocked: Bool,
        isChest: Bool = false,
        isClaimedChest: Bool = false,
        completedSubSteps: Int = 0,
        totalSubSteps: Int = 3,
        action: @escaping () -> Void
    ) {
        self.systemIcon = systemIcon
        self.isAudioEqualizer = isAudioEqualizer
        self.isCompleted = isCompleted
        self.isActive = isActive
        self.isUnlocked = isUnlocked
        self.isChest = isChest
        self.isClaimedChest = isClaimedChest
        self.completedSubSteps = completedSubSteps
        self.totalSubSteps = max(1, totalSubSteps)
        self.action = action
    }

    public var body: some View {
        let sky = Color(red: 0.22, green: 0.74, blue: 0.97)
        let emerald = Color(red: 0.20, green: 0.83, blue: 0.60)
        let gold = Color(red: 0.96, green: 0.62, blue: 0.04)
        let isGoldActive = isChest && isUnlocked && !isClaimedChest

        Button(action: action) {
            ZStack {
                // Floating bobbing START / CLAIM beacon above the active orb
                if isActive || isGoldActive {
                    CelestialStartBeacon(
                        title: isGoldActive ? "CLAIM" : "START",
                        accent: isGoldActive ? gold : emerald
                    )
                    .offset(y: -58)
                    .allowsHitTesting(false)
                }

                // Active twin counter-rotating astrolabe orbital rings + soft volumetric bloom
                if isActive || isGoldActive {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    (isGoldActive ? gold : emerald).opacity(colorScheme == .dark ? 0.34 : 0.22),
                                    (isGoldActive ? gold : sky).opacity(0.10),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 14,
                                endRadius: 52
                            )
                        )
                        .frame(width: 104, height: 104)
                        .allowsHitTesting(false)

                    TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { timeline in
                        let t = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
                        let cwAngle = Angle.degrees((t * 28).truncatingRemainder(dividingBy: 360))
                        let ccwAngle = Angle.degrees((-t * 54).truncatingRemainder(dividingBy: 360))

                        ZStack {
                            Circle()
                                .stroke(
                                    (isGoldActive ? gold : sky).opacity(0.60),
                                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [4.5, 5])
                                )
                                .frame(width: 76, height: 76)
                                .rotationEffect(cwAngle)

                            Circle()
                                .trim(from: 0.0, to: 0.34)
                                .stroke(
                                    LinearGradient(
                                        colors: [
                                            (isGoldActive ? Color(red: 0.99, green: 0.83, blue: 0.30) : emerald).opacity(0.90),
                                            (isGoldActive ? gold : sky).opacity(0.18)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ),
                                    style: StrokeStyle(lineWidth: 1.7, lineCap: .round)
                                )
                                .frame(width: 90, height: 90)
                                .rotationEffect(ccwAngle)

                            Circle()
                                .trim(from: 0.54, to: 0.72)
                                .stroke(
                                    (isGoldActive ? gold : sky).opacity(0.48),
                                    style: StrokeStyle(lineWidth: 1.3, lineCap: .round)
                                )
                                .frame(width: 90, height: 90)
                                .rotationEffect(ccwAngle)
                        }
                    }
                    .allowsHitTesting(false)
                }

                // Concentric outer sub-lesson progress ring surrounding every unlocked playable medallion (1/3 -> 2/3 -> 3/3 Gold)
                if isUnlocked && !isChest {
                    let fraction = min(1.0, max(0.0, CGFloat(completedSubSteps) / CGFloat(totalSubSteps)))
                    let isGoldMastered = completedSubSteps >= totalSubSteps
                    let champagneGold = Color(red: 0.94, green: 0.75, blue: 0.27)
                    let ringColor: Color = isGoldMastered
                        ? champagneGold
                        : (completedSubSteps >= 2 ? emerald : sky)

                    ZStack {
                        Circle()
                            .stroke(
                                Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.12),
                                lineWidth: 4.5
                            )
                            .frame(width: 72, height: 72)

                        if fraction > 0 {
                            Circle()
                                .trim(from: 0.0, to: fraction)
                                .stroke(
                                    ringColor,
                                    style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                                )
                                .frame(width: 72, height: 72)
                                .rotationEffect(.degrees(-90))
                                .shadow(
                                    color: isGoldMastered ? champagneGold.opacity(0.55) : ringColor.opacity(0.32),
                                    radius: isGoldMastered ? 7 : 3
                                )
                                .animation(.spring(response: 0.45, dampingFraction: 0.82), value: completedSubSteps)
                        }
                    }
                    .allowsHitTesting(false)
                }

                // Core orb
                orbBody(isGoldActive: isGoldActive, sky: sky, emerald: emerald, gold: gold)
                    .scaleEffect(isHovered ? 1.09 : 1.0)
                    .animation(.spring(response: 0.30, dampingFraction: 0.78), value: isHovered)
            }
            .frame(width: 74, height: 74)
            .contentShape(Circle())
        }
        .silkyTactile(pressedScale: 0.93)
        .onHover { hovering in
            isHovered = hovering
            #if os(macOS)
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            #endif
        }
        .onDisappear {
            #if os(macOS)
            if isHovered {
                isHovered = false
                NSCursor.pop()
            }
            #endif
        }
    }

    @ViewBuilder
    private func orbBody(isGoldActive: Bool, sky: Color, emerald: Color, gold: Color) -> some View {
        if isGoldActive {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.99, green: 0.90, blue: 0.54),
                                gold,
                                Color(red: 0.57, green: 0.25, blue: 0.05)
                            ],
                            center: UnitPoint(x: 0.32, y: 0.26),
                            startRadius: 2,
                            endRadius: 34
                        )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Color(red: 1.0, green: 0.95, blue: 0.75).opacity(0.88), lineWidth: 1.6)
                    )
                    .shadow(color: gold.opacity(0.50), radius: 14, y: 2)
                    .frame(width: 62, height: 62)

                Image(systemName: "gift.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
            }
        } else if isActive {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.43, green: 0.91, blue: 0.72),
                                Color(red: 0.05, green: 0.58, blue: 0.53),
                                Color(red: 0.02, green: 0.31, blue: 0.23)
                            ],
                            center: UnitPoint(x: 0.30, y: 0.26),
                            startRadius: 2,
                            endRadius: 36
                        )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Color(red: 0.65, green: 0.95, blue: 0.82), lineWidth: 1.6)
                    )
                    .shadow(color: emerald.opacity(0.48), radius: 14, y: 2)
                    .frame(width: 62, height: 62)

                if isAudioEqualizer && !reduceMotion {
                    celestialEqualizerBars
                } else {
                    Image(systemName: systemIcon)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        } else if isCompleted || isClaimedChest {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.20, green: 0.83, blue: 0.60),
                                Color(red: 0.02, green: 0.37, blue: 0.27)
                            ],
                            center: UnitPoint(x: 0.32, y: 0.28),
                            startRadius: 2,
                            endRadius: 30
                        )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Color(red: 0.65, green: 0.95, blue: 0.82).opacity(0.68), lineWidth: 1.5)
                    )
                    .shadow(color: emerald.opacity(0.32), radius: 10, y: 2)
                    .frame(width: 54, height: 54)

                Image(systemName: "checkmark")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(.white)
            }
        } else {
            ZStack {
                // Sleek dark-glass 3D-rimmed locked medallion showing the real activity icon
                Circle()
                    .fill(
                        colorScheme == .dark
                            ? Color(red: 0.145, green: 0.160, blue: 0.190)
                            : Color(red: 0.92, green: 0.94, blue: 0.96)
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(
                                colorScheme == .dark
                                    ? Color.white.opacity(0.15)
                                    : Color.black.opacity(0.14),
                                lineWidth: 1.3
                            )
                    )
                    .shadow(
                        color: colorScheme == .dark ? Color.black.opacity(0.50) : Color.black.opacity(0.10),
                        radius: 0,
                        y: 3.5
                    )
                    .frame(width: 50, height: 50)

                Image(systemName: systemIcon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.secondary.opacity(0.78))
            }
        }
    }

    private var celestialEqualizerBars: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(0..<4, id: \.self) { i in
                    let phase = t * 5.2 + Double(i) * 1.1
                    let h = 7.5 + (sin(phase) * 0.5 + 0.5) * 13.5
                    Capsule()
                        .fill(.white)
                        .frame(width: 3.1, height: h)
                }
            }
            .frame(height: 22)
        }
    }
}

/// Floating bobbing START / CLAIM / JUMP HERE? tooltip pill anchored above an orbital medallion.
public struct CelestialStartBeacon: View {
    public let title: String
    public let accent: Color
    public let animateFloat: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var floatUp: Bool = false

    public init(title: String, accent: Color, animateFloat: Bool = true) {
        self.title = title
        self.accent = accent
        self.animateFloat = animateFloat
    }

    public var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .scaledFont(size: 10.5, weight: .heavy, design: .rounded)
                .tracking(1.1)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(colorScheme == .dark ? Color(red: 0.08, green: 0.10, blue: 0.13) : Color.white)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(accent.opacity(0.60), lineWidth: 1.3)
                        )
                        .shadow(color: accent.opacity(0.28), radius: 10, y: 3)
                        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.12), radius: 8, y: 4)
                )

            // Crisp downward pointer triangle
            BeaconPointerTriangle()
                .fill(accent.opacity(0.65))
                .frame(width: 10, height: 5)
                .offset(y: -0.5)
        }
        .offset(y: floatUp ? -4.5 : 0)
        .onAppear {
            guard animateFloat && !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                floatUp = true
            }
        }
    }
}

/// Option B: Glowing in-path Fast-Forward ("JUMP HERE?") checkpoint orb at the start of locked topics.
public struct CelestialJumpAheadNodeButton: View {
    public let accentColor: Color
    public let action: () -> Void

    @State private var isHovered: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    public init(accentColor: Color, action: @escaping () -> Void) {
        self.accentColor = accentColor
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                CelestialStartBeacon(title: "JUMP HERE?", accent: accentColor, animateFloat: false)
                    .offset(y: -54)
                    .allowsHitTesting(false)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [accentColor.opacity(colorScheme == .dark ? 0.30 : 0.20), .clear],
                            center: .center,
                            startRadius: 10,
                            endRadius: 42
                        )
                    )
                    .frame(width: 84, height: 84)
                    .allowsHitTesting(false)

                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    accentColor.opacity(0.95),
                                    accentColor.opacity(0.72)
                                ],
                                center: UnitPoint(x: 0.32, y: 0.26),
                                startRadius: 2,
                                endRadius: 32
                            )
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.68), lineWidth: 1.5)
                        )
                        .shadow(color: accentColor.opacity(0.48), radius: 14, y: 2)
                        .shadow(color: Color.black.opacity(0.42), radius: 0, y: 3.5)
                        .frame(width: 58, height: 58)

                    Image(systemName: "forward.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                }
                .scaleEffect(isHovered ? 1.09 : 1.0)
                .animation(.spring(response: 0.30, dampingFraction: 0.78), value: isHovered)
            }
            .frame(width: 72, height: 72)
            .contentShape(Circle())
        }
        .silkyTactile(pressedScale: 0.93)
        .onHover { hovering in
            isHovered = hovering
            #if os(macOS)
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            #endif
        }
        .onDisappear {
            #if os(macOS)
            if isHovered {
                isHovered = false
                NSCursor.pop()
            }
            #endif
        }
    }
}

/// Option B: Sticky Apple-Glass Floating Island Header that morphs accent dot, border, and title as you scroll topics.
public struct CelestialFrostedIslandHeader: View {
    public let kicker: String
    public let title: String
    public let subtitle: String
    public let progressBadge: String
    public let accentColor: Color
    public let progressFraction: Double
    public let onOpenGuidebook: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    public init(
        kicker: String,
        title: String,
        subtitle: String,
        progressBadge: String,
        accentColor: Color,
        progressFraction: Double,
        onOpenGuidebook: @escaping () -> Void
    ) {
        self.kicker = kicker
        self.title = title
        self.subtitle = subtitle
        self.progressBadge = progressBadge
        self.accentColor = accentColor
        self.progressFraction = progressFraction
        self.onOpenGuidebook = onOpenGuidebook
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                // Glowing morphing topic accent dot
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(0.28))
                        .frame(width: 22, height: 22)
                    Circle()
                        .fill(accentColor)
                        .frame(width: 10, height: 10)
                        .shadow(color: accentColor.opacity(0.85), radius: 6)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(kicker)
                            .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(.secondary)
                        Text(progressBadge)
                            .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(accentColor)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule()
                                    .fill(accentColor.opacity(colorScheme == .dark ? 0.16 : 0.12))
                            )
                    }

                    Text(title)
                        .scaledFont(size: 16, weight: .bold, design: .rounded)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .contentTransition(.opacity)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button(action: onOpenGuidebook) {
                    HStack(spacing: 5) {
                        Image(systemName: "book.closed.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("Guidebook")
                            .scaledFont(size: 12, weight: .bold, design: .rounded)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7.5)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.06))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.12), lineWidth: 1)
                            )
                    )
                    .silkyHover(cornerRadius: 10, glowColor: accentColor, hoverScale: 1.03)
                }
                .silkyTactile(pressedScale: 0.96)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)

            // Hairline topic progress bar at bottom edge of the glass island
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color.primary.opacity(0.06))
                    Rectangle()
                        .fill(accentColor)
                        .frame(width: geo.size.width * max(0, min(1, progressFraction)))
                }
            }
            .frame(height: 2.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    colorScheme == .dark
                        ? Color(red: 0.09, green: 0.105, blue: 0.13).opacity(0.94)
                        : Color.white.opacity(0.95)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(accentColor.opacity(colorScheme == .dark ? 0.42 : 0.34), lineWidth: 1.1)
                )
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.36 : 0.10), radius: 14, y: 5)
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: title)
        .animation(.easeInOut(duration: 0.35), value: accentColor)
    }
}

/// Option B: Luminous Chapter Gate pill bridging topics directly on the unbroken constellation curve.
public struct CelestialChapterGatePill: View {
    public let topicNumber: Int
    public let title: String
    public let isUnlocked: Bool
    public let accentColor: Color

    @Environment(\.colorScheme) private var colorScheme

    public init(topicNumber: Int, title: String, isUnlocked: Bool, accentColor: Color) {
        self.topicNumber = topicNumber
        self.title = title
        self.isUnlocked = isUnlocked
        self.accentColor = accentColor
    }

    public var body: some View {
        HStack(spacing: 7) {
            Image(systemName: isUnlocked ? "sparkle" : "lock.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(accentColor)

            Text("TOPIC \(topicNumber)")
                .scaledFont(size: 10, weight: .bold, design: .monospaced)
                .foregroundStyle(accentColor)

            Text("·")
                .foregroundStyle(.secondary)

            Text(title)
                .scaledFont(size: 11.5, weight: .bold, design: .rounded)
                .foregroundStyle(isUnlocked ? Color.primary : Color.primary.opacity(0.78))
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6.5)
        .background(
            Capsule()
                .fill(colorScheme == .dark ? Color(red: 0.095, green: 0.110, blue: 0.138) : Color.white)
                .overlay(
                    Capsule()
                        .strokeBorder(accentColor.opacity(colorScheme == .dark ? 0.42 : 0.35), lineWidth: 1.1)
                )
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.10), radius: 10, y: 3)
        )
    }
}

// MARK: - Option 1: End-of-Level Celestial Apex Shrine & Imperial CEFR Seal

/// Grand Achievement monument anchored at the bottom of Topic 12 for every CEFR level (A1–C2).
public struct CelestialLevelFinaleShrine: View {
    public let level: CEFRLevel
    public let completedTopics: Int
    public let totalTopics: Int
    public let isUnlocked: Bool
    public let isClaimed: Bool
    public let nextLevel: CEFRLevel?
    public let onClaimOrEnterNext: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var floatUp: Bool = false

    public init(
        level: CEFRLevel,
        completedTopics: Int,
        totalTopics: Int = 12,
        isUnlocked: Bool,
        isClaimed: Bool,
        nextLevel: CEFRLevel?,
        onClaimOrEnterNext: @escaping () -> Void
    ) {
        self.level = level
        self.completedTopics = completedTopics
        self.totalTopics = totalTopics
        self.isUnlocked = isUnlocked
        self.isClaimed = isClaimed
        self.nextLevel = nextLevel
        self.onClaimOrEnterNext = onClaimOrEnterNext
    }

    private var crestTitle: String {
        switch level {
        case .A1: return "A1 Foundations Crest"
        case .A2: return "A2 Wayfarer Crest"
        case .B1: return "B1 Threshold Crest"
        case .B2: return "B2 Vantage Crest"
        case .C1: return "C1 Mastery Crest"
        case .C2: return "C2 Sovereign Grandmaster"
        }
    }

    private var remainingTopics: Int {
        max(0, totalTopics - completedTopics)
    }

    public var body: some View {
        let gold = Color(red: 0.96, green: 0.62, blue: 0.04)
        let goldBright = Color(red: 0.99, green: 0.88, blue: 0.28)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let isGlowing = isUnlocked || isClaimed

        VStack(spacing: 0) {
            // Vertical luminous connector stem descending from 12.5
            Rectangle()
                .fill(
                    isGlowing
                        ? AnyShapeStyle(LinearGradient(colors: [emerald, goldBright], startPoint: .top, endPoint: .bottom))
                        : AnyShapeStyle(Color.primary.opacity(0.14))
                )
                .frame(width: isGlowing ? 2.8 : 2, height: 48)
                .shadow(color: isGlowing ? gold.opacity(0.55) : .clear, radius: 8)

            // Floating Winged Imperial CEFR Seal inside twin counter-rotating golden astrolabe rings
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                gold.opacity(isGlowing ? 0.30 : 0.07),
                                emerald.opacity(isGlowing ? 0.10 : 0.02),
                                .clear
                            ],
                            center: .center,
                            startRadius: 16,
                            endRadius: 86
                        )
                    )
                    .frame(width: 172, height: 172)

                if isGlowing {
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { timeline in
                        let t = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
                        let cw = Angle.degrees((t * 24).truncatingRemainder(dividingBy: 360))
                        let ccw = Angle.degrees((-t * 48).truncatingRemainder(dividingBy: 360))

                        ZStack {
                            Circle()
                                .stroke(
                                    goldBright.opacity(0.65),
                                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [4.5, 5.5])
                                )
                                .frame(width: 118, height: 118)
                                .rotationEffect(cw)

                            Circle()
                                .trim(from: 0.0, to: 0.36)
                                .stroke(
                                    LinearGradient(colors: [goldBright, emerald.opacity(0.65)], startPoint: .leading, endPoint: .trailing),
                                    style: StrokeStyle(lineWidth: 1.8, lineCap: .round)
                                )
                                .frame(width: 138, height: 138)
                                .rotationEffect(ccw)

                            Circle()
                                .trim(from: 0.56, to: 0.74)
                                .stroke(
                                    gold.opacity(0.45),
                                    style: StrokeStyle(lineWidth: 1.3, lineCap: .round)
                                )
                                .frame(width: 138, height: 138)
                                .rotationEffect(ccw)
                        }
                    }
                } else {
                    Circle()
                        .stroke(
                            Color.primary.opacity(0.14),
                            style: StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: [4, 6])
                        )
                        .frame(width: 116, height: 116)
                }

                // Winged Crowned Heraldic CEFR Seal
                ZStack {
                    HeraldicWingsShape()
                        .fill(
                            LinearGradient(
                                colors: isGlowing
                                    ? [goldBright, gold]
                                    : [Color.secondary.opacity(0.32), Color.secondary.opacity(0.18)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 102, height: 102)

                    HeraldicCrownShape()
                        .fill(isGlowing ? goldBright : Color.secondary.opacity(0.35))
                        .frame(width: 102, height: 102)

                    HeraldicShieldShape()
                        .fill(
                            LinearGradient(
                                colors: isGlowing
                                    ? [goldBright, gold, Color(red: 0.57, green: 0.25, blue: 0.05)]
                                    : [Color(red: 0.22, green: 0.24, blue: 0.29), Color(red: 0.14, green: 0.16, blue: 0.20)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            HeraldicShieldShape()
                                .stroke(
                                    isGlowing ? Color(red: 1.0, green: 0.96, blue: 0.72) : Color.white.opacity(0.18),
                                    lineWidth: 1.8
                                )
                        )
                        .shadow(color: isGlowing ? gold.opacity(0.50) : Color.black.opacity(0.35), radius: isGlowing ? 16 : 6, y: 3)
                        .frame(width: 96, height: 96)

                    Text(level.rawValue)
                        .scaledFont(size: 23, weight: .heavy, design: .rounded)
                        .foregroundStyle(isGlowing ? .white : Color.secondary.opacity(0.75))
                        .shadow(color: isGlowing ? Color.black.opacity(0.35) : .clear, radius: 2, y: 1)
                        .offset(y: 2)
                }
                .offset(y: isGlowing && floatUp ? -5 : 0)
            }
            .frame(height: 152)

            // Frosted Monument Pedestal Card
            VStack(spacing: 10) {
                Text("CEFR \(level.rawValue) FINALE · GRAND ACHIEVEMENT")
                    .scaledFont(size: 10, weight: .bold, design: .monospaced)
                    .tracking(0.8)
                    .foregroundStyle(isGlowing ? goldBright : .secondary)

                Text(crestTitle)
                    .scaledFont(size: 18, weight: .bold, design: .rounded)
                    .foregroundStyle(.primary)

                Text(subtitleCopy)
                    .scaledFont(size: 12.5, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                // Reward Pills
                HStack(spacing: 7) {
                    rewardPill(
                        icon: "bolt.fill",
                        text: "+500 Bonus XP",
                        tint: isGlowing ? goldBright : .secondary,
                        highlighted: isGlowing
                    )
                    rewardPill(
                        icon: "seal.fill",
                        text: "\(level.rawValue) Mastery Seal",
                        tint: isGlowing ? emerald : .secondary,
                        highlighted: isGlowing
                    )
                    if let nextLevel {
                        rewardPill(
                            icon: isGlowing ? "lock.open.fill" : "lock.fill",
                            text: "Unlocks \(nextLevel.rawValue)",
                            tint: isGlowing ? PlayPalette.readableSky(for: colorScheme) : .secondary,
                            highlighted: isGlowing
                        )
                    }
                }
                .padding(.top, 2)

                // Interactive Action CTA
                Button(action: onClaimOrEnterNext) {
                    HStack(spacing: 7) {
                        if !isUnlocked && !isClaimed {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 11.5, weight: .bold))
                        } else if isClaimed {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 12.5, weight: .bold))
                        }
                        Text(ctaTitle)
                            .scaledFont(size: 13, weight: .bold, design: .rounded)
                        if (isUnlocked && !isClaimed) || (isClaimed && nextLevel != nil) {
                            Image(systemName: "arrow.right")
                                .font(.system(size: 11.5, weight: .bold))
                        }
                    }
                    .foregroundStyle(ctaForeground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(ctaBackground(gold: gold, goldBright: goldBright, emerald: emerald))
                }
                .silkyTactile(pressedScale: 0.97)
                .disabled(!isUnlocked && !isClaimed)
                .padding(.top, 4)
            }
            .padding(18)
            .frame(maxWidth: 420)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        isGlowing
                            ? AnyShapeStyle(
                                LinearGradient(
                                    colors: [gold.opacity(colorScheme == .dark ? 0.13 : 0.09), emerald.opacity(colorScheme == .dark ? 0.07 : 0.04)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            : AnyShapeStyle(Color.primary.opacity(colorScheme == .dark ? 0.035 : 0.025))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(
                                isGlowing ? goldBright.opacity(0.42) : Color.primary.opacity(0.09),
                                lineWidth: 1.15
                            )
                    )
            )
            .shadow(color: isGlowing ? Color.black.opacity(0.32) : .clear, radius: 16, y: 6)
        }
        .padding(.horizontal, 20)
        .onAppear {
            guard isGlowing && !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
                floatUp = true
            }
        }
    }

    private var subtitleCopy: String {
        if isClaimed {
            if let nextLevel {
                return "Grand Crest claimed (+500 XP)! Your journey continues in CEFR \(nextLevel.rawValue)."
            }
            return "You conquered all 72 German topics from A1 to C2. Sovereign mastery achieved!"
        }
        if isUnlocked {
            if let nextLevel {
                return "All \(totalTopics) topics mastered! Claim your +500 XP grand bonus and unlock CEFR \(nextLevel.rawValue)."
            }
            return "All \(totalTopics) C2 topics mastered! Claim your final +500 XP Sovereign Crest."
        }
        return "Master all \(totalTopics) topics in \(level.rawValue) (\(completedTopics)/\(totalTopics) done) to ignite this Grand Crest & earn +500 XP."
    }

    private var ctaTitle: String {
        if isClaimed {
            if let nextLevel { return "Enter CEFR \(nextLevel.rawValue)" }
            return "C2 Sovereign Achieved"
        }
        if isUnlocked {
            if let nextLevel { return "Claim +500 XP & Enter \(nextLevel.rawValue)" }
            return "Claim +500 XP Grand Crest"
        }
        return "Complete \(remainingTopics) More Topic\(remainingTopics == 1 ? "" : "s")"
    }

    private var ctaForeground: Color {
        if isUnlocked && !isClaimed { return Color(red: 0.14, green: 0.08, blue: 0.0) }
        if isClaimed { return .white }
        return .secondary
    }

    @ViewBuilder
    private func ctaBackground(gold: Color, goldBright: Color, emerald: Color) -> some View {
        if isUnlocked && !isClaimed {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: [goldBright, gold], startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: gold.opacity(0.40), radius: 10, y: 3)
        } else if isClaimed {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: [emerald, Color(red: 0.02, green: 0.54, blue: 0.42)], startPoint: .topLeading, endPoint: .bottomTrailing))
        } else {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        }
    }

    private func rewardPill(icon: String, text: String, tint: Color, highlighted: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9.5, weight: .bold))
            Text(text)
                .scaledFont(size: 10.5, weight: .bold, design: .rounded)
        }
        .foregroundStyle(highlighted ? tint : Color.secondary)
        .padding(.horizontal, 8.5)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(highlighted ? tint.opacity(colorScheme == .dark ? 0.16 : 0.12) : Color.primary.opacity(0.055))
                .overlay(
                    Capsule()
                        .strokeBorder(highlighted ? tint.opacity(0.36) : Color.primary.opacity(0.08), lineWidth: 0.9)
                )
        )
    }
}

private struct BeaconPointerTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// Uniform-width, aligned constellation lesson card with balanced left metadata and right action/XP cue.
public struct CelestialLessonCardView: View {
    public let code: String?
    public let isChest: Bool
    public let title: String
    public let subtitle: String
    public let xpLabel: String
    public let isCompleted: Bool
    public let isActive: Bool
    public let isUnlocked: Bool
    public let action: () -> Void

    @State private var isHovered: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        code: String?,
        isChest: Bool,
        title: String,
        subtitle: String,
        xpLabel: String,
        isCompleted: Bool,
        isActive: Bool,
        isUnlocked: Bool,
        action: @escaping () -> Void
    ) {
        self.code = code
        self.isChest = isChest
        self.title = title
        self.subtitle = subtitle
        self.xpLabel = xpLabel
        self.isCompleted = isCompleted
        self.isActive = isActive
        self.isUnlocked = isUnlocked
        self.action = action
    }

    public var body: some View {
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let isGoldActive = isChest && isActive

        Button(action: action) {
            HStack(alignment: .center, spacing: 12) {
                // Left: Lesson code + Title + Clean Subtitle
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        if isChest {
                            Image(systemName: "star.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(isUnlocked ? amber : Color.secondary.opacity(0.75))
                        } else if let code {
                            Text(code)
                                .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                                .foregroundStyle(
                                    isActive ? emerald : (isUnlocked ? sky : Color.secondary.opacity(0.8))
                                )
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(
                                            (isActive ? emerald : (isUnlocked ? sky : Color.secondary))
                                                .opacity(isUnlocked ? 0.13 : 0.08)
                                        )
                                )
                        }

                        Text(title)
                            .scaledFont(size: 14, weight: .bold, design: .rounded)
                            .foregroundStyle(isUnlocked ? Color.primary : Color.primary.opacity(0.55))
                            .lineLimit(1)
                    }

                    Text(subtitle)
                        .scaledFont(size: 12, weight: .regular, design: .rounded)
                        .foregroundStyle(isUnlocked ? Color.secondary : Color.secondary.opacity(0.72))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Right: Balanced CTA / Status / XP Pill
                trailingStatus(sky: sky, emerald: emerald, amber: amber, isGoldActive: isGoldActive)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(cardFill(emerald: emerald, amber: amber, isGoldActive: isGoldActive))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(cardBorder(emerald: emerald, amber: amber, isGoldActive: isGoldActive), lineWidth: isActive ? 1.25 : 1)
                    )
            )
            .shadow(
                color: isActive ? (isGoldActive ? amber : emerald).opacity(colorScheme == .dark ? 0.18 : 0.12) : .clear,
                radius: isActive ? 12 : 0,
                y: isActive ? 3 : 0
            )
            .offset(x: isHovered && !reduceMotion ? 3 : 0)
            .animation(.spring(response: 0.28, dampingFraction: 0.84), value: isHovered)
        }
        .silkyTactile(pressedScale: 0.985)
        .onHover { hovering in
            isHovered = hovering
            #if os(macOS)
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            #endif
        }
        .onDisappear {
            #if os(macOS)
            if isHovered {
                isHovered = false
                NSCursor.pop()
            }
            #endif
        }
    }

    @ViewBuilder
    private func trailingStatus(sky: Color, emerald: Color, amber: Color, isGoldActive: Bool) -> some View {
        if isActive {
            HStack(spacing: 5) {
                Text(isGoldActive ? "Claim" : "Start")
                    .scaledFont(size: 12, weight: .bold, design: .rounded)
                Image(systemName: "arrow.right")
                    .font(.system(size: 10.5, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: isGoldActive
                                ? [Color(red: 0.98, green: 0.72, blue: 0.10), Color(red: 0.85, green: 0.47, blue: 0.02)]
                                : [Color(red: 0.06, green: 0.72, blue: 0.51), Color(red: 0.02, green: 0.54, blue: 0.42)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: (isGoldActive ? amber : emerald).opacity(0.35), radius: 6, y: 2)
            )
        } else if isCompleted {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 11.5, weight: .bold))
                Text("Mastered")
                    .scaledFont(size: 11, weight: .bold, design: .rounded)
            }
            .foregroundStyle(emerald)
            .padding(.horizontal, 9)
            .padding(.vertical, 4.5)
            .background(
                Capsule()
                    .fill(emerald.opacity(colorScheme == .dark ? 0.14 : 0.10))
            )
        } else {
            Text(xpLabel)
                .scaledFont(size: 11, weight: .semibold, design: .monospaced)
                .monospacedDigit()
                .foregroundStyle(isUnlocked ? sky : Color.secondary.opacity(0.62))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color.primary.opacity(isUnlocked ? 0.06 : 0.035))
                )
        }
    }

    private func cardFill(emerald: Color, amber: Color, isGoldActive: Bool) -> Color {
        if isGoldActive {
            return amber.opacity(colorScheme == .dark ? 0.11 : 0.08)
        }
        if isActive {
            return emerald.opacity(colorScheme == .dark ? 0.11 : 0.075)
        }
        if isHovered {
            return Color.primary.opacity(colorScheme == .dark ? 0.055 : 0.045)
        }
        return Color.primary.opacity(colorScheme == .dark ? 0.028 : 0.020)
    }

    private func cardBorder(emerald: Color, amber: Color, isGoldActive: Bool) -> Color {
        if isGoldActive {
            return amber.opacity(isHovered ? 0.60 : 0.42)
        }
        if isActive {
            return emerald.opacity(isHovered ? 0.62 : 0.42)
        }
        if isHovered {
            return Color.primary.opacity(0.18)
        }
        return Color.primary.opacity(colorScheme == .dark ? 0.07 : 0.075)
    }
}

// MARK: - Unified Study Mode & Live Telemetry Command Bar (macOS / iPadOS / iOS)

/// Sleek single-row frosted command bar combining the custom animated Study Mode switcher,
/// live Streak / XP / Hearts telemetry, Imperial Rank pill, and Learner Profile identity.
public struct PlayStudyCommandBar: View {
    @Binding public var usePlayfulPath: Bool
    public let streak: Int
    public let totalXP: Int
    public let hearts: Int
    public let leagueRank: Int
    public let rankProgress: RankProgressSnapshot
    public let avatarId: PlayAvatarID
    public let learnerName: String
    public let onOpenLeague: () -> Void
    public let onOpenProfile: () -> Void

    @Namespace private var modeSwitchNS
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        usePlayfulPath: Binding<Bool>,
        streak: Int,
        totalXP: Int,
        hearts: Int,
        leagueRank: Int,
        rankProgress: RankProgressSnapshot,
        avatarId: PlayAvatarID,
        learnerName: String,
        onOpenLeague: @escaping () -> Void,
        onOpenProfile: @escaping () -> Void
    ) {
        self._usePlayfulPath = usePlayfulPath
        self.streak = streak
        self.totalXP = totalXP
        self.hearts = hearts
        self.leagueRank = leagueRank
        self.rankProgress = rankProgress
        self.avatarId = avatarId
        self.learnerName = learnerName
        self.onOpenLeague = onOpenLeague
        self.onOpenProfile = onOpenProfile
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            // Wide macOS / iPadOS: Single unified architectural command bar
            HStack(spacing: 14) {
                modeSwitcherPill

                if usePlayfulPath {
                    Rectangle()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.09))
                        .frame(width: 1, height: 22)
                        .transition(.opacity)

                    telemetryCluster
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }

                Spacer(minLength: 10)

                identityAndRankCluster
            }

            // Compact iOS / split-view fallback: Clean two-row stacked bar
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    modeSwitcherPill
                    Spacer(minLength: 4)
                    identityAndRankCluster
                }
                if usePlayfulPath {
                    telemetryCluster
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    colorScheme == .dark
                        ? Color.white.opacity(0.038)
                        : Color.black.opacity(0.025)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65),
                                    Color.primary.opacity(colorScheme == .dark ? 0.05 : 0.08)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.22 : 0.05),
            radius: 12,
            y: 4
        )
        .animation(.spring(response: 0.36, dampingFraction: 0.86), value: usePlayfulPath)
    }

    // MARK: - Left: Custom Animated Mode Switcher

    private var modeSwitcherPill: some View {
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        return HStack(spacing: 3) {
            modeOptionButton(
                title: "Play Path",
                badge: "72",
                systemIcon: "sparkles",
                isSelected: usePlayfulPath,
                accent: emerald
            ) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    usePlayfulPath = true
                }
            }

            modeOptionButton(
                title: "Classic Syllabus",
                badge: nil,
                systemIcon: "book.closed.fill",
                isSelected: !usePlayfulPath,
                accent: PlayPalette.readableSky(for: colorScheme)
            ) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    usePlayfulPath = false
                }
            }
        }
        .padding(3.5)
        .background(
            Capsule()
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.065 : 0.055))
                .overlay(
                    Capsule()
                        .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.07), lineWidth: 1)
                )
        )
    }

    private func modeOptionButton(
        title: String,
        badge: String?,
        systemIcon: String,
        isSelected: Bool,
        accent: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemIcon)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(isSelected ? accent : Color.secondary)

                Text(title)
                    .scaledFont(size: 12.5, weight: isSelected ? .bold : .semibold, design: .rounded)
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .fixedSize(horizontal: true, vertical: false)

                if let badge {
                    Text(badge)
                        .scaledFont(size: 10, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? accent : Color.secondary.opacity(0.85))
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1.5)
                        .background(
                            Capsule()
                                .fill(isSelected ? accent.opacity(0.16) : Color.primary.opacity(0.06))
                        )
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6.5)
            .background {
                if isSelected {
                    Capsule()
                        .fill(
                            colorScheme == .dark
                                ? Color.white.opacity(0.11)
                                : Color.white
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(accent.opacity(colorScheme == .dark ? 0.45 : 0.30), lineWidth: 1)
                        )
                        .shadow(color: accent.opacity(colorScheme == .dark ? 0.22 : 0.14), radius: 8, y: 2)
                        .matchedGeometryEffect(id: "studyModeActivePill", in: modeSwitchNS)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Center: Live Telemetry Cluster

    private var telemetryCluster: some View {
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let rose = PlayPalette.readableRose(for: colorScheme)

        return HStack(spacing: 8) {
            telemetryChip(tint: amber) {
                AnimatedStreakFlameEmblem(size: 14)
                Text("\(streak)d")
                    .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                    .monospacedDigit()
                    .foregroundStyle(amber)
            }

            telemetryChip(tint: emerald) {
                AnimatedXPGemEmblem(size: 14)
                Text("\(totalXP) XP")
                    .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                    .monospacedDigit()
                    .foregroundStyle(Color.primary)
            }

            telemetryChip(tint: rose) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(rose)
                Text("\(hearts)")
                    .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                    .monospacedDigit()
                    .foregroundStyle(Color.primary)
            }
        }
    }

    private func telemetryChip<Content: View>(tint: Color, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 5) {
            content()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(tint.opacity(colorScheme == .dark ? 0.09 : 0.07))
                .overlay(
                    Capsule()
                        .strokeBorder(tint.opacity(colorScheme == .dark ? 0.22 : 0.18), lineWidth: 0.9)
                )
        )
    }

    // MARK: - Right: Imperial Rank & Learner Profile

    private var identityAndRankCluster: some View {
        let tierColor = PlayPalette.tierColor(for: rankProgress.tier)
        let sky = PlayPalette.readableSky(for: colorScheme)

        return HStack(spacing: 8) {
            Button(action: onOpenLeague) {
                HStack(spacing: 6) {
                    LeagueTierTrophyEmblem(tier: rankProgress.tier, size: 19, isHighlighted: true)
                    Text("#\(leagueRank)")
                        .scaledFont(size: 12, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(tierColor)
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text(rankProgress.divisionTitle)
                        .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(tierColor.opacity(colorScheme == .dark ? 0.12 : 0.09))
                        .overlay(
                            Capsule()
                                .strokeBorder(tierColor.opacity(colorScheme == .dark ? 0.34 : 0.26), lineWidth: 1)
                        )
                )
                .silkyHover(cornerRadius: 999, glowColor: tierColor, hoverScale: 1.025)
            }
            .silkyTactile()
            .help("Open Live League Leaderboard")

            Button(action: onOpenProfile) {
                HStack(spacing: 7) {
                    PlayAvatarCrestView(avatarId: avatarId, size: 22)
                    Text(learnerName)
                        .scaledFont(size: 12.5, weight: .semibold, design: .rounded)
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.secondary.opacity(0.8))
                }
                .padding(.leading, 5)
                .padding(.trailing, 10)
                .padding(.vertical, 4.5)
                .background(
                    Capsule()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.065 : 0.05))
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.10), lineWidth: 1)
                        )
                )
                .silkyHover(cornerRadius: 999, glowColor: sky, hoverScale: 1.025)
            }
            .silkyTactile()
            .help("Edit Learner Profile & Cloud Room")
        }
    }
}

// MARK: - Resolution-Adaptive 80% Lesson Sheet Sizing

/// Sizes Play Path lesson and checkpoint sheets to ~80% of the active display's visible area
/// across all macOS screen sizes and resolutions, and uses native large/page presentation on iPadOS/iOS.
public struct PlayAdaptiveLessonSheetModifier: ViewModifier {
    public var widthRatio: CGFloat
    public var heightRatio: CGFloat

    public init(widthRatio: CGFloat = 0.80, heightRatio: CGFloat = 0.80) {
        self.widthRatio = widthRatio
        self.heightRatio = heightRatio
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        #if os(macOS)
        let visibleFrame = (NSApp?.keyWindow?.screen ?? NSApp?.mainWindow?.screen ?? NSScreen.main)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let targetWidth = min(max(visibleFrame.width * widthRatio, 680), min(visibleFrame.width * 0.90, 1680))
        let targetHeight = min(max(visibleFrame.height * heightRatio, 560), min(visibleFrame.height * 0.90, 1080))
        content
            .frame(
                minWidth: targetWidth,
                idealWidth: targetWidth,
                maxWidth: .infinity,
                minHeight: targetHeight,
                idealHeight: targetHeight,
                maxHeight: .infinity
            )
        #else
        if #available(iOS 18.0, *) {
            content
                .presentationSizing(.page)
        } else {
            content
                .presentationDetents([.large])
        }
        #endif
    }
}

public extension View {
    /// Applies resolution-adaptive ~80% screen sizing to Play Path lesson and test sheets.
    func playAdaptiveLessonSheetFrame(widthRatio: CGFloat = 0.80, heightRatio: CGFloat = 0.80) -> some View {
        modifier(PlayAdaptiveLessonSheetModifier(widthRatio: widthRatio, heightRatio: heightRatio))
    }
}
