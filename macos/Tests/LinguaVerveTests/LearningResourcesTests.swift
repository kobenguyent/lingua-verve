import XCTest
@testable import LinguaVerveCore
@testable import LinguaVerveUI

final class LearningResourcesTests: XCTestCase {
    private func makeIsolatedStore() -> (CurriculumStore, UserDefaults, String) {
        let suiteName = "com.linguaverve.tests.resources.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let store = CurriculumStore(defaults: defaults, persistSynchronously: true)
        return (store, defaults, suiteName)
    }

    func testCuratedGermanCatalogCoversAllCEFRLevelsWithValidHTTPSLinks() {
        let catalog = GermanLearningResourcesCatalog.curatedResources(for: "german")
        XCTAssertGreaterThanOrEqual(catalog.count, 15)

        let representedLevels = Set(catalog.map(\.cefrLevel))
        for level in CEFRLevel.allCases {
            XCTAssertTrue(representedLevels.contains(level), "Missing German resource for \(level.rawValue)")
        }

        for item in catalog {
            XCTAssertNotNil(item.resolvedWebURL, "Invalid HTTPS URL for \(item.id): \(item.urlString)")
            if let vid = item.youtubeVideoId {
                XCTAssertTrue(LearningResourceURLValidator.isValidYouTubeVideoID(vid), "Invalid YouTube ID for \(item.id)")
            }
        }

        let videoItems = catalog.filter { $0.format == .video || $0.format == .tipsAndMethod }
        XCTAssertGreaterThanOrEqual(videoItems.count, 20)
        for video in videoItems {
            XCTAssertTrue(video.hasEmbeddedYouTubePlayer, "Every curated video/tips item must embed natively: \(video.id)")
        }
        XCTAssertGreaterThanOrEqual(catalog.filter { $0.format == .tipsAndMethod }.count, 7)
        // Every single CEFR level A1..C2 must have at least 1 natively embedded German video
        let videoLevels = Set(videoItems.map(\.cefrLevel))
        for level in CEFRLevel.allCases {
            XCTAssertTrue(videoLevels.contains(level), "Missing natively embedded German video for \(level.rawValue)")
        }
    }

    func testURLValidatorRejectsUnsafeSchemesAndExtractsYouTubeIDs() {
        XCTAssertNil(LearningResourceURLValidator.sanitizedHTTPSURL(from: "javascript:alert(1)"))
        XCTAssertNil(LearningResourceURLValidator.sanitizedHTTPSURL(from: "file:///etc/passwd"))
        XCTAssertNil(LearningResourceURLValidator.sanitizedHTTPSURL(from: "http://example.com/german"))
        XCTAssertNil(LearningResourceURLValidator.sanitizedHTTPSURL(from: "data:text/html,<h1>x</h1>"))
        XCTAssertNotNil(LearningResourceURLValidator.sanitizedHTTPSURL(from: "https://learngerman.dw.com/en/overview"))

        XCTAssertEqual(
            LearningResourceURLValidator.extractYouTubeVideoID(from: "https://www.youtube.com/watch?v=4-eDoThe6qo&t=42s"),
            "4-eDoThe6qo"
        )
        XCTAssertEqual(
            LearningResourceURLValidator.extractYouTubeVideoID(from: "https://youtu.be/Lg5P2w_Ro1c"),
            "Lg5P2w_Ro1c"
        )
        XCTAssertEqual(
            LearningResourceURLValidator.extractYouTubeVideoID(from: "https://www.youtube.com/shorts/LkufozluseI"),
            "LkufozluseI"
        )
        XCTAssertEqual(
            LearningResourceURLValidator.extractYouTubeVideoID(from: "https://www.youtube-nocookie.com/embed/4-eDoThe6qo"),
            "4-eDoThe6qo"
        )
        XCTAssertEqual(
            LearningResourceURLValidator.extractYouTubePlaylistID(from: "https://www.youtube.com/show/VLPLF9mJC4RrjIhv0_YjWvC0pmM1EZlVylBt?sbp=KgtEbmV3S01WeWZsRUAB"),
            "PLF9mJC4RrjIhv0_YjWvC0pmM1EZlVylBt"
        )
        XCTAssertNil(LearningResourceURLValidator.extractYouTubeVideoID(from: "https://evil.example/watch?v=4-eDoThe6qo"))
    }

    @MainActor
    func testCustomLinkBookmarkNotesAndBackupRoundTrip() throws {
        let (store, defaults, suiteName) = makeIsolatedStore()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Unsafe link must fail validation
        let rejected = store.addCustomLinkResource(
            title: "Bad Link",
            cefrLevel: .A1,
            format: .video,
            urlString: "javascript:void(0)"
        )
        XCTAssertEqual(rejected, .failure(.invalidHTTPSURL))

        // Valid YouTube link succeeds and auto-detects video ID
        let added = store.addCustomLinkResource(
            title: "My Easy German Favorite",
            cefrLevel: .A2,
            format: .gradedNews,
            urlString: "https://youtu.be/Lg5P2w_Ro1c"
        )
        let item = try XCTUnwrap(try? added.get())
        XCTAssertEqual(item.format, .video)
        XCTAssertEqual(item.youtubeVideoId, "Lg5P2w_Ro1c")
        XCTAssertTrue(store.resourceRecord(for: item.id).isBookmarked)

        store.toggleResourceCompleted(item.id)
        store.setResourceNotes("03:10 — Ich hätte gern einen Kaffee.", for: item.id)

        let restored = try XCTUnwrap(store.backupManager.loadLatestSnapshot())
        XCTAssertTrue(restored.customResources.contains(where: { $0.id == item.id }))
        XCTAssertEqual(restored.resourceRecords[item.id]?.isCompleted, true)
        XCTAssertEqual(restored.resourceRecords[item.id]?.personalNotes, "03:10 — Ich hätte gern einen Kaffee.")
    }

    @MainActor
    func testLocalPDFImportPathTraversalGuardAndDelete() throws {
        let (store, defaults, suiteName) = makeIsolatedStore()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("lv-pdf-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Reject non-PDF file
        let txtFile = tempDir.appendingPathComponent("notes.txt")
        try Data("hello".utf8).write(to: txtFile)
        let badResult = store.addCustomPDFResource(title: "Not PDF", cefrLevel: .A1, sourceURL: txtFile)
        if case .success = badResult {
            XCTFail("Non-PDF file should have been rejected")
        }

        // Import valid PDF
        let pdfFile = tempDir.appendingPathComponent("Menschen A1.pdf")
        try Data("%PDF-1.4\n%%EOF\n".utf8).write(to: pdfFile)
        let goodResult = store.addCustomPDFResource(title: "Menschen A1", cefrLevel: .A1, sourceURL: pdfFile)
        let pdfItem = try goodResult.get()
        XCTAssertTrue(pdfItem.isLocalPDF)
        let resolvedURL = try XCTUnwrap(store.localPDFURL(for: pdfItem))
        XCTAssertTrue(FileManager.default.fileExists(atPath: resolvedURL.path))

        // Path traversal guard
        XCTAssertNil(store.materialStorage.fileURL(for: "../outside.pdf"))
        XCTAssertNil(store.materialStorage.fileURL(for: "sub/dir.pdf"))

        // Deleting custom resource cleans up disk file and record
        store.deleteCustomResource(pdfItem.id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: resolvedURL.path))
        XCTAssertFalse(store.learnerState.customResources.contains(where: { $0.id == pdfItem.id }))
    }

    @MainActor
    func testContextualTopicRecommendationsAndResourcesLearningHoursTracking() {
        let (store, defaults, suiteName) = makeIsolatedStore()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let a1Topics = store.playTopics(for: .A1, languageId: "german")
        guard let firstTopic = a1Topics.first else {
            XCTFail("Expected A1 German Play Path topics")
            return
        }

        let recs = store.recommendedResources(for: firstTopic, limit: 2)
        XCTAssertEqual(recs.count, 2)
        XCTAssertTrue(recs.contains(where: { $0.format == .video }))

        let start = Date(timeIntervalSince1970: 1_760_000_000)
        let token = store.beginLearningSession(activity: .resources, languageId: "german", cefrLevel: .A1, now: start, uptime: 100)
        store.tickLearningSession(now: start.addingTimeInterval(120), uptime: 220)
        store.endLearningSession(token: token, now: start.addingTimeInterval(120), uptime: 220)

        let snap = store.learningAnalyticsSnapshot(referenceDate: start.addingTimeInterval(130))
        XCTAssertEqual(snap.lifetimeSeconds, 120)
        XCTAssertTrue(snap.activityMix.contains(where: { $0.kind == .resources && $0.totalMinutes == 2 }))
    }

    func testYouTubeEmbedRequestSetsBundleRefererToPreventError152() throws {
        let req = try XCTUnwrap(YouTubeEmbedWebView.makeEmbedRequest(videoID: "4-eDoThe6qo"))
        XCTAssertEqual(req.url?.host, "www.youtube.com")
        XCTAssertEqual(req.url?.path, "/embed/4-eDoThe6qo")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Referer"), "https://com.linguaverve.app/")

        let plReq = try XCTUnwrap(YouTubeEmbedWebView.makeEmbedRequest(playlistID: "PLk1fjOl39-50kWobutO8NVFzbw9PHtbbg"))
        XCTAssertEqual(plReq.url?.path, "/embed/videoseries")
        XCTAssertTrue(plReq.url?.query?.contains("list=PLk1fjOl39-50kWobutO8NVFzbw9PHtbbg") == true)
        XCTAssertEqual(plReq.value(forHTTPHeaderField: "Referer"), "https://com.linguaverve.app/")

        XCTAssertNil(YouTubeEmbedWebView.makeEmbedRequest(videoID: "bad"))
    }

    func testPlaylistServiceParsesLockupViewModelAndAtomXMLFallback() {
        let sampleHTML = """
        <script>var ytInitialData = {"contents":{"items":[{"lockupViewModel":{"contentId":"RuGmc662HDg","metadata":{"lockupMetadataViewModel":{"title":{"content":"A1 - Lesson 1 | Greetings"}}},"contentImage":{"thumbnailViewModel":{"overlays":[{"thumbnailBottomOverlayViewModel":{"badges":[{"thumbnailBadgeViewModel":{"text":"10:04"}}]}}]}}}}]}};</script>
        """
        let htmlEpisodes = YouTubePlaylistService.parseEpisodesFromPlaylistHTML(sampleHTML)
        XCTAssertEqual(htmlEpisodes.count, 1)
        XCTAssertEqual(htmlEpisodes.first?.videoId, "RuGmc662HDg")
        XCTAssertEqual(htmlEpisodes.first?.title, "A1 - Lesson 1 | Greetings")
        XCTAssertEqual(htmlEpisodes.first?.durationLabel, "10:04")

        let sampleXML = """
        <feed><entry><yt:videoId>DnewKMVyflE</yt:videoId><title>A2 - Lesson 1 &amp; Intro</title></entry></feed>
        """
        let xmlEpisodes = YouTubePlaylistService.parseEpisodesFromAtomXML(sampleXML)
        XCTAssertEqual(xmlEpisodes.count, 1)
        XCTAssertEqual(xmlEpisodes.first?.videoId, "DnewKMVyflE")
        XCTAssertEqual(xmlEpisodes.first?.title, "A2 - Lesson 1 & Intro")
    }

    @MainActor
    func testPerEpisodeWatchedAndResumePersistenceRoundTrip() throws {
        let (store, defaults, suiteName) = makeIsolatedStore()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let rid = "de-learn-german-course-a1"
        store.setLastPlayedEpisode("RuGmc662HDg", for: rid)
        store.toggleEpisodeWatched("RuGmc662HDg", for: rid, totalEpisodes: 2)
        XCTAssertTrue(store.resourceRecord(for: rid).isEpisodeWatched("RuGmc662HDg"))
        XCTAssertEqual(store.resourceRecord(for: rid).lastEpisodeVideoId, "RuGmc662HDg")
        XCTAssertFalse(store.resourceRecord(for: rid).isCompleted)

        // Marking final episode auto-completes the course
        store.toggleEpisodeWatched("DnewKMVyflE", for: rid, totalEpisodes: 2)
        XCTAssertTrue(store.resourceRecord(for: rid).isCompleted)

        let backup = try XCTUnwrap(store.backupManager.loadLatestSnapshot())
        XCTAssertEqual(backup.resourceRecords[rid]?.watchedEpisodeIds.count, 2)
        XCTAssertEqual(backup.resourceRecords[rid]?.lastEpisodeVideoId, "RuGmc662HDg")
    }
}
