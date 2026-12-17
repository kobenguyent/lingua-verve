import SwiftUI
import LinguaVerveCore
#if os(macOS)
import AppKit
#endif

/// Zero-Login Learner Profile, Collector Medallion Showcase & Study Companion Sheet (Issue #9).
/// Syncs Display Name, Exclusive Medallion, and Prestige Frame with `CurriculumStore` + Cloudflare D1 League.
public struct LearnerProfileSheetView: View {
    @Bindable var store: CurriculumStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private enum ProfileSectionTab: String, CaseIterable, Identifiable {
        case medallions
        case frames
        case settings
        var id: String { rawValue }
        var title: String {
            switch self {
            case .medallions: return "Medallions"
            case .frames: return "Prestige Frames"
            case .settings: return "Settings"
            }
        }
    }

    @State private var activeTab: ProfileSectionTab = .medallions
    @State private var nameInput: String = ""
    @State private var selectedAvatar: PlayAvatarID = .owl
    @State private var selectedFrame: PlayAvatarFrameID = .classic
    @State private var inspectedLockedAvatar: PlayAvatarID? = nil
    @State private var inspectedLockedFrame: PlayAvatarFrameID? = nil
    @State private var selectedGoal: Int = 50
    @State private var soundEnabled: Bool = true
    @State private var roomCodeInput: String = "global"
    @State private var cloudSyncEnabled: Bool = true
    @State private var showResetConfirmation: Bool = false

    public init(store: CurriculumStore) {
        self.store = store
    }

    private var unlockedAvatarCount: Int {
        PlayAvatarID.allCases.filter { store.isAvatarUnlocked($0) }.count
    }

    private var unlockedFrameCount: Int {
        PlayAvatarFrameID.allCases.filter { store.isFrameUnlocked($0) }.count
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    identityHeroCard

                    // Segmented section picker
                    HStack(spacing: 6) {
                        ForEach(ProfileSectionTab.allCases) { tab in
                            let isSelected = activeTab == tab
                            let badge: String? = {
                                switch tab {
                                case .medallions: return "\(unlockedAvatarCount)/\(PlayAvatarID.allCases.count)"
                                case .frames: return "\(unlockedFrameCount)/\(PlayAvatarFrameID.allCases.count)"
                                case .settings: return nil
                                }
                            }()
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                    activeTab = tab
                                    inspectedLockedAvatar = nil
                                    inspectedLockedFrame = nil
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Text(tab.title)
                                        .lvFont(13, weight: .semibold)
                                    if let badge {
                                        Text(badge)
                                            .lvFont(11, weight: .bold, monospacedDigits: true)
                                            .foregroundStyle(isSelected ? .primary : .secondary)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(Color.primary.opacity(isSelected ? 0.14 : 0.06)))
                                    }
                                }
                                .foregroundStyle(isSelected ? .primary : .secondary)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isSelected ? LVPalette.surfaceElevated(for: colorScheme) : Color.clear)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(isSelected ? LVPalette.hairline(for: colorScheme) : Color.clear, lineWidth: 1)
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer(minLength: 0)
                    }

                    switch activeTab {
                    case .medallions:
                        medallionsSection
                    case .frames:
                        framesSection
                    case .settings:
                        settingsSection
                    }
                }
                .padding(24)
            }
            .confirmationDialog(
                "Reset Play Path progress & XP to 0?",
                isPresented: $showResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("Reset XP & Progress", role: .destructive) {
                    store.resetPlayProgress()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your display name, unlocked collector medallions, prestige frames, and sound settings are kept. XP, streak, daily quests, and unlocked topics will reset to A1 Topic 1.")
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save Profile") {
                        store.updatePlayProfile(
                            name: nameInput,
                            avatarId: selectedAvatar,
                            avatarFrameId: selectedFrame,
                            dailyXPGoal: selectedGoal,
                            soundEffectsEnabled: soundEnabled,
                            roomCode: roomCodeInput,
                            cloudSyncEnabled: cloudSyncEnabled
                        )
                        dismiss()
                    }
                    .lvFont(13.5, weight: .bold)
                }
            }
        }
        .onAppear {
            nameInput = store.learnerState.learnerName ?? ""
            selectedAvatar = store.playProfile.avatarId
            selectedFrame = store.playProfile.avatarFrameId
            selectedGoal = store.playProfile.dailyXPGoal
            soundEnabled = store.playProfile.soundEffectsEnabled
            roomCodeInput = store.playProfile.cloudRoomCode
            cloudSyncEnabled = store.playProfile.cloudSyncEnabled
        }
        #if os(macOS)
        .frame(minWidth: 740, idealWidth: 820, minHeight: 620, idealHeight: 720)
        #endif
    }

    // MARK: - Hero Identity Showcase

    private var identityHeroCard: some View {
        let emerald = LVPalette.emerald(for: colorScheme)
        let rarityColor = color(for: selectedAvatar.rarity)
        let rankSnap = store.currentRankProgress
        let displayName = nameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? store.displayLearnerName
            : nameInput.trimmingCharacters(in: .whitespacesAndNewlines)

        return HStack(alignment: .center, spacing: 18) {
            PlayAvatarCrestView(avatarId: selectedAvatar, frameId: selectedFrame, size: 76)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(displayName)
                        .lvFont(20, weight: .bold)
                        .lineLimit(1)
                    Text(selectedAvatar.rarity.displayName.uppercased())
                        .lvFont(10, weight: .heavy)
                        .tracking(0.6)
                        .foregroundStyle(rarityColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(rarityColor.opacity(0.16))
                                .overlay(Capsule().strokeBorder(rarityColor.opacity(0.40), lineWidth: 1))
                        )
                }

                Text("\(selectedAvatar.displayName) · \(selectedFrame.displayName) · \(rankSnap.divisionTitle)")
                    .lvFont(13, weight: .medium)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                if let perk = selectedAvatar.perk {
                    HStack(spacing: 6) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(emerald)
                        Text("\(perk.title): \(perk.shortBadge)")
                            .lvFont(12.5, weight: .semibold)
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(emerald.opacity(0.12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(emerald.opacity(0.32), lineWidth: 1)
                            )
                    )
                    .padding(.top, 2)
                } else {
                    Text("Unlock & equip any Collector Medallion below to activate its Study Companion perk.")
                        .lvFont(12, weight: .regular)
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(unlockedAvatarCount) / \(PlayAvatarID.allCases.count)")
                    .lvFont(18, weight: .bold, monospacedDigits: true)
                Text("Unlocked")
                    .lvFont(11.5, weight: .medium)
                    .foregroundStyle(.secondary)
                Text("\(store.playProfile.totalXP) XP")
                    .lvFont(12, weight: .bold, monospacedDigits: true)
                    .foregroundStyle(LVPalette.skyGlow(for: colorScheme))
                    .padding(.top, 4)
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LVPalette.surfaceSubtle(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                )
        )
    }

    // MARK: - Tab 1: Collector Medallions & Starter Crests

    private var medallionsSection: some View {
        let sky = LVPalette.sapphire(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)

        return VStack(alignment: .leading, spacing: 18) {
            if let locked = inspectedLockedAvatar {
                let snap = store.avatarProgress(for: locked)
                let rarityColor = color(for: locked.rarity)
                HStack(alignment: .center, spacing: 14) {
                    PlayAvatarCrestView(avatarId: locked, frameId: .classic, size: 54)
                        .saturation(0.45)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.secondary)
                            Text(locked.displayName)
                                .lvFont(15, weight: .bold)
                            Text(locked.rarity.displayName.uppercased())
                                .lvFont(9.5, weight: .heavy)
                                .foregroundStyle(rarityColor)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(rarityColor.opacity(0.16)))
                        }
                        Text("Challenge: \(snap.requirementSummary)")
                            .lvFont(12.5, weight: .medium)
                            .foregroundStyle(.secondary)
                        if let perk = locked.perk {
                            Text("⚡ \(perk.title): \(perk.detail)")
                                .lvFont(12, weight: .semibold)
                                .foregroundStyle(emerald)
                        }
                    }
                    Spacer(minLength: 4)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(sky.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(sky.opacity(0.28), lineWidth: 1)
                        )
                )
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("EXCLUSIVE COLLECTOR MEDALLIONS")
                        .lvFont(11.5, weight: .bold)
                        .tracking(0.8)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Each grants 1 active Study Companion perk")
                        .lvFont(11.5, weight: .medium)
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 158), spacing: 12), count: 4), spacing: 12) {
                    ForEach(PlayAvatarID.exclusiveCases) { avatar in
                        let snap = store.avatarProgress(for: avatar)
                        let isEquipped = selectedAvatar == avatar
                        let rarityColor = color(for: avatar.rarity)

                        CollectorMedallionHoverCard(
                            avatar: avatar,
                            frameId: isEquipped ? selectedFrame : .classic,
                            snapshot: snap,
                            isEquipped: isEquipped,
                            rarityColor: rarityColor,
                            accentSky: sky,
                            emerald: emerald
                        ) {
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                                if snap.isUnlocked {
                                    selectedAvatar = avatar
                                    inspectedLockedAvatar = nil
                                } else {
                                    inspectedLockedAvatar = avatar
                                }
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("CLASSIC STARTER CRESTS · FREE FROM DAY 1")
                    .lvFont(11.5, weight: .bold)
                    .tracking(0.8)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                    ForEach(PlayAvatarID.starterCases) { avatar in
                        let active = selectedAvatar == avatar
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                selectedAvatar = avatar
                                inspectedLockedAvatar = nil
                            }
                        } label: {
                            VStack(spacing: 6) {
                                PlayAvatarCrestView(
                                    avatarId: avatar,
                                    frameId: active ? selectedFrame : .classic,
                                    size: 38
                                )
                                Text(avatar.displayName)
                                    .lvFont(11, weight: active ? .bold : .medium)
                                    .foregroundStyle(active ? .primary : .secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .padding(.horizontal, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(active ? sky.opacity(0.14) : LVPalette.surfaceSubtle(for: colorScheme))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(active ? sky : Color.clear, lineWidth: 1.4)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Tab 2: Prestige Frames

    private var framesSection: some View {
        let sky = LVPalette.sapphire(for: colorScheme)

        return VStack(alignment: .leading, spacing: 14) {
            if let lockedFrame = inspectedLockedFrame {
                let snap = store.frameProgress(for: lockedFrame)
                HStack(spacing: 12) {
                    PlayAvatarCrestView(avatarId: selectedAvatar, frameId: lockedFrame, size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("🔒 \(lockedFrame.displayName)")
                            .lvFont(14.5, weight: .bold)
                        Text("Challenge: \(snap.requirementSummary) (\(snap.progressLabel))")
                            .lvFont(12.5, weight: .medium)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(sky.opacity(0.08))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(sky.opacity(0.28), lineWidth: 1))
                )
            }

            Text("PRESTIGE RINGS · VISIBLE IN TOP BAR & LEADERBOARD")
                .lvFont(11.5, weight: .bold)
                .tracking(0.8)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(PlayAvatarFrameID.allCases) { frame in
                    let snap = store.frameProgress(for: frame)
                    let active = selectedFrame == frame

                    PrestigeFrameHoverCard(
                        avatarId: selectedAvatar,
                        frame: frame,
                        snapshot: snap,
                        isEquipped: active,
                        rarityColor: color(for: frame.rarity),
                        accentSky: sky
                    ) {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                            if snap.isUnlocked {
                                selectedFrame = frame
                                inspectedLockedFrame = nil
                            } else {
                                inspectedLockedFrame = frame
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Tab 3: Study & Sync Settings

    private var settingsSection: some View {
        let sky = LVPalette.sapphire(for: colorScheme)

        return VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Display Name")
                    .lvFont(13.5, weight: .bold)
                TextField("Enter your name…", text: $nameInput)
                    .textFieldStyle(.roundedBorder)
                    .lvFont(14.5, weight: .medium)
                Text("Saved 100% locally on your device — no login required. Shared across League Rank and Certificates.")
                    .lvFont(12, weight: .regular)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Daily XP Target")
                    .lvFont(13.5, weight: .bold)
                HStack(spacing: 10) {
                    ForEach([(50, "Casual · 15m"), (100, "Regular · 25m"), (200, "Intensive · 45m")], id: \.0) { xp, label in
                        let active = selectedGoal == xp
                        Button {
                            selectedGoal = xp
                        } label: {
                            VStack(spacing: 2) {
                                Text(label)
                                    .lvFont(13, weight: .bold)
                                Text("\(xp) XP/day")
                                    .lvFont(11.5, weight: .medium, monospacedDigits: true)
                            }
                            .foregroundStyle(active ? sky : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(active ? sky.opacity(0.14) : LVPalette.surfaceSubtle(for: colorScheme))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(active ? sky.opacity(0.55) : Color.clear, lineWidth: 1.2)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Toggle(isOn: $soundEnabled) {
                Text("Tactile Completion Chimes")
                    .lvFont(14, weight: .semibold)
            }
            .toggleStyle(.switch)

            Divider().opacity(0.4)

            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: $cloudSyncEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Live Cloud League Sync (Cloudflare D1)")
                            .lvFont(14, weight: .semibold)
                        Text("Sync XP, Collector Medallions & Prestige Frames across devices with zero login.")
                            .lvFont(12, weight: .regular)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                if cloudSyncEnabled {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Leaderboard Room Code")
                            .lvFont(12.5, weight: .bold)
                        TextField("global (shared default) or e.g. family", text: $roomCodeInput)
                            .textFieldStyle(.roundedBorder)
                            .lvFont(13.5, weight: .medium, monospacedDigits: true)
                        Text("Leave as \"global\" for the shared board, or enter a custom room code to compete privately.")
                            .lvFont(11.5, weight: .regular)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Divider().opacity(0.4)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Reset Play Progress")
                        .lvFont(13.5, weight: .bold)
                    Text("Resets XP to 0, Streak to 0, Bronze League, and locks topics back to A1 Topic 1 (unlocked collector medallions are preserved).")
                        .lvFont(12, weight: .regular)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(role: .destructive) {
                    showResetConfirmation = true
                } label: {
                    Text("Reset to Default")
                        .lvFont(12.5, weight: .bold)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func color(for rarity: PlayAvatarRarity) -> Color {
        switch rarity {
        case .starter:   return .secondary
        case .rare:      return LVPalette.skyGlow(for: colorScheme)
        case .epic:      return Color(red: 0.75, green: 0.35, blue: 0.95)
        case .legendary: return LVPalette.gold(for: colorScheme)
        case .mythic:    return Color(red: 0.39, green: 0.82, blue: 1.0)
        }
    }
}

// MARK: - Interactive 3D-Tilt Collector Medallion Hover Card (0% Idle CPU)

private struct CollectorMedallionHoverCard: View {
    let avatar: PlayAvatarID
    let frameId: PlayAvatarFrameID
    let snapshot: CollectorProgressSnapshot
    let isEquipped: Bool
    let rarityColor: Color
    let accentSky: Color
    let emerald: Color
    let onTap: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isHovered: Bool = false
    @State private var hoverPoint: CGPoint = CGPoint(x: 0.5, y: 0.5)
    @State private var sheenProgress: CGFloat = -1.2
    @State private var cardSize: CGSize = CGSize(width: 176, height: 214)

    private var tiltX: Double {
        guard isHovered, !reduceMotion else { return 0 }
        return Double(0.5 - hoverPoint.y) * 12.0
    }

    private var tiltY: Double {
        guard isHovered, !reduceMotion else { return 0 }
        return Double(hoverPoint.x - 0.5) * 14.0
    }

    private var borderGradient: LinearGradient {
        if avatar.rarity == .mythic && isHovered {
            return LinearGradient(
                colors: [
                    Color(red: 0.39, green: 0.82, blue: 1.0),
                    Color(red: 0.75, green: 0.35, blue: 0.95),
                    Color(red: 0.39, green: 0.82, blue: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        let edgeColor = isHovered ? rarityColor.opacity(0.88) : (isEquipped ? accentSky : LVPalette.hairline(for: colorScheme))
        return LinearGradient(
            colors: [edgeColor, isHovered ? rarityColor.opacity(0.38) : edgeColor],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let showFullColor = snapshot.isUnlocked || isHovered

        Button(action: onTap) {
            VStack(spacing: 8) {
                HStack {
                    Text(avatar.rarity.displayName.uppercased())
                        .lvFont(9, weight: .heavy)
                        .foregroundStyle(rarityColor)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule()
                                .fill(rarityColor.opacity(isHovered ? 0.24 : 0.15))
                                .overlay(Capsule().strokeBorder(rarityColor.opacity(isHovered ? 0.55 : 0.0), lineWidth: 0.8))
                        )
                    Spacer()
                    if isEquipped {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(accentSky)
                    } else if !snapshot.isUnlocked {
                        Image(systemName: isHovered ? "sparkles" : "lock.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(isHovered ? rarityColor : .secondary)
                    }
                }

                // Luminous 3D-enamel medallion with hover aura & pop-out depth
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    rarityColor.opacity(isHovered ? (isDark ? 0.44 : 0.28) : (snapshot.isUnlocked ? 0.16 : 0.0)),
                                    rarityColor.opacity(0.0)
                                ],
                                center: .center,
                                startRadius: 8,
                                endRadius: 48
                            )
                        )
                        .frame(width: 90, height: 90)
                        .scaleEffect(isHovered ? 1.15 : 0.90)

                    PlayAvatarCrestView(
                        avatarId: avatar,
                        frameId: isEquipped ? frameId : .classic,
                        size: 70
                    )
                    .saturation(showFullColor ? 1.0 : 0.28)
                    .opacity(showFullColor ? 1.0 : 0.76)
                    .scaleEffect(isHovered ? 1.11 : 1.0)
                    .shadow(
                        color: isHovered
                            ? rarityColor.opacity(isDark ? 0.52 : 0.34)
                            : Color.black.opacity(isDark ? 0.30 : 0.10),
                        radius: isHovered ? 14 : 5,
                        y: isHovered ? 6 : 2
                    )
                }
                .frame(height: 76)

                Text(avatar.displayName)
                    .lvFont(13.5, weight: .bold)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.88)

                if let perk = avatar.perk {
                    Text(perk.shortBadge)
                        .lvFont(10.5, weight: .semibold)
                        .foregroundStyle((snapshot.isUnlocked || isHovered) ? emerald : .secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .frame(minHeight: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(((snapshot.isUnlocked || isHovered) ? emerald : Color.primary).opacity(isHovered ? 0.14 : 0.09))
                        )
                }

                Spacer(minLength: 0)

                if !snapshot.isUnlocked {
                    VStack(spacing: 4) {
                        Text(snapshot.progressLabel)
                            .lvFont(10.5, weight: .medium, monospacedDigits: true)
                            .foregroundStyle(isHovered ? .primary : .secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.09))
                                Capsule()
                                    .fill(isHovered ? rarityColor : accentSky)
                                    .frame(width: max(4, geo.size.width * snapshot.progressFraction))
                            }
                        }
                        .frame(height: 4)
                    }
                } else {
                    Text(isEquipped ? "Equipped" : (isHovered ? "Click to Equip" : "Tap to equip"))
                        .lvFont(11, weight: .semibold)
                        .foregroundStyle(isEquipped ? accentSky : (isHovered ? rarityColor : .secondary))
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 214)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            isHovered
                                ? rarityColor.opacity(isDark ? 0.11 : 0.07)
                                : (isEquipped ? accentSky.opacity(0.12) : LVPalette.surfaceSubtle(for: colorScheme))
                        )

                    // Cursor-tracking spotlight glow on hover
                    if isHovered {
                        RadialGradient(
                            colors: [
                                rarityColor.opacity(isDark ? 0.22 : 0.14),
                                Color.clear
                            ],
                            center: UnitPoint(x: hoverPoint.x, y: hoverPoint.y),
                            startRadius: 4,
                            endRadius: 130
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    // One-shot diagonal glass specular sheen sweep on hover entry
                    if !reduceMotion {
                        GeometryReader { geo in
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.0),
                                    Color.white.opacity(isDark ? 0.20 : 0.45),
                                    Color.white.opacity(0.0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: geo.size.width * 0.55)
                            .rotationEffect(.degrees(24))
                            .offset(x: sheenProgress * geo.size.width * 1.45)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .allowsHitTesting(false)
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(borderGradient, lineWidth: isHovered ? 1.6 : (isEquipped ? 1.6 : 1))
            )
            .shadow(
                color: isHovered ? rarityColor.opacity(isDark ? 0.28 : 0.16) : Color.clear,
                radius: isHovered ? 16 : 0,
                y: isHovered ? 7 : 0
            )
            .scaleEffect(isHovered ? 1.032 : 1.0)
            .offset(y: isHovered ? -3 : 0)
            .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
            .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .zIndex(isHovered ? 10 : 0)
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { cardSize = geo.size }
                    .onChange(of: geo.size) { _, newSize in cardSize = newSize }
            }
        }
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active(let loc):
                let nx = max(0, min(1, loc.x / max(1, cardSize.width)))
                let ny = max(0, min(1, loc.y / max(1, cardSize.height)))
                if !isHovered {
                    #if os(macOS)
                    NSCursor.pointingHand.push()
                    #endif
                    sheenProgress = -1.2
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.78)) {
                        isHovered = true
                        hoverPoint = CGPoint(x: nx, y: ny)
                    }
                    if !reduceMotion {
                        withAnimation(.easeOut(duration: 0.55)) {
                            sheenProgress = 1.4
                        }
                    }
                } else {
                    withAnimation(.interactiveSpring(response: 0.16, dampingFraction: 0.84)) {
                        hoverPoint = CGPoint(x: nx, y: ny)
                    }
                }
            case .ended:
                if isHovered {
                    #if os(macOS)
                    NSCursor.pop()
                    #endif
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                        isHovered = false
                        hoverPoint = CGPoint(x: 0.5, y: 0.5)
                    }
                }
            }
        }
        .onDisappear {
            if isHovered {
                #if os(macOS)
                NSCursor.pop()
                #endif
                isHovered = false
            }
        }
    }
}

// MARK: - Interactive Prestige Frame Hover Card (0% Idle CPU)

private struct PrestigeFrameHoverCard: View {
    let avatarId: PlayAvatarID
    let frame: PlayAvatarFrameID
    let snapshot: CollectorProgressSnapshot
    let isEquipped: Bool
    let rarityColor: Color
    let accentSky: Color
    let onTap: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered: Bool = false

    var body: some View {
        let isDark = colorScheme == .dark
        Button(action: onTap) {
            HStack(spacing: 14) {
                PlayAvatarCrestView(avatarId: avatarId, frameId: frame, size: 54)
                    .opacity((snapshot.isUnlocked || isHovered) ? 1.0 : 0.74)
                    .scaleEffect(isHovered ? 1.08 : 1.0)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(frame.displayName)
                            .lvFont(14, weight: .bold)
                            .foregroundStyle(.primary)
                        if !snapshot.isUnlocked {
                            Image(systemName: isHovered ? "sparkles" : "lock.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(isHovered ? rarityColor : .secondary)
                        } else if isEquipped {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(accentSky)
                        }
                    }
                    Text(snapshot.isUnlocked ? (isEquipped ? "Equipped" : "Click to equip") : frame.unlockSummary)
                        .lvFont(12, weight: .medium)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    if !snapshot.isUnlocked {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.08))
                                Capsule()
                                    .fill(isHovered ? rarityColor : accentSky)
                                    .frame(width: max(4, geo.size.width * snapshot.progressFraction))
                            }
                        }
                        .frame(height: 4)
                        .padding(.top, 2)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(isHovered ? rarityColor.opacity(isDark ? 0.11 : 0.07) : (isEquipped ? accentSky.opacity(0.12) : LVPalette.surfaceSubtle(for: colorScheme)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(isHovered ? rarityColor.opacity(0.75) : (isEquipped ? accentSky : LVPalette.hairline(for: colorScheme)), lineWidth: (isHovered || isEquipped) ? 1.6 : 1)
                    )
            )
            .shadow(color: isHovered ? rarityColor.opacity(isDark ? 0.22 : 0.12) : .clear, radius: isHovered ? 12 : 0, y: isHovered ? 5 : 0)
            .scaleEffect(isHovered ? 1.02 : 1.0)
            .offset(y: isHovered ? -2 : 0)
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            #if os(macOS)
            if hovering && !isHovered {
                NSCursor.pointingHand.push()
            } else if !hovering && isHovered {
                NSCursor.pop()
            }
            #endif
            withAnimation(.spring(response: 0.26, dampingFraction: 0.80)) {
                isHovered = hovering
            }
        }
        .onDisappear {
            if isHovered {
                #if os(macOS)
                NSCursor.pop()
                #endif
                isHovered = false
            }
        }
    }
}
