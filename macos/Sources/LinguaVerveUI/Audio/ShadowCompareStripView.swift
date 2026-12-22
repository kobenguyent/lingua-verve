import SwiftUI
import LinguaVerveCore

/// Compact Golden Gate Editorial listening transport + `ShadowCompare` pronunciation strip.
/// Provides Studio source badge, Play/Pause, -5s, Loop, Slow toggle, and privacy-first local
/// Record -> Compare (Native -> You) playback with optional on-device missed-word chips.
public struct ShadowCompareStripView: View {
    public let targetText: String
    public let languageId: String
    public let trackId: String?
    public let accentOverride: String?
    public let allowShadowing: Bool
    public let onPlayStarted: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var audio = NativeAudioEngine.shared
    @State private var recorder = ShadowingRecorderService()
    @State private var slowMode: Bool = false

    public init(
        targetText: String,
        languageId: String,
        trackId: String? = nil,
        accentOverride: String? = nil,
        allowShadowing: Bool = true,
        onPlayStarted: (() -> Void)? = nil
    ) {
        self.targetText = targetText
        self.languageId = languageId
        self.trackId = trackId
        self.accentOverride = accentOverride
        self.allowShadowing = allowShadowing
        self.onPlayStarted = onPlayStarted
    }

    private var isPlayingThis: Bool {
        audio.currentlySpeakingText == targetText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var resolvedSource: AudioPlaybackSource {
        audio.resolvePlaybackSource(
            text: targetText,
            languageId: languageId,
            trackId: trackId
        )
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                sourceBadge

                // Play / Pause
                Button {
                    recorder.stopPlaybackOnly()
                    if isPlayingThis && audio.activePlaybackSource == .studioPack {
                        audio.togglePauseResume()
                    } else {
                        onPlayStarted?()
                        audio.speak(
                            targetText,
                            languageId: languageId,
                            slow: slowMode,
                            accentOverride: accentOverride,
                            trackId: trackId
                        )
                    }
                } label: {
                    Image(systemName: (isPlayingThis && !audio.isPaused) ? "pause.fill" : "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(LVPalette.surfaceElevated(for: colorScheme)))
                }
                .buttonStyle(.plain)
                .help(isPlayingThis && !audio.isPaused ? "Pause" : "Play")

                // -5s replay
                if isPlayingThis && audio.playbackDuration > 2 {
                    Button {
                        audio.seek(by: -5)
                    } label: {
                        Image(systemName: "gobackward.5")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Back 5 seconds")
                }

                // Slow / Natural pace
                Button {
                    slowMode.toggle()
                    if isPlayingThis {
                        audio.speak(
                            targetText,
                            languageId: languageId,
                            slow: slowMode,
                            accentOverride: accentOverride,
                            trackId: trackId
                        )
                    }
                } label: {
                    Text(slowMode ? "0.8×" : "1.0×")
                        .scaledFont(size: 11, weight: .bold, design: .monospaced)
                        .foregroundStyle(slowMode ? BrandTheme.celestialSky : .secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(LVPalette.surfaceSubtle(for: colorScheme)))
                }
                .buttonStyle(.plain)

                // Loop toggle
                Button {
                    audio.setLooping(!audio.isLooping)
                } label: {
                    Image(systemName: "repeat")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(audio.isLooping ? BrandTheme.emeraldMint : .secondary)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(audio.isLooping ? BrandTheme.emeraldMint.opacity(0.14) : Color.clear))
                }
                .buttonStyle(.plain)
                .help("Loop audio")

                Spacer(minLength: 4)

                if allowShadowing {
                    shadowControls
                }
            }

            // Progress bar for active MP3/neural playback
            if isPlayingThis && audio.playbackDuration > 0 {
                ProgressView(value: audio.playbackProgress)
                    .progressViewStyle(.linear)
                    .tint(BrandTheme.emeraldMint)
                    .animation(reduceMotion ? .none : .linear(duration: 0.1), value: audio.playbackProgress)
            }

            // Feedback / Missed-word chips
            if let message = recorder.statusMessage {
                Text(message)
                    .scaledFont(.caption)
                    .foregroundStyle(.secondary)
            }

            if recorder.phase == .comparingNative || recorder.phase == .comparingUser {
                HStack(spacing: 6) {
                    Image(systemName: "waveform")
                        .foregroundStyle(recorder.phase == .comparingNative ? BrandTheme.celestialSky : BrandTheme.emeraldMint)
                    Text(recorder.phase == .comparingNative ? "Playing Native Reference…" : "Playing Your Voice…")
                        .scaledFont(.caption, weight: .semibold)
                        .foregroundStyle(.secondary)
                }
            } else if let result = recorder.lastResult {
                resultRow(result)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LVPalette.surfaceSubtle(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(LVPalette.hairline(for: colorScheme), lineWidth: 1)
                )
        )
        .onDisappear {
            recorder.cleanup()
        }
    }

    @ViewBuilder
    private var sourceBadge: some View {
        let isStudio = resolvedSource == .studioPack
        HStack(spacing: 4) {
            Circle()
                .fill(isStudio ? BrandTheme.emeraldMint : Color.secondary.opacity(0.45))
                .frame(width: 6, height: 6)
            Text(resolvedSource.badgeLabel)
                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                .foregroundStyle(isStudio ? BrandTheme.emeraldMint : .secondary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            Capsule().fill(isStudio ? BrandTheme.emeraldMint.opacity(0.12) : LVPalette.surfaceElevated(for: colorScheme))
        )
    }

    @ViewBuilder
    private var shadowControls: some View {
        HStack(spacing: 6) {
            if recorder.phase == .recording {
                // Soft live level meter
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color.orange.opacity(0.8))
                    .frame(width: max(8, 34 * recorder.audioLevel), height: 6)
                    .animation(reduceMotion ? .none : LVMotion.silkGlide, value: recorder.audioLevel)

                Button {
                    Task { await recorder.stopRecordingAndAnalyze() }
                } label: {
                    Label("Stop", systemImage: "stop.fill")
                        .scaledFont(size: 11.5, weight: .semibold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.orange))
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    recorder.startRecording(
                        targetText: targetText,
                        languageId: languageId,
                        trackId: trackId
                    )
                } label: {
                    Label(
                        recorder.phase == .processing ? "Checking…" : "Shadow",
                        systemImage: "mic.fill"
                    )
                    .scaledFont(size: 11.5, weight: .semibold)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(LVPalette.surfaceElevated(for: colorScheme)))
                }
                .buttonStyle(.plain)
                .disabled(recorder.phase == .processing)
                .help("Record yourself privately to compare with the native voice")
            }

            if recorder.lastResult != nil && recorder.phase != .recording {
                Button {
                    if recorder.phase == .comparingNative || recorder.phase == .comparingUser {
                        recorder.stopPlaybackOnly()
                    } else {
                        recorder.playCompareSequence()
                    }
                } label: {
                    Label(
                        (recorder.phase == .comparingNative || recorder.phase == .comparingUser) ? "Stop" : "Compare",
                        systemImage: "arrow.left.arrow.right"
                    )
                    .scaledFont(size: 11.5, weight: .semibold)
                    .foregroundStyle(BrandTheme.celestialSky)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(BrandTheme.celestialSky.opacity(0.13)))
                }
                .buttonStyle(.plain)
                .help("Play Native voice then Your voice back-to-back")
            }
        }
    }

    @ViewBuilder
    private func resultRow(_ result: ShadowingComparisonResult) -> some View {
        FlowLayout(spacing: 6, lineSpacing: 6) {
            if !result.spokenTranscript.isEmpty {
                let pct = Int((result.matchScore * 100).rounded())
                Text("Match \(pct)%")
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .foregroundStyle(pct >= 75 ? BrandTheme.emeraldMint : BrandTheme.deepGold)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(
                        Capsule().fill((pct >= 75 ? BrandTheme.emeraldMint : BrandTheme.champagneGold).opacity(0.16))
                    )
                ForEach(Array(result.missedWords.prefix(4).enumerated()), id: \.offset) { _, word in
                    Button {
                        audio.speak(word, languageId: languageId, slow: true)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "speaker.wave.1")
                                .font(.system(size: 9))
                            Text(word)
                                .scaledFont(size: 11, weight: .medium)
                        }
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(LVPalette.surfaceElevated(for: colorScheme)))
                    }
                    .buttonStyle(.plain)
                    .help("Tap to hear this word slowly")
                }
            } else {
                Text(String(format: "Recorded %.1fs locally — tap Compare to hear Native → You.", result.recordingDurationSeconds))
                    .scaledFont(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
