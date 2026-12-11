import SwiftUI
import LinguaVerveCore

// MARK: - Shared Semantic Visual Tone Palette

public enum VisualTonePalette {
    public static func accent(for tone: VisualTone?) -> Color {
        switch tone ?? .neutral {
        case .sky: return BrandTheme.celestialSky
        case .emerald: return BrandTheme.emeraldMint
        case .amber: return BrandTheme.deepGold
        case .rose: return .pink
        case .indigo: return .indigo
        case .teal: return .teal
        case .neutral: return .secondary
        }
    }
}

// MARK: - 1. FormulaRailView (Zero-Authoring Syntax Slot Train)

public struct FormulaRailView: View {
    public let formula: String
    public let label: String

    public init(formula: String, label: String = "Visual Pattern Blueprint") {
        self.formula = formula
        self.label = label
    }

    public var body: some View {
        let branches = ExplanationVisualParser.parseFormulaBranches(formula)
        if !branches.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Label(label, systemImage: "square.stack.3d.up.fill")
                    .scaledFont(.caption, weight: .bold)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(branches.enumerated()), id: \.element.id) { bIdx, branch in
                        FlowLayout(spacing: 6, lineSpacing: 8) {
                            if branches.count > 1 && bIdx > 0 {
                                Text("OR")
                                    .scaledFont(.caption2, weight: .bold, design: .monospaced)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color.primary.opacity(0.08)))
                            }
                            ForEach(branch.tokens) { token in
                                HStack(spacing: 6) {
                                    slotBlock(token)
                                    if let conn = token.connector {
                                        Text(conn)
                                            .scaledFont(.caption, weight: .bold, design: .monospaced)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.primary.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(label): \(formula)")
        }
    }

    private func slotBlock(_ token: FormulaToken) -> some View {
        let color = VisualTonePalette.accent(for: token.tone)
        return VStack(alignment: .leading, spacing: 2) {
            Text(token.role.uppercased())
                .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                .foregroundStyle(color)
            Text(token.text)
                .scaledFont(size: 13, weight: .semibold, design: .monospaced)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(color.opacity(0.11))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(color.opacity(0.30), lineWidth: 1)
        )
    }
}

// MARK: - 2. CorrectionDiffView (Inline Word-Level Diff)

public struct CorrectionDiffView: View {
    public let original: String
    public let corrected: String

    public init(original: String, corrected: String) {
        self.original = original
        self.corrected = corrected
    }

    public var body: some View {
        let segments = ExplanationVisualParser.computeWordDiff(original: original, corrected: corrected)
        if !segments.isEmpty {
            FlowLayout(spacing: 5, lineSpacing: 6) {
                ForEach(segments) { seg in
                    switch seg.kind {
                    case .removed:
                        Text(seg.text)
                            .strikethrough(true, color: .red)
                            .scaledFont(.footnote, weight: .medium)
                            .foregroundStyle(.red)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Color.red.opacity(0.12))
                            )
                    case .added:
                        Text(seg.text)
                            .scaledFont(.footnote, weight: .bold)
                            .foregroundStyle(BrandTheme.emeraldMint)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(BrandTheme.emeraldMint.opacity(0.14))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(BrandTheme.emeraldMint.opacity(0.32), lineWidth: 1)
                            )
                    case .equal:
                        Text(seg.text)
                            .scaledFont(.footnote)
                            .foregroundStyle(.primary.opacity(0.86))
                            .padding(.vertical, 3)
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Correction: replace \(original) with \(corrected)")
        }
    }
}

// MARK: - 3. FalseFriendBridgeView (Split-Meaning Trap Card)

public struct FalseFriendBridgeView: View {
    public let word: String
    public let confusedWith: String
    public let actualMeaning: String

    public init(word: String, confusedWith: String, actualMeaning: String) {
        self.word = word
        self.confusedWith = confusedWith
        self.actualMeaning = actualMeaning
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                trapBox
                centerNode
                meaningBox
            }
            VStack(alignment: .leading, spacing: 8) {
                trapBox
                meaningBox
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(word) looks like \(confusedWith), but actually means \(actualMeaning)")
    }

    private var trapBox: some View {
        VStack(alignment: .leading, spacing: 3) {
            Label("LOOKS LIKE (TRAP)", systemImage: "xmark.shield.fill")
                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                .foregroundStyle(.red)
            Text(confusedWith)
                .strikethrough(true, color: .red)
                .scaledFont(.subheadline, weight: .bold)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.red.opacity(0.09)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.red.opacity(0.24), lineWidth: 1))
    }

    private var centerNode: some View {
        VStack(spacing: 2) {
            Text(word)
                .scaledFont(.caption, weight: .bold, design: .monospaced)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.primary.opacity(0.08)))
            Text("≠  →")
                .scaledFont(.caption2, weight: .bold, design: .monospaced)
                .foregroundStyle(.secondary)
        }
        .fixedSize()
    }

    private var meaningBox: some View {
        VStack(alignment: .leading, spacing: 3) {
            Label("ACTUALLY MEANS", systemImage: "checkmark.seal.fill")
                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                .foregroundStyle(BrandTheme.emeraldMint)
            Text(actualMeaning)
                .scaledFont(.subheadline, weight: .bold)
                .foregroundStyle(BrandTheme.emeraldMint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(BrandTheme.emeraldMint.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(BrandTheme.emeraldMint.opacity(0.28), lineWidth: 1))
    }
}
