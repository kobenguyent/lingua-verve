import SwiftUI
import AVFoundation
import UniformTypeIdentifiers
import LinguaVerveCore

/// Golden Gate Editorial section inside VoiceStudioSheetView for downloading, verifying,
/// sideloading, previewing, and removing 100%-free offline Studio Audio Packs (DE / FR / EN / JA).
public struct StudioAudioPackSectionView: View {
    @Binding var preferStudioPacks: Bool
    @State private var packManager = StudioAudioPackManager.shared
    @State private var showImporter: Bool = false
    @State private var importFeedback: (ok: Bool, message: String)?
    @State private var previewingLang: String? = nil
    @State private var previewPlayer: AVAudioPlayer? = nil

    public init(preferStudioPacks: Binding<Bool>) {
        self._preferStudioPacks = preferStudioPacks
    }

    private let languageMeta: [(id: String, flag: String, name: String)] = [
        ("german", "🇩🇪", "German"),
        ("french", "🇫🇷", "French"),
        ("english", "🇬🇧", "English"),
        ("japanese", "🇯🇵", "Japanese")
    ]

    public var body: some View {
        Section {
            Toggle("Prefer Offline Studio MP3 Packs (Free · Instant)", isOn: $preferStudioPacks)
                .scaledFont(.subheadline, weight: .medium)

            ForEach(languageMeta, id: \.id) { item in
                packRow(id: item.id, flag: item.flag, name: item.name)
            }

            HStack(spacing: 10) {
                Button {
                    NativeAudioEngine.shared.playClickSound()
                    Task { await packManager.refreshIndex() }
                } label: {
                    Label(
                        packManager.isRefreshingIndex ? "Checking…" : "Check Updates",
                        systemImage: "arrow.clockwise"
                    )
                    .scaledFont(.caption, weight: .semibold)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(packManager.isRefreshingIndex)

                Button {
                    NativeAudioEngine.shared.playClickSound()
                    showImporter = true
                } label: {
                    Label("Import Local Pack…", systemImage: "square.and.arrow.down")
                        .scaledFont(.caption, weight: .semibold)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()
            }
            .padding(.top, 2)

            if let error = packManager.lastIndexError {
                Label(error, systemImage: "info.circle")
                    .scaledFont(.caption)
                    .foregroundStyle(.secondary)
            }

            if let feedback = importFeedback {
                Label(
                    feedback.message,
                    systemImage: feedback.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                )
                .scaledFont(.caption)
                .foregroundStyle(feedback.ok ? BrandTheme.emeraldMint : .orange)
            }

            Text("Generated once with 100% free open-source voices (Kokoro-82M / Piper VITS) and mastered at -16 LUFS. Packs download outside Git for instant offline listening; dynamic news & AI coach still use your live or Apple voice.")
                .scaledFont(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text("0. Offline Studio Voice Packs (Free · No API Key)")
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.zip, .folder],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .task {
            packManager.scanInstalledPacks()
        }
        .onDisappear {
            stopSamplePreview()
        }
    }

    @ViewBuilder
    private func packRow(id: String, flag: String, name: String) -> some View {
        let entry = packManager.fallbackPackEntry(for: id)
        let state = packManager.installStates[id] ?? .notInstalled

        HStack(spacing: 10) {
            Text(flag)
                .font(.title3)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("\(name) Studio")
                        .scaledFont(.subheadline, weight: .semibold)
                    if case .installed = state {
                        Text("Installed")
                            .scaledFont(.caption2, weight: .bold)
                            .foregroundStyle(BrandTheme.emeraldMint)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(BrandTheme.emeraldMint.opacity(0.14)))
                    }
                }
                subtitleView(entry: entry, state: state)
            }

            Spacer(minLength: 8)

            actionView(id: id, entry: entry, state: state)
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func subtitleView(entry: StudioAudioPackEntry, state: StudioPackInstallState) -> some View {
        switch state {
        case .installed(let version, let clipCount, let diskBytes):
            let size = ByteCountFormatter.string(fromByteCount: diskBytes, countStyle: .file)
            Text("v\(version) · \(clipCount) clips · \(size)")
                .scaledFont(.caption2)
                .foregroundStyle(.secondary)
        case .downloading(let progress):
            ProgressView(value: progress)
                .progressViewStyle(.linear)
                .frame(maxWidth: 160)
        case .verifying:
            Text("Verifying SHA-256 checksum…")
                .scaledFont(.caption2)
                .foregroundStyle(BrandTheme.celestialSky)
        case .failed(let message):
            Text(message)
                .scaledFont(.caption2)
                .foregroundStyle(.orange)
                .lineLimit(2)
        case .notInstalled:
            if entry.clipCount > 0 && entry.archiveBytes > 0 {
                let size = ByteCountFormatter.string(fromByteCount: entry.archiveBytes, countStyle: .file)
                Text("\(entry.clipCount) clips · \(size) · \(entry.subtitle)")
                    .scaledFont(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Text(entry.subtitle)
                    .scaledFont(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private func actionView(id: String, entry: StudioAudioPackEntry, state: StudioPackInstallState) -> some View {
        switch state {
        case .installed:
            HStack(spacing: 6) {
                Button {
                    toggleSamplePreview(for: id)
                } label: {
                    Label(previewingLang == id ? "Stop" : "Hear", systemImage: previewingLang == id ? "stop.fill" : "play.fill")
                        .scaledFont(.caption, weight: .semibold)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Remove", role: .destructive) {
                    if previewingLang == id { stopSamplePreview() }
                    NativeAudioEngine.shared.playClickSound()
                    packManager.removePack(for: id)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        case .downloading:
            Button("Cancel") {
                packManager.cancelDownload(for: id)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        case .verifying:
            ProgressView()
                .controlSize(.small)
        case .notInstalled, .failed:
            Button {
                NativeAudioEngine.shared.playClickSound()
                if entry.sha256.isEmpty {
                    showImporter = true
                } else {
                    packManager.startDownload(for: entry)
                }
            } label: {
                Label(entry.sha256.isEmpty ? "Import" : "Download", systemImage: entry.sha256.isEmpty ? "square.and.arrow.down" : "arrow.down.circle.fill")
                    .scaledFont(.caption, weight: .bold)
            }
            .buttonStyle(.borderedProminent)
            .tint(BrandTheme.celestialSky)
            .controlSize(.small)
        }
    }

    private func toggleSamplePreview(for languageId: String) {
        if previewingLang == languageId {
            stopSamplePreview()
            return
        }
        stopSamplePreview()
        NativeAudioEngine.shared.stopSpeech()
        guard let url = packManager.sampleClipURL(for: languageId),
              let player = try? AVAudioPlayer(contentsOf: url) else {
            importFeedback = (false, "No playable clip found in \(languageId.capitalized) Studio pack.")
            return
        }
        previewPlayer = player
        previewingLang = languageId
        player.prepareToPlay()
        player.play()
    }

    private func stopSamplePreview() {
        previewPlayer?.stop()
        previewPlayer = nil
        previewingLang = nil
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            importFeedback = (false, error.localizedDescription)
        case .success(let urls):
            guard let url = urls.first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let manifest = try packManager.importLocalPack(at: url)
                NativeAudioEngine.shared.playSuccessChime()
                importFeedback = (true, "Installed \(manifest.languageId.capitalized) Studio v\(manifest.version) (\(manifest.clips.count) clips).")
            } catch {
                importFeedback = (false, error.localizedDescription)
            }
        }
    }
}
