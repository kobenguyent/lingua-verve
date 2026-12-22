import XCTest
import Foundation
@testable import LinguaVerveCore

final class StudioAudioPackTests: XCTestCase {
    private var tempRoot: URL!

    override func setUpWithError() throws {
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("StudioAudioPackTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempRoot)
    }

    private func makeDummyMP3Bytes() -> Data {
        // Minimal valid-enough non-empty payload for archive/lookup tests
        Data("ID3".utf8) + Data(repeating: 0x00, count: 64)
    }

    private func zipDirectory(_ dir: URL, to zipURL: URL) throws {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        proc.currentDirectoryURL = dir
        proc.arguments = ["-q", "-r", zipURL.path, "."]
        try proc.run()
        proc.waitUntilExit()
        XCTAssertEqual(proc.terminationStatus, 0)
    }

    private func buildSamplePackZip(
        languageId: String = "german",
        trackId: String = "exam:de-a1-listen-t1",
        text: String = "Guten Tag! Wie geht es dir?",
        relativePath: String = "clips/sample.mp3"
    ) throws -> (zipURL: URL, sha256: String, hash: String) {
        let srcDir = tempRoot.appendingPathComponent("src-\(UUID().uuidString)", isDirectory: true)
        let clipsDir = srcDir.appendingPathComponent("clips", isDirectory: true)
        try FileManager.default.createDirectory(at: clipsDir, withIntermediateDirectories: true)

        let mp3Data = makeDummyMP3Bytes()
        let mp3URL = srcDir.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(at: mp3URL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try mp3Data.write(to: mp3URL)

        let contentHash = StudioAudioPackManager.contentHash(text: text, languageId: languageId)
        let manifest = StudioAudioPackManifest(
            languageId: languageId,
            accentCode: "de-DE",
            version: "1.0.0",
            clips: [
                StudioAudioClipEntry(
                    trackId: trackId,
                    contentHash: contentHash,
                    category: .examTrack,
                    relativePath: relativePath,
                    durationSeconds: 3.2,
                    speakers: ["Anna"],
                    bytes: Int64(mp3Data.count)
                )
            ]
        )
        let manifestData = try JSONEncoder().encode(manifest)
        try manifestData.write(to: srcDir.appendingPathComponent("manifest.json"))

        let zipURL = tempRoot.appendingPathComponent("pack-\(UUID().uuidString).zip")
        try zipDirectory(srcDir, to: zipURL)
        let sha = try StudioAudioPackManager.sha256Hex(of: zipURL)
        return (zipURL, sha, contentHash)
    }

    func testContentHashNormalizationAndCrossLanguageStability() {
        let h1 = StudioAudioPackManager.contentHash(text: "Guten   Tag!\nWie geht es dir?", languageId: "german")
        let h2 = StudioAudioPackManager.contentHash(text: "  guten tag! wie geht es dir? ", languageId: "de-DE")
        XCTAssertEqual(h1, h2)
        XCTAssertEqual(h1, "0a708e7dedaa28fad0c5432c") // Golden parity with scripts/studio-audio/generate_packs.py

        let fr = StudioAudioPackManager.contentHash(text: "Café au lait, s’il vous plaît.", languageId: "french")
        let ja = StudioAudioPackManager.contentHash(text: "こんにちは！ 元気ですか？", languageId: "japanese")
        XCTAssertEqual(fr, "161d987f400c6c26189333e7") // Golden parity with Python generator
        XCTAssertEqual(ja, "a8983d6501bbc0a80c5ae54b") // Golden parity with Python generator
    }

    func testDualKeyLookupPrefersTrackIdAndFallsBackToContentHash() throws {
        let manager = StudioAudioPackManager(baseDirectory: tempRoot.appendingPathComponent("store"))
        let sample = try buildSamplePackZip(
            languageId: "german",
            trackId: "exam:de-a1-listen-t1",
            text: "Guten Tag! Wie geht es dir?"
        )
        try manager.installPackArchive(zipURL: sample.zipURL, expectedLanguageId: "german", expectedSHA256: sample.sha256)

        // Exact trackId hit
        let byTrack = manager.resolveAudioFileURL(
            trackId: "exam:de-a1-listen-t1",
            text: "different text",
            languageId: "german"
        )
        XCTAssertNotNil(byTrack)

        // Normalized contentHash hit without trackId
        let byHash = manager.resolveAudioFileURL(
            trackId: nil,
            text: "  guten tag!   wie geht es dir? ",
            languageId: "german"
        )
        XCTAssertNotNil(byHash)
        XCTAssertEqual(byTrack?.path, byHash?.path)

        // Miss for unknown text
        let miss = manager.resolveAudioFileURL(trackId: nil, text: "Unbekannter Satz", languageId: "german")
        XCTAssertNil(miss)
    }

    func testPackInstallRejectsSHA256Mismatch() throws {
        let manager = StudioAudioPackManager(baseDirectory: tempRoot.appendingPathComponent("store"))
        let sample = try buildSamplePackZip()
        let badSHA = String(repeating: "0", count: 64)

        XCTAssertThrowsError(
            try manager.installPackArchive(zipURL: sample.zipURL, expectedLanguageId: "german", expectedSHA256: badSHA)
        ) { error in
            guard case StudioAudioPackError.sha256Mismatch = error else {
                return XCTFail("Expected sha256Mismatch, got \(error)")
            }
        }
        XCTAssertFalse(manager.isInstalled(languageId: "german"))
    }

    func testPackExtractionRejectsPathTraversalAndDisallowedExtensions() throws {
        let manager = StudioAudioPackManager(baseDirectory: tempRoot.appendingPathComponent("store"))
        let badZip = tempRoot.appendingPathComponent("evil.zip")
        // Create zip containing a disallowed `.sh` file via Python zipfile (exact Zip-Slip control)
        let py = """
        import zipfile
        with zipfile.ZipFile(r'\(badZip.path)', 'w') as zf:
            zf.writestr('../escape.mp3', b'abc')
            zf.writestr('clips/malware.sh', b'echo hi')
        """
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        proc.arguments = ["-c", py]
        try proc.run()
        proc.waitUntilExit()
        XCTAssertEqual(proc.terminationStatus, 0)

        XCTAssertThrowsError(try manager.installPackArchive(zipURL: badZip)) { error in
            guard case StudioAudioPackError.unsafeArchiveEntry = error else {
                return XCTFail("Expected unsafeArchiveEntry, got \(error)")
            }
        }
        XCTAssertFalse(manager.isInstalled(languageId: "german"))
    }

    func testManifestRelativePathEscapeRejected() throws {
        let dir = tempRoot.appendingPathComponent("manifest-dir", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let manifest = StudioAudioPackManifest(
            languageId: "german",
            accentCode: "de-DE",
            version: "1.0.0",
            clips: [
                StudioAudioClipEntry(
                    trackId: "bad:1",
                    contentHash: "abcdef0123456789abcdef01",
                    category: .examTrack,
                    relativePath: "../../etc/passwd.mp3",
                    durationSeconds: 1.0,
                    speakers: [],
                    bytes: 10
                )
            ]
        )
        XCTAssertThrowsError(try StudioAudioPackManager.validateManifestPaths(manifest: manifest, inside: dir)) { error in
            guard case StudioAudioPackError.unsafeArchiveEntry = error else {
                return XCTFail("Expected unsafeArchiveEntry, got \(error)")
            }
        }
    }

    func testLocalPackSideloadAndRemoveUpdatesState() throws {
        let manager = StudioAudioPackManager(baseDirectory: tempRoot.appendingPathComponent("store"))
        let sample = try buildSamplePackZip(languageId: "french", trackId: "story:fr-cafe", text: "Bonjour Paris!")

        let installed = try manager.importLocalPack(at: sample.zipURL)
        XCTAssertEqual(installed.languageId, "french")
        XCTAssertTrue(manager.isInstalled(languageId: "french"))
        XCTAssertEqual(manager.installedSummary(for: "french")?.clipCount, 1)

        manager.removePack(for: "french")
        XCTAssertFalse(manager.isInstalled(languageId: "french"))
        XCTAssertNil(manager.resolveAudioFileURL(trackId: "story:fr-cafe", text: "Bonjour Paris!", languageId: "french"))
    }

    func testTrustedDownloadURLAllowlist() {
        XCTAssertTrue(StudioAudioPackManager.isTrustedDownloadURL(
            URL(string: "https://github.com/kobenguyent/lingua-verve/releases/download/studio-audio-v1/studio-audio-de-v1.zip")!
        ))
        XCTAssertFalse(StudioAudioPackManager.isTrustedDownloadURL(
            URL(string: "http://github.com/kobenguyent/lingua-verve/releases/download/studio-audio-v1/a.zip")!
        ))
        XCTAssertFalse(StudioAudioPackManager.isTrustedDownloadURL(
            URL(string: "https://evil.example.com/studio-audio-de-v1.zip")!
        ))
    }

    func testAudioPlaybackChainPrefersStudioPackOverLiveAndSystem() throws {
        let manager = StudioAudioPackManager(baseDirectory: tempRoot.appendingPathComponent("store"))
        let sample = try buildSamplePackZip(languageId: "german", trackId: "exam:de-1", text: "Guten Morgen zusammen.")
        try manager.importLocalPack(at: sample.zipURL)

        let defaults = UserDefaults(suiteName: "test.studio.chain.\(UUID().uuidString)")!
        let engine = NativeAudioEngine(defaults: defaults, cacheDirectory: tempRoot.appendingPathComponent("cache"))
        engine.studioPackManager = manager

        // Studio pack wins even when live cloud provider is configured
        let cfg = VoiceSettings(provider: .openai, apiKey: "sk-test", preferStudioPacks: true)
        XCTAssertEqual(
            engine.resolvePlaybackSource(text: "Guten Morgen zusammen.", languageId: "german", trackId: "exam:de-1", cfg: cfg),
            .studioPack
        )

        // Turning off preferStudioPacks routes to live neural provider
        var noStudioCfg = cfg
        noStudioCfg.preferStudioPacks = false
        XCTAssertEqual(
            engine.resolvePlaybackSource(text: "Guten Morgen zusammen.", languageId: "german", trackId: "exam:de-1", cfg: noStudioCfg),
            .neuralLive
        )

        // Unknown text with system provider routes to Layer 3 systemVoice
        XCTAssertEqual(
            engine.resolvePlaybackSource(text: "Ganz neuer Text", languageId: "german", cfg: VoiceSettings(provider: .system)),
            .systemVoice
        )
    }

    func testPlayAudioCorpusExporterExtractsAllGermanA1ToC2PlayPathAndPracticeLounge() throws {
        guard let url = CoreResourceBundle.url(forResource: "curriculum", withExtension: "json") else {
            return XCTFail("curriculum.json missing from bundle")
        }
        let data = try Data(contentsOf: url)
        let bundle = try JSONDecoder().decode(CurriculumBundle.self, from: data)
        let payload = PlayAudioCorpusExporter.exportCorpus(
            languageId: "german",
            courses: bundle.intensiveCourses,
            levels: CEFRLevel.allCases
        )
        XCTAssertGreaterThan(payload.clipCount, 300)
        // Verify unique content hashes
        let uniqueHashes = Set(payload.clips.map(\.contentHash))
        XCTAssertEqual(uniqueHashes.count, payload.clipCount)

        // Optional export hook for generator CLI
        if let exportDir = ProcessInfo.processInfo.environment["LINGUAVERVE_EXPORT_CORPUS_DIR"], !exportDir.isEmpty {
            let dirURL = URL(fileURLWithPath: exportDir, isDirectory: true)
            try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
            let outURL = dirURL.appendingPathComponent("play-practice-corpus-german.json")
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(payload).write(to: outURL, options: .atomic)
        }
    }
}
