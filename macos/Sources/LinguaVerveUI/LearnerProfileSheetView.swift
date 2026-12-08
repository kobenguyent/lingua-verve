import SwiftUI
import LinguaVerveCore

/// Zero-Login Learner Profile & Settings Sheet (Spec 004).
/// Syncs Display Name directly with `CurriculumStore.learnerState.learnerName` (shared with Certificates & League).
public struct LearnerProfileSheetView: View {
    @Bindable var store: CurriculumStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var nameInput: String = ""
    @State private var selectedAvatar: PlayAvatarID = .owl
    @State private var selectedGoal: Int = 50
    @State private var soundEnabled: Bool = true
    @State private var roomCodeInput: String = "global"
    @State private var cloudSyncEnabled: Bool = true
    @State private var showResetConfirmation: Bool = false

    public init(store: CurriculumStore) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("LEARNER PROFILE")
                            .scaledFont(size: 11.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(PlayPalette.readableSky(for: colorScheme))
                        Text("Your Study Identity")
                            .scaledFont(size: 22, weight: .bold, design: .rounded)
                        Text("Saved 100% locally on your device — no login required. Shared across League Rank and Certificates.")
                            .scaledFont(size: 13.5, weight: .regular, design: .rounded)
                            .foregroundStyle(.secondary)
                    }

                    // Display Name
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Display Name")
                            .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                        TextField("Enter your name…", text: $nameInput)
                            .textFieldStyle(.roundedBorder)
                            .scaledFont(size: 14.5, weight: .medium, design: .rounded)
                    }

                    // 6 Bespoke Crest Avatars
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Choose Crest Emblem")
                            .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                            ForEach(PlayAvatarID.allCases) { avatar in
                                let active = selectedAvatar == avatar
                                Button {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                        selectedAvatar = avatar
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        PlayAvatarCrestView(avatarId: avatar, size: 42)
                                        Text(avatar.displayName)
                                            .scaledFont(size: 12, weight: active ? .bold : .medium, design: .rounded)
                                            .foregroundStyle(active ? .primary : .secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(active ? PlayPalette.readableSky(for: colorScheme).opacity(0.14) : Color.primary.opacity(0.04))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .strokeBorder(active ? PlayPalette.readableSky(for: colorScheme) : Color.clear, lineWidth: 1.5)
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Daily XP Goal
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Daily XP Target")
                            .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                        HStack(spacing: 10) {
                            ForEach([(30, "Casual"), (50, "Regular"), (100, "Intensive")], id: \.0) { xp, label in
                                let active = selectedGoal == xp
                                Button {
                                    selectedGoal = xp
                                } label: {
                                    VStack(spacing: 2) {
                                        Text(label)
                                            .scaledFont(size: 13, weight: .bold, design: .rounded)
                                        Text("\(xp) XP/day")
                                            .scaledFont(size: 11.5, weight: .medium, design: .monospaced)
                                            .monospacedDigit()
                                    }
                                    .foregroundStyle(active ? PlayPalette.readableSky(for: colorScheme) : .secondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(active ? PlayPalette.readableSky(for: colorScheme).opacity(0.14) : Color.primary.opacity(0.04))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .strokeBorder(active ? PlayPalette.readableSky(for: colorScheme).opacity(0.55) : Color.clear, lineWidth: 1.2)
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Toggle(isOn: $soundEnabled) {
                        Text("Tactile Completion Chimes")
                            .scaledFont(size: 14, weight: .semibold, design: .rounded)
                    }
                    .toggleStyle(.switch)

                    Divider().opacity(0.4)

                    // Live Cloudflare D1 Sync & Optional Room Code
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: $cloudSyncEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Live Cloud League Sync (Cloudflare D1)")
                                    .scaledFont(size: 14, weight: .semibold, design: .rounded)
                                Text("Sync XP & attempts across MacBooks with zero login.")
                                    .scaledFont(size: 12, weight: .regular, design: .rounded)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.switch)

                        if cloudSyncEnabled {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Leaderboard Room Code")
                                    .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                                TextField("global (shared default) or e.g. family", text: $roomCodeInput)
                                    .textFieldStyle(.roundedBorder)
                                    .scaledFont(size: 13.5, weight: .medium, design: .monospaced)
                                Text("Leave as \"global\" for the shared board, or enter a custom room code to compete privately.")
                                    .scaledFont(size: 11.5, weight: .regular, design: .rounded)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Divider().opacity(0.4)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Reset Play Progress")
                                .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                            Text("Resets XP to 0, Streak to 0, Bronze League, and locks topics back to A1 Topic 1.")
                                .scaledFont(size: 12, weight: .regular, design: .rounded)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(role: .destructive) {
                            showResetConfirmation = true
                        } label: {
                            Text("Reset to Default")
                                .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                        }
                        .buttonStyle(.bordered)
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
                Text("Your display name, avatar, and sound settings are kept. XP, streak, daily quests, and unlocked topics will reset to A1 Topic 1.")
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
                            dailyXPGoal: selectedGoal,
                            soundEffectsEnabled: soundEnabled,
                            roomCode: roomCodeInput,
                            cloudSyncEnabled: cloudSyncEnabled
                        )
                        dismiss()
                    }
                    .scaledFont(size: 13.5, weight: .bold, design: .rounded)
                }
            }
        }
        .onAppear {
            nameInput = store.learnerState.learnerName ?? ""
            selectedAvatar = store.playProfile.avatarId
            selectedGoal = store.playProfile.dailyXPGoal
            soundEnabled = store.playProfile.soundEffectsEnabled
            roomCodeInput = store.playProfile.cloudRoomCode
            cloudSyncEnabled = store.playProfile.cloudSyncEnabled
        }
        #if os(macOS)
        .frame(minWidth: 440, idealWidth: 480, minHeight: 500, idealHeight: 560)
        #endif
    }
}
