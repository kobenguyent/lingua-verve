import SwiftUI
import LinguaVerveCore
#if os(macOS)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

/// Elevated Live Weekly League Leaderboard Sheet (Cloudflare D1 Real-Player Rankings + Offline Fallback).
public struct LeagueLeaderboardNativeView: View {
    @Bindable var store: CurriculumStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var copiedNotice: Bool = false
    @State private var syncNotice: String? = nil
    @State private var liveDotPulse: Bool = false

    public init(store: CurriculumStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Sleek Pinned Header Bar
            topHeaderChrome
            Divider().opacity(0.35)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    tierShieldShowcase
                    rankProgressionMeterCard
                    standingsSection
                    inviteAndRoomCard
                }
                .padding(24)
                .frame(maxWidth: 620, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .task {
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                    liveDotPulse = true
                }
            }
            await store.syncAndRefreshCloudLeague()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                if Task.isCancelled { break }
                await store.syncAndRefreshCloudLeague()
            }
        }
        #if os(macOS)
        .frame(minWidth: 540, idealWidth: 600, minHeight: 560, idealHeight: 650)
        #endif
    }

    // MARK: - Top Header Chrome

    private var topHeaderChrome: some View {
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let isLive = store.isUsingCloudLeague

        return HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                // Pulsing Live D1 Status Pill
                HStack(spacing: 7) {
                    ZStack {
                        if isLive {
                            Circle()
                                .fill(emerald.opacity(liveDotPulse ? 0.18 : 0.45))
                                .frame(width: 14, height: 14)
                        }
                        Circle()
                            .fill(isLive ? emerald : amber)
                            .frame(width: 7, height: 7)
                    }
                    Text(
                        isLive
                        ? "LIVE D1 · ROOM: \(store.playProfile.cloudRoomCode.uppercased())"
                        : "OFFLINE COHORT"
                    )
                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    .foregroundStyle(isLive ? emerald : amber)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill((isLive ? emerald : amber).opacity(0.13))
                        .overlay(Capsule().strokeBorder((isLive ? emerald : amber).opacity(0.30), lineWidth: 1))
                )

                Text(store.currentRankProgress.divisionTitle)
                    .scaledFont(size: 25, weight: .bold, design: .rounded)

                Text(
                    isLive
                    ? "Lifetime XP Rank Progression · Real-time standings synced across MacBooks (auto-refreshes every 20s)."
                    : "Offline mode — earn XP to level up your rank. Syncs automatically when reconnected."
                )
                .scaledFont(size: 13, weight: .regular, design: .rounded)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            // Frosted Circular Close Button
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
                    .background(
                        Circle()
                            .fill(Color.primary.opacity(0.06))
                            .overlay(Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
                    )
                    .silkyHover(cornerRadius: 999, glowColor: .secondary, hoverScale: 1.07)
            }
            .silkyTactile(pressedScale: 0.94)
            .help("Close leaderboard")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
    }

    // MARK: - Elevated Collector Trophy Showcase

    private var tierShieldShowcase: some View {
        let currentTier = store.currentRankProgress.tier
        return HStack(spacing: 10) {
            ForEach(LeagueTier.allCases) { tier in
                let active = currentTier == tier
                let unlocked = store.playProfile.totalXP >= tier.minTotalXP
                TierTrophyShowcaseTile(tier: tier, isActive: active, isUnlocked: unlocked)
            }
        }
    }

    // MARK: - Lifetime XP Rank Progression Meter

    private var rankProgressionMeterCard: some View {
        let snap = store.currentRankProgress
        let currentColor = PlayPalette.tierColor(for: snap.tier)
        let nextColor = snap.nextTier.map { PlayPalette.tierColor(for: $0) } ?? PlayPalette.tierColor(for: .diamond)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 6) {
                    Text(snap.divisionTitle)
                        .scaledFont(size: 14, weight: .bold, design: .rounded)
                    Text("· \(snap.tier.crestSubtitle)")
                        .scaledFont(size: 12, weight: .medium, design: .rounded)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let next = snap.nextTier {
                    Text("\(snap.xpToNextTier) XP to \(next.displayName)")
                        .scaledFont(size: 12, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(nextColor)
                } else {
                    Text("\(snap.xpToNextTier) XP to next Apex Lv.")
                        .scaledFont(size: 12, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(currentColor)
                }
            }

            // Luminous Rank Progress Bar with III / II / I Division Markers
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [currentColor, nextColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(10, geo.size.width * snap.progressFraction))
                        .shadow(color: currentColor.opacity(0.42), radius: 5, y: 0)
                        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: snap.progressFraction)

                    // Subtle III -> II -> I division dividers
                    HStack(spacing: 0) {
                        Spacer()
                        Rectangle().fill(Color.black.opacity(0.28)).frame(width: 1.5, height: 8)
                        Spacer()
                        Rectangle().fill(Color.black.opacity(0.28)).frame(width: 1.5, height: 8)
                        Spacer()
                    }
                }
            }
            .frame(height: 8)

            HStack {
                Text("\(snap.totalXP) / \(snap.nextTierXP) Total XP")
                    .scaledFont(size: 11, weight: .semibold, design: .monospaced)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Divisions: III → II → I")
                    .scaledFont(size: 10.5, weight: .medium, design: .monospaced)
                    .foregroundStyle(.secondary.opacity(0.8))
            }
        }
        .padding(14)
        .goldenGateSurface(cornerRadius: 15)
    }

    // MARK: - Podium Standings List

    private var standingsSection: some View {
        let sky = PlayPalette.readableSky(for: colorScheme)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.isUsingCloudLeague ? "Live Standings" : "Weekly Standings")
                        .scaledFont(size: 16.5, weight: .bold, design: .rounded)
                    if let notice = syncNotice {
                        Text(notice)
                            .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                            .foregroundStyle(sky)
                            .transition(.opacity)
                    }
                }

                Spacer()

                Button {
                    Task { @MainActor in
                        await store.syncAndRefreshCloudLeague()
                        withAnimation(.easeOut(duration: 0.2)) {
                            syncNotice = store.isUsingCloudLeague ? "Updated just now" : "Offline — showing local board"
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        if store.cloudSyncStatus == .syncing {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11.5, weight: .bold))
                        }
                        Text("Refresh")
                            .scaledFont(size: 12, weight: .bold, design: .rounded)
                    }
                    .foregroundStyle(sky)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(sky.opacity(0.13))
                            .overlay(Capsule().strokeBorder(sky.opacity(0.30), lineWidth: 1))
                    )
                    .silkyHover(cornerRadius: 999, glowColor: sky, hoverScale: 1.04)
                }
                .silkyTactile(pressedScale: 0.96)
                .disabled(store.cloudSyncStatus == .syncing)
            }

            let rows = store.sortedLeagueStandings()
            VStack(spacing: 9) {
                ForEach(rows) { row in
                    podiumRow(row)
                }
            }
        }
    }

    private func podiumRow(_ row: LeagueStandingRow) -> some View {
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let rankStyle = rankBadgeStyle(for: row.rank)

        return HStack(spacing: 12) {
            // Gold / Silver / Bronze Podium Medal or Rank Number
            ZStack {
                if row.rank <= 3 {
                    Circle()
                        .fill(rankStyle.color.opacity(0.18))
                        .overlay(Circle().strokeBorder(rankStyle.color.opacity(0.55), lineWidth: 1.2))
                        .frame(width: 28, height: 28)
                    if row.rank == 1 {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(rankStyle.color)
                    } else {
                        Text("\(row.rank)")
                            .scaledFont(size: 12.5, weight: .bold, design: .monospaced)
                            .monospacedDigit()
                            .foregroundStyle(rankStyle.color)
                    }
                } else {
                    Text("\(row.rank)")
                        .scaledFont(size: 13, weight: .bold, design: .monospaced)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 28)
                }
            }

            PlayAvatarCrestView(avatarId: row.avatarId, frameId: row.avatarFrameId, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(row.name)
                        .scaledFont(size: 14.5, weight: row.isCurrentUser ? .bold : .semibold, design: .rounded)
                        .lineLimit(1)
                    if row.avatarId == .diamondAstrolabe {
                        Text("Aurora")
                            .scaledFont(size: 10, weight: .bold, design: .rounded)
                            .foregroundStyle(Color(red: 0.39, green: 0.82, blue: 1.0))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color(red: 0.39, green: 0.82, blue: 1.0).opacity(0.16)))
                    }
                    if row.isCurrentUser {
                        Text("You")
                            .scaledFont(size: 10.5, weight: .bold, design: .rounded)
                            .foregroundStyle(emerald)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(emerald.opacity(0.16)))
                    }
                }
                Text(row.tag)
                    .scaledFont(size: 12, weight: .regular, design: .rounded)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 4) {
                Text("\(row.weeklyXP)")
                    .scaledFont(size: 14, weight: .bold, design: .monospaced)
                    .monospacedDigit()
                Text("XP")
                    .scaledFont(size: 11, weight: .bold, design: .monospaced)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(row.isCurrentUser ? sky.opacity(0.16) : Color.primary.opacity(0.05))
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(row.isCurrentUser ? sky.opacity(colorScheme == .dark ? 0.14 : 0.10) : Color.primary.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(
                            row.isCurrentUser ? sky.opacity(0.50) : Color.primary.opacity(0.08),
                            lineWidth: row.isCurrentUser ? 1.3 : 1
                        )
                )
        )
        .silkyHover(cornerRadius: 15, glowColor: row.isCurrentUser ? sky : rankStyle.color, hoverScale: 1.012, showSheen: false)
    }

    private func rankBadgeStyle(for rank: Int) -> (color: Color, label: String) {
        switch rank {
        case 1: return (Color(red: 0.96, green: 0.68, blue: 0.08), "Gold")
        case 2: return (Color(red: 0.68, green: 0.74, blue: 0.80), "Silver")
        case 3: return (Color(red: 0.80, green: 0.48, blue: 0.24), "Bronze")
        default: return (.secondary, "")
        }
    }

    // MARK: - Invite & Room Share Card

    private var inviteAndRoomCard: some View {
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        return HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(sky.opacity(0.14))
                    .frame(width: 40, height: 40)
                Image(systemName: "person.2.wave.2.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(sky)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(store.isUsingCloudLeague ? "Shared Room · \(store.playProfile.cloudRoomCode)" : "Rival Share Code")
                    .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                Text(store.rivalPasscode)
                    .scaledFont(size: 12, weight: .semibold, design: .monospaced)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                copyPasscodeToClipboard(store.rivalPasscode)
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    copiedNotice = true
                }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    withAnimation(.easeOut(duration: 0.2)) {
                        copiedNotice = false
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: copiedNotice ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11.5, weight: .bold))
                    Text(copiedNotice ? "Copied" : "Copy Code")
                        .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                }
                .foregroundStyle(copiedNotice ? emerald : .primary)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(copiedNotice ? emerald.opacity(0.16) : Color.primary.opacity(0.07))
                        .overlay(
                            Capsule()
                                .strokeBorder(copiedNotice ? emerald.opacity(0.40) : Color.primary.opacity(0.14), lineWidth: 1)
                        )
                )
                .silkyHover(cornerRadius: 999, glowColor: copiedNotice ? emerald : sky, hoverScale: 1.035)
            }
            .silkyTactile(pressedScale: 0.96)
        }
        .padding(16)
        .goldenGateSurface(cornerRadius: 16)
    }

    private func copyPasscodeToClipboard(_ value: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
        #elseif canImport(UIKit)
        UIPasteboard.general.string = value
        #endif
    }
}

// MARK: - Interactive Collector Trophy Showcase Card

private struct TierTrophyShowcaseTile: View {
    let tier: LeagueTier
    let isActive: Bool
    let isUnlocked: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered: Bool = false

    var body: some View {
        let tierColor = PlayPalette.tierColor(for: tier)
        let lit = isActive || isHovered

        VStack(spacing: 6) {
            LeagueTierTrophyEmblem(
                tier: tier,
                size: isActive ? 54 : 46,
                isHighlighted: lit
            )
            .scaleEffect(isHovered && !reduceMotion ? 1.10 : 1.0)
            .offset(y: isHovered && !reduceMotion ? -2.5 : 0)

            VStack(spacing: 2) {
                Text(tier.displayName)
                    .scaledFont(size: 12.5, weight: lit ? .bold : .semibold, design: .rounded)
                    .foregroundStyle(lit ? .primary : .secondary)
                Text(tier.thresholdBadgeLabel)
                    .scaledFont(size: 10, weight: .bold, design: .monospaced)
                    .monospacedDigit()
                    .foregroundStyle(lit ? tierColor : .secondary.opacity(0.75))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .opacity(lit ? 1.0 : (isUnlocked ? 0.80 : 0.48))
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    lit
                    ? LinearGradient(
                        colors: [
                            tierColor.opacity(colorScheme == .dark ? 0.22 : 0.14),
                            tierColor.opacity(colorScheme == .dark ? 0.08 : 0.04)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    : LinearGradient(
                        colors: [Color.primary.opacity(0.035), Color.primary.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            lit ? tierColor.opacity(isActive ? 0.65 : 0.45) : Color.primary.opacity(0.08),
                            lineWidth: isActive ? 1.5 : 1
                        )
                )
        )
        .shadow(
            color: lit ? tierColor.opacity(colorScheme == .dark ? 0.28 : 0.18) : .clear,
            radius: isHovered ? 12 : (isActive ? 8 : 0),
            y: isHovered ? 5 : 3
        )
        .animation(.spring(response: 0.34, dampingFraction: 0.84), value: isHovered)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
