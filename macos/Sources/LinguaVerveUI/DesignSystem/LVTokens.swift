import SwiftUI

// MARK: - LVDesignSystem Foundation Tokens (Option A: Apple Liquid Glass · SF Pro 115% · Liquid Morph)

public enum LVRadius {
    public static let card: CGFloat = 30
    public static let panel: CGFloat = 24
    public static let domeInner: CGFloat = 20
    public static let shelf: CGFloat = 18
    public static let choice: CGFloat = 16
    public static let tile: CGFloat = 14
    public static let keycap: CGFloat = 8
    public static let microChip: CGFloat = 7
    public static let pill: CGFloat = 999
}

/// Anti-squint 115% comfortable SF Pro base sizes (composited with `.scaledFont` across 85%–160%).
public enum LVTypography {
    public static let heroPhrase: CGFloat = 32
    public static let storyHeading: CGFloat = 26
    public static let sectionTitle: CGFloat = 20
    public static let tileAndChoice: CGFloat = 17.5
    public static let directive: CGFloat = 16
    public static let bodyAndDock: CGFloat = 15.5
    public static let eyebrowAndPill: CGFloat = 13.5
    public static let microChip: CGFloat = 12
}

/// 120Hz ProMotion GPU-composited Liquid Morph spring curves and bidirectional anchored transitions.
public enum LVMotion {
    public static let liquidMorph: Animation = .spring(response: 0.28, dampingFraction: 0.88)
    public static let snappyPill: Animation = .spring(response: 0.20, dampingFraction: 0.86)
    public static let tilePop: Animation = .spring(response: 0.22, dampingFraction: 0.86)
    public static let popoverOpen: Animation = .spring(response: 0.24, dampingFraction: 0.88)
    public static let popoverClose: Animation = .easeOut(duration: 0.16)
    public static let stageTransition: Animation = .easeOut(duration: 0.18)
    // Spec 005: Whisper-soft damped silk motion for Practice Lounge
    public static let silkGlide: Animation = .spring(response: 0.44, dampingFraction: 0.90)
    public static let softBloom: Animation = .spring(response: 0.34, dampingFraction: 0.88)
    public static let stageDissolve: Animation = .easeInOut(duration: 0.24)

    public static func cardTransition(reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(x: 16)),
            removal: .opacity.combined(with: .offset(x: -16))
        )
    }

    public static func stageOverlayTransition(reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .opacity.combined(with: .scale(scale: 0.988))
    }

    public static func popoverTransition(anchor: UnitPoint, reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .scale(scale: 0.94, anchor: anchor)
            .combined(with: .opacity)
            .combined(with: .offset(y: -4))
    }
}

/// Semantic Dark & Light Liquid Glass color palette (pure SwiftUI Color — 100% macOS & iOS safe).
public enum LVPalette {
    public static func sapphire(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.04, green: 0.52, blue: 1.00, opacity: 1)
            : Color(.sRGB, red: 0.00, green: 0.48, blue: 1.00, opacity: 1)
    }

    public static func skyGlow(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.22, green: 0.74, blue: 0.97, opacity: 1)
            : Color(.sRGB, red: 0.05, green: 0.55, blue: 0.90, opacity: 1)
    }

    public static func emerald(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.19, green: 0.82, blue: 0.35, opacity: 1)
            : Color(.sRGB, red: 0.02, green: 0.59, blue: 0.41, opacity: 1)
    }

    public static func gold(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 1.00, green: 0.84, blue: 0.04, opacity: 1)
            : Color(.sRGB, red: 0.72, green: 0.47, blue: 0.00, opacity: 1)
    }

    public static func danger(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 1.00, green: 0.27, blue: 0.23, opacity: 1)
            : Color(.sRGB, red: 0.84, green: 0.00, blue: 0.08, opacity: 1)
    }

    public static func flameAmber(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 1.00, green: 0.62, blue: 0.04, opacity: 1)
            : Color(.sRGB, red: 0.85, green: 0.36, blue: 0.00, opacity: 1)
    }

    public static func plum(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.75, green: 0.52, blue: 0.99, opacity: 1)
            : Color(.sRGB, red: 0.49, green: 0.23, blue: 0.93, opacity: 1)
    }

    public static func hairline(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08)
    }

    public static func specularTopRim(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.26) : Color.white.opacity(0.95)
    }

    public static func surfaceFill(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.14, green: 0.145, blue: 0.155, opacity: 0.42)
            : Color(.sRGB, red: 1.0, green: 1.0, blue: 1.0, opacity: 0.62)
    }

    public static func surfaceElevated(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.155, green: 0.16, blue: 0.168, opacity: 0.95)
            : Color.white.opacity(0.96)
    }

    public static func surfaceSubtle(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.055) : Color.black.opacity(0.042)
    }

    public static func surfaceHover(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.095) : Color.black.opacity(0.075)
    }

    public static func spotlightDomeGradient(isGold: Bool, for scheme: ColorScheme) -> RadialGradient {
        let peakColor: Color = isGold
            ? Color(.sRGB, red: 0.98, green: 0.80, blue: 0.08, opacity: scheme == .dark ? 0.17 : 0.14)
            : Color(.sRGB, red: 0.22, green: 0.74, blue: 0.97, opacity: scheme == .dark ? 0.16 : 0.10)
        return RadialGradient(
            colors: [peakColor, Color.clear],
            center: .top,
            startRadius: 12,
            endRadius: 340
        )
    }

    public static func accentButtonGradient(for scheme: ColorScheme) -> LinearGradient {
        LinearGradient(
            colors: [
                Color(.sRGB, red: 0.23, green: 0.62, blue: 1.00, opacity: 1),
                sapphire(for: scheme)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    public static func goldButtonGradient(for scheme: ColorScheme) -> LinearGradient {
        LinearGradient(
            colors: [
                Color(.sRGB, red: 0.96, green: 0.72, blue: 0.18, opacity: 1),
                Color(.sRGB, red: 1.00, green: 0.88, blue: 0.40, opacity: 1),
                Color(.sRGB, red: 0.96, green: 0.62, blue: 0.04, opacity: 1)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

public extension View {
    /// Applies LinguaVerve's SF Pro anti-squint scaled typography (`Font.Design.default`).
    @ViewBuilder
    func lvFont(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        monospacedDigits: Bool = false
    ) -> some View {
        if monospacedDigits {
            self
                .scaledFont(size: size, weight: weight, design: .default)
                .monospacedDigit()
        } else {
            self.scaledFont(size: size, weight: weight, design: .default)
        }
    }
}
