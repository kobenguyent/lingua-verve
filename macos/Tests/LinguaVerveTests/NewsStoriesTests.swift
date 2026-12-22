import XCTest
@testable import LinguaVerveCore
@testable import LinguaVerveUI

private final class MockNewsAIHTTPTransport: AIHTTPTransport, @unchecked Sendable {
    private var queuedResponses: [Result<String, Error>]
    private(set) var capturedBodies: [String] = []
    private let lock = NSLock()

    init(responses: [Result<String, Error>]) {
        self.queuedResponses = responses
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let bodyText = request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        let next: Result<String, Error> = {
            lock.lock()
            defer { lock.unlock() }
            capturedBodies.append(bodyText)
            if queuedResponses.isEmpty {
                return .failure(URLError(.cannotConnectToHost))
            }
            return queuedResponses.removeFirst()
        }()

        let url = request.url ?? URL(string: "https://api.openai.com/v1/chat/completions")!
        switch next {
        case .success(let content):
            let payload: [String: Any] = [
                "choices": [
                    ["message": ["role": "assistant", "content": content]]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (data, response)
        case .failure(let error):
            throw error
        }
    }
}

@MainActor
final class NewsStoriesTests: XCTestCase {

    private func makeIsolatedStore() -> CurriculumStore {
        let suiteName = "com.linguaverve.tests.newsstories.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return CurriculumStore(defaults: defaults)
    }

    private func makeReadyOpenAIConfig() -> AIProviderConfig {
        AIProviderConfig(
            provider: .openai,
            endpoint: "https://api.openai.com/v1/chat/completions",
            model: "gpt-4o-mini",
            apiKey: "sk-test-mock",
            temperature: 0.7,
            enabled: true
        )
    }

    // 1. All 24 curated starter articles cover 4 languages × 6 CEFR levels and pass every grounding invariant
    func testCuratedCatalogCoversAll4LanguagesAndAll6CEFRLevelsWithGroundedContent() {
        let languages = ["german", "english", "french", "japanese"]
        var checked = 0

        for lang in languages {
            for level in CEFRLevel.allCases {
                let items = NewsStoryCuratedCatalog.articles(for: lang, level: level)
                XCTAssertFalse(items.isEmpty, "Expected curated News & Stories pack for \(lang) \(level.rawValue)")
                for article in items {
                    checked += 1
                    let outcome = NewsStoryValidator.validateAndRepair(article)
                    XCTAssertTrue(
                        outcome.passedHardGate,
                        "Curated article \(article.id) failed hard gate: \(outcome.failureReasons)"
                    )
                    XCTAssertGreaterThanOrEqual(outcome.article.paragraphs.count, 3, "Expected 3 paragraphs in \(article.id)")
                    XCTAssertEqual(
                        outcome.article.keywords.count,
                        article.keywords.count,
                        "Every keyword in curated \(article.id) must appear verbatim/inflected in text"
                    )
                    XCTAssertGreaterThanOrEqual(outcome.article.grammarPoints.count, 2)
                    XCTAssertGreaterThanOrEqual(outcome.article.quiz.count, 3)
                    if lang != "english" {
                        for q in outcome.article.quiz {
                            XCTAssertFalse(
                                NativeAudioEngine.isPredominantlyEnglish(q.prompt, targetLanguageId: lang),
                                "Quiz prompt must be in \(lang), not English in \(article.id): \(q.prompt)"
                            )
                            for opt in q.options {
                                XCTAssertFalse(
                                    NativeAudioEngine.isPredominantlyEnglish(opt, targetLanguageId: lang),
                                    "Quiz option must be in \(lang), not English in \(article.id): \(opt)"
                                )
                            }
                        }
                    }
                    XCTAssertTrue(outcome.article.groundingReport?.isHighConfidence == true)
                }
            }
        }

        XCTAssertEqual(checked, 24)
    }

    // 2. Safe RSS 2.0 & Atom XML parser cleans HTML/entities and blocks unsafe URL schemes
    func testRSSXMLParserParsesRSS2AndAtomFeedsSafely() {
        let rssXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0">
          <channel>
            <title>Tagesschau</title>
            <item>
              <title>Bahn plant neue &amp; schnellere Nachtzüge &#8211; Ticketverkauf startet</title>
              <description>&lt;p&gt;Die Deutsche Bahn erweitert das Angebot für &amp;quot;Europa-Nachtzüge&amp;quot;.&lt;/p&gt;</description>
              <link>https://www.tagesschau.de/wirtschaft/nachtzuege-100.html</link>
              <pubDate>Mon, 21 Dec 2026 08:30:00 +0100</pubDate>
            </item>
            <item>
              <title>Unsafe Link Item</title>
              <description>Should be rejected</description>
              <link>javascript:alert(1)</link>
            </item>
          </channel>
        </rss>
        """
        let parsedRSS = NewsRSSXMLParser.parse(
            data: Data(rssXML.utf8),
            languageId: "german",
            sourceName: "Tagesschau"
        )
        XCTAssertEqual(parsedRSS.count, 1)
        XCTAssertEqual(parsedRSS[0].title, "Bahn plant neue & schnellere Nachtzüge – Ticketverkauf startet")
        XCTAssertEqual(parsedRSS[0].summary, "Die Deutsche Bahn erweitert das Angebot für \"Europa-Nachtzüge\".")
        XCTAssertEqual(parsedRSS[0].sourceName, "Tagesschau")
        XCTAssertNotNil(parsedRSS[0].publishedAtISO)

        let atomXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <feed xmlns="http://www.w3.org/2005/Atom">
          <entry>
            <title>新しい新幹線が運行開始</title>
            <summary>省エネ性能を高めた新型車両が今月から走ります。</summary>
            <link rel="alternate" href="https://www3.nhk.or.jp/news/html/example.html"/>
            <published>2026-12-21T07:00:00Z</published>
          </entry>
        </feed>
        """
        let parsedAtom = NewsRSSXMLParser.parse(
            data: Data(atomXML.utf8),
            languageId: "japanese",
            sourceName: "NHK News"
        )
        XCTAssertEqual(parsedAtom.count, 1)
        XCTAssertEqual(parsedAtom[0].title, "新しい新幹線が運行開始")
        XCTAssertEqual(parsedAtom[0].linkURL, "https://www3.nhk.or.jp/news/html/example.html")
    }

    // 3. Anti-hallucination validator prunes phantom keywords, flags invented stats, and anchors grammar/quiz quotes
    func testAntiHallucinationValidatorPrunesPhantomKeywordsFlagsInventedNumbersAndAnchorsGrammar() {
        let sourceExcerpt = "In Berlin eröffnet am Hauptbahnhof eine neue Fahrradstation mit Platz für 300 Räder."
        let suspectArticle = NewsStoryArticle(
            languageId: "german",
            cefrLevel: .A2,
            kind: .liveNews,
            topicTag: "Live News · Tagesschau",
            title: "Neue Fahrradstation am Berliner Hauptbahnhof",
            englishSubtitle: "New Bike Station at Berlin Central Station",
            summary: "A bike station opens at the main station.",
            paragraphs: [
                NewsStoryParagraph(
                    targetText: "In Berlin eröffnet am Hauptbahnhof eine neue Fahrradstation mit Platz für 300 Räder. Laut einer Umfrage nutzen 87% der Pendler täglich das Rad.",
                    englishTranslation: "A new bike station opens in Berlin for 300 bikes."
                )
            ],
            keywords: [
                NewsStoryKeyword(term: "Fahrradstation", partOfSpeech: "Noun", meaning: "bike station", cefrLevel: .A2, exampleInContext: ""),
                NewsStoryKeyword(term: "Weltraumstation", partOfSpeech: "Noun", meaning: "space station (hallucinated!)", cefrLevel: .A2, exampleInContext: "")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(
                    title: "V2 Inversion",
                    formula: "Place + Verb + Subject",
                    explanation: "Place in position 1 pulls the verb to position 2.",
                    exampleFromText: "Completely unrelated invented sentence about Mars.",
                    pitfallTip: "Keep verb second."
                )
            ],
            quiz: [
                NewsStoryQuizQuestion(
                    prompt: "Wo eröffnet die neue Fahrradstation?",
                    options: ["Am Flughafen", "Am Berliner Hauptbahnhof", "Am Hafen", "An der Universität"],
                    correctIndex: 1,
                    explanation: "Sie eröffnet am Hauptbahnhof.",
                    evidenceQuote: ""
                )
            ]
        )

        let outcome = NewsStoryValidator.validateAndRepair(suspectArticle, sourceTextForGrounding: sourceExcerpt)
        // Phantom keyword pruned; real keyword preserved and anchored
        XCTAssertEqual(outcome.article.keywords.map(\.term), ["Fahrradstation"])
        XCTAssertTrue(outcome.article.keywords[0].exampleInContext.contains("Fahrradstation"))
        // Invented percentage 87% flagged while source number 300 is accepted
        XCTAssertEqual(outcome.article.groundingReport?.ungroundedNumbersFlagged, ["87%"])
        // Unrelated grammar example snapped to an actual sentence in the article
        XCTAssertTrue(outcome.article.grammarPoints[0].exampleFromText.contains("Berlin"))
        // Missing quiz evidenceQuote anchored to an actual sentence from the article
        XCTAssertFalse(outcome.article.quiz[0].evidenceQuote.isEmpty)
    }

    // 4. Validator rejects English paragraphs leaked into a German track
    func testAntiHallucinationValidatorRejectsEnglishParagraphLeakInNonEnglishTrack() {
        let leaked = NewsStoryArticle(
            languageId: "german",
            cefrLevel: .B1,
            kind: .aiStory,
            topicTag: "Travel",
            title: "A Walk Through The City Center",
            englishSubtitle: "Walk",
            summary: "Summary",
            paragraphs: [
                NewsStoryParagraph(
                    targetText: "Today the weather is very nice and many people are walking through the city center.",
                    englishTranslation: "Today the weather is very nice."
                )
            ],
            keywords: [],
            grammarPoints: [],
            quiz: []
        )
        let outcome = NewsStoryValidator.validateAndRepair(leaked)
        XCTAssertFalse(outcome.passedHardGate)
        XCTAssertFalse(outcome.failureReasons.isEmpty)
    }

    // 5. Live News AI adaptation enforces low temperature, retries automatically on numeric hallucination, and preserves real source provenance
    func testLiveNewsAdaptationRetriesOnInventedNumberAndPreservesRealProvenance() async {
        let headline = NewsHeadlineItem(
            id: "tagesschau::1",
            languageId: "german",
            sourceName: "Tagesschau",
            title: "Neue Bibliothek öffnet in Leipzig",
            summary: "In Leipzig öffnet eine moderne Stadtbibliothek mit 500 Arbeitsplätzen für Studierende und Familien.",
            linkURL: "https://www.tagesschau.de/inland/leipzig-bibliothek-100.html",
            publishedAtISO: "2026-12-21T08:00:00Z"
        )

        // Attempt 1 hallucinates "94%" (not in source!)
        let attempt1JSON = """
        {
          "title": "Neue Bibliothek in Leipzig",
          "englishSubtitle": "New Library Opens in Leipzig",
          "summary": "A modern library with 500 seats opens in Leipzig.",
          "paragraphs": [
            {"targetText": "In Leipzig öffnet eine moderne Stadtbibliothek mit 500 Arbeitsplätzen. Ganze 94% der Besucher loben das Gebäude.", "englishTranslation": "A modern library opens in Leipzig with 500 seats."}
          ],
          "keywords": [
            {"term": "Stadtbibliothek", "reading": "die Stadtbibliothek", "partOfSpeech": "Noun", "meaning": "city library", "exampleInContext": "In Leipzig öffnet eine moderne Stadtbibliothek mit 500 Arbeitsplätzen."}
          ],
          "grammarPoints": [
            {"title": "V2 Inversion", "formula": "Place + Verb + Subject", "explanation": "Starting with 'In Leipzig' puts 'öffnet' in position 2.", "exampleFromText": "In Leipzig öffnet eine moderne Stadtbibliothek mit 500 Arbeitsplätzen.", "pitfallTip": "Never write 'In Leipzig eine Bibliothek öffnet'."}
          ],
          "quiz": [
            {"prompt": "Wie viele Arbeitsplätze bietet die Bibliothek?", "options": ["100 Plätze", "500 Arbeitsplätze", "900 Plätze", "50 Plätze"], "correctIndex": 1, "explanation": "Sie bietet 500 Arbeitsplätze.", "evidenceQuote": "In Leipzig öffnet eine moderne Stadtbibliothek mit 500 Arbeitsplätzen."}
          ]
        }
        """

        // Attempt 2 removes the invented 94% after corrective feedback
        let attempt2JSON = """
        {
          "title": "Neue Stadtbibliothek öffnet in Leipzig",
          "englishSubtitle": "New City Library Opens in Leipzig",
          "summary": "A modern library with 500 workspaces opens for students and families.",
          "paragraphs": [
            {"targetText": "In Leipzig öffnet eine moderne Stadtbibliothek mit 500 Arbeitsplätzen für Studierende und Familien.", "englishTranslation": "In Leipzig a modern city library opens with 500 workspaces for students and families."},
            {"targetText": "Das neue Gebäude bietet ruhige Räume zum Lernen und Lesen mitten in der Stadt.", "englishTranslation": "The new building offers quiet spaces for studying and reading in the middle of the city."}
          ],
          "keywords": [
            {"term": "Stadtbibliothek", "reading": "die Stadtbibliothek", "partOfSpeech": "Noun", "meaning": "city library", "exampleInContext": "In Leipzig öffnet eine moderne Stadtbibliothek mit 500 Arbeitsplätzen für Studierende und Familien."},
            {"term": "Arbeitsplätzen", "reading": "der Arbeitsplatz", "partOfSpeech": "Noun", "meaning": "workspaces", "exampleInContext": "In Leipzig öffnet eine moderne Stadtbibliothek mit 500 Arbeitsplätzen für Studierende und Familien."}
          ],
          "grammarPoints": [
            {"title": "V2 Inversion", "formula": "Place + Verb + Subject", "explanation": "Starting with 'In Leipzig' places 'öffnet' directly in slot 2.", "exampleFromText": "In Leipzig öffnet eine moderne Stadtbibliothek mit 500 Arbeitsplätzen für Studierende und Familien.", "pitfallTip": "Keep the finite verb second."}
          ],
          "quiz": [
            {"prompt": "Wie viele Arbeitsplätze hat die neue Stadtbibliothek?", "options": ["200 Plätze", "500 Arbeitsplätze", "800 Plätze", "1000 Plätze"], "correctIndex": 1, "explanation": "Die Quelle nennt 500 Arbeitsplätze.", "evidenceQuote": "In Leipzig öffnet eine moderne Stadtbibliothek mit 500 Arbeitsplätzen für Studierende und Familien."}
          ]
        }
        """

        let transport = MockNewsAIHTTPTransport(responses: [.success(attempt1JSON), .success(attempt2JSON)])
        let offlineLoader: NewsFeedDataLoader = { _ in throw URLError(.notConnectedToInternet) }
        let service = NewsStoriesService(aiClient: AIClientService(transport: transport), feedLoader: offlineLoader)

        let adapted = await service.adaptLiveNewsHeadline(
            headline,
            targetLevel: .A2,
            config: makeReadyOpenAIConfig()
        )

        XCTAssertEqual(transport.capturedBodies.count, 2, "Should trigger corrective retry when attempt 1 invented 94%")
        XCTAssertTrue(transport.capturedBodies[0].contains("0.2"), "Live news adaptation must enforce low temperature (0.2)")
        XCTAssertTrue(transport.capturedBodies[1].contains("94%"), "Retry prompt must call out the invented figure")
        XCTAssertEqual(adapted.sourceName, "Tagesschau")
        XCTAssertEqual(adapted.sourceURL, headline.linkURL)
        XCTAssertTrue(adapted.originalSourceExcerpt?.contains("500 Arbeitsplätzen") == true)
        XCTAssertEqual(adapted.groundingReport?.ungroundedNumbersFlagged, [])
        XCTAssertEqual(adapted.keywords.count, 2)
        XCTAssertGreaterThanOrEqual(adapted.quiz.count, 3, "Even if AI returns only 1 question, pack must be topped up to at least 3 grounded German questions")
        for q in adapted.quiz {
            XCTAssertEqual(q.options.count, 4)
            XCTAssertFalse(NativeAudioEngine.isPredominantlyEnglish(q.prompt, targetLanguageId: "german"))
        }
        XCTAssertTrue(adapted.isAIAdapted)
        XCTAssertFalse(adapted.isVerbatimWithoutAIAdaptation)
    }

    // 5b. Validator rejects English quiz questions on non-English tracks so German learners always get German quizzes
    func testValidatorRejectsEnglishQuizInNonEnglishArticle() {
        let germanWithEnglishQuiz = NewsStoryArticle(
            languageId: "german",
            cefrLevel: .A1,
            kind: .aiStory,
            topicTag: "City Life",
            title: "Ein Tag im Park",
            englishSubtitle: "A Day in the Park",
            summary: "A sunny day in the park.",
            paragraphs: [
                NewsStoryParagraph(
                    targetText: "Heute scheint die Sonne und viele Kinder spielen im großen Park.",
                    englishTranslation: "Today the sun is shining and many children are playing in the big park."
                )
            ],
            keywords: [
                NewsStoryKeyword(term: "Sonne", partOfSpeech: "Noun", meaning: "sun", cefrLevel: .A1, exampleInContext: "Heute scheint die Sonne und viele Kinder spielen im großen Park.")
            ],
            grammarPoints: [],
            quiz: [
                NewsStoryQuizQuestion(
                    prompt: "Where are the children playing today?",
                    options: ["In the big park", "At the train station", "Inside the library", "Near the bakery"],
                    correctIndex: 0,
                    explanation: "They play in the park.",
                    evidenceQuote: "Heute scheint die Sonne und viele Kinder spielen im großen Park."
                )
            ]
        )

        let outcome = NewsStoryValidator.validateAndRepair(germanWithEnglishQuiz)
        XCTAssertFalse(outcome.passedHardGate)
        XCTAssertTrue(outcome.article.quiz.isEmpty)
        XCTAssertTrue(outcome.failureReasons.contains { $0.contains("German") })
    }

    // 6. Zero-AI fallback produces a verbatim grounded reader pack directly from the RSS headline
    func testDirectGroundedFallbackWorksWithoutAIConfigured() async {
        let headline = NewsHeadlineItem(
            id: "bbc::1",
            languageId: "english",
            sourceName: "BBC News",
            title: "Solar Microgrids Expand Across Rural Communities",
            summary: "Local engineering cooperatives are installing solar microgrids to deliver steady evening electricity to rural schools and clinics.",
            linkURL: "https://www.bbc.co.uk/news/science-environment-0001",
            publishedAtISO: "2026-12-21T09:00:00Z"
        )
        let disabledConfig = AIProviderConfig(provider: .openai, apiKey: "", enabled: false)
        let tagesschauFullHTML = """
        <html>
          <head><style>p { color: red; }</style></head>
          <body>
            <nav><p>Navigation item that must be ignored completely here.</p></nav>
            <article>
              <p class="textabsatz m-ten">Mehrere Gemeinden im Süden bauen gemeinsam neue Solarparks, um Haushalte und Schulen zuverlässig mit sauberem Strom zu versorgen.</p>
              <p class="textabsatz m-ten">Die neuen Anlagen sollen bereits im kommenden Herbst ans Netz gehen und die kommunalen Energiekosten deutlich senken.</p>
              <p class="textabsatz m-ten">Bürgerinnen und Bürger können sich über lokale Energiegenossenschaften direkt an der Finanzierung der Projekte beteiligen.</p>
            </article>
            <footer><p>Cookie-Einstellungen und Datenschutzerklärung für alle Nutzer.</p></footer>
          </body>
        </html>
        """
        let mockFeedLoader: NewsFeedDataLoader = { req in
            let url = req.url ?? URL(string: "https://example.com")!
            if url.host?.contains("dw.com") == true {
                let res = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (Data(tagesschauFullHTML.utf8), res)
            }
            throw URLError(.notConnectedToInternet)
        }
        let service = NewsStoriesService(feedLoader: mockFeedLoader)
        let pack = await service.adaptLiveNewsHeadline(headline, targetLevel: .B1, config: disabledConfig)

        XCTAssertEqual(pack.kind, .liveNews)
        XCTAssertEqual(pack.sourceName, "BBC News")
        XCTAssertEqual(pack.sourceURL, headline.linkURL)
        XCTAssertEqual(pack.title, headline.title)
        XCTAssertFalse(pack.keywords.isEmpty)
        XCTAssertTrue(pack.groundingReport?.isHighConfidence == true)
        XCTAssertTrue(pack.isVerbatimWithoutAIAdaptation)
        XCTAssertFalse(pack.isAIAdapted)

        // When publisher HTML is reachable, verbatim pack loads ALL full extracted paragraphs (not just the RSS teaser!)
        let germanHeadline = NewsHeadlineItem(
            id: "dw::1",
            languageId: "german",
            sourceName: "Deutsche Welle",
            title: "Neue Solarprojekte starten im Süden",
            summary: "Kurzer Teaser.",
            linkURL: "https://www.dw.com/de/solarprojekte-pläne/a-12345"
        )
        let germanPack = await service.adaptLiveNewsHeadline(germanHeadline, targetLevel: .A2, config: disabledConfig)
        XCTAssertTrue(germanPack.isVerbatimWithoutAIAdaptation)
        XCTAssertEqual(germanPack.paragraphs.count, 3, "Must extract all 3 full article paragraphs instead of 1-line RSS teaser")
        XCTAssertTrue(germanPack.paragraphs[2].targetText.contains("Energiegenossenschaften"))
        XCTAssertGreaterThanOrEqual(germanPack.quiz.count, 3, "Verbatim full article must generate at least 3-4 German context-cloze quiz questions, never just 1")
        for q in germanPack.quiz {
            XCTAssertEqual(q.options.count, 4)
            XCTAssertTrue((0..<q.options.count).contains(q.correctIndex))
            XCTAssertFalse(NativeAudioEngine.isPredominantlyEnglish(q.prompt, targetLanguageId: "german"))
        }
    }

    // 6b. NewsArticleContentExtractor handles DW UTF-8 umlaut URLs, JSON-LD articleBody, and strips noise/boilerplate
    func testFullArticleExtractorHandlesUmlautURLsJSONLDAndStripsBoilerplate() {
        // DW URL with raw German umlaut `ä`
        let encodedURL = NewsArticleContentExtractor.safeURL(
            from: "https://www.dw.com/de/sachsen-anhalt-wie-weit-reichen-pläne/a-80270353?maca=de-rss"
        )
        XCTAssertNotNil(encodedURL)
        XCTAssertEqual(encodedURL?.host, "www.dw.com")

        // JSON-LD NewsArticle extraction (DW style with newlines)
        let dwHTML = """
        <html>
        <head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@type": "NewsArticle",
          "headline": "Neue Bahnverbindung im Norden",
          "articleBody": "Die Deutsche Bahn eröffnet im Herbst eine schnellere Direktverbindung zwischen Hamburg und Kopenhagen.\\nReisende sparen dadurch fast zwei Stunden Fahrzeit pro Richtung und profitieren von neuen Zügen.\\nVerkehrsexperten erwarten, dass deutlich mehr Pendler vom Auto auf die Schiene umsteigen."
        }
        </script>
        </head>
        <body>
          <article>
            <p>https://p.dw.com/p/shortlink DW auf Google bevorzugen</p>
            <p>Kurzer Teaser.</p>
          </article>
        </body>
        </html>
        """
        let extracted = NewsArticleContentExtractor.extractParagraphs(fromHTML: dwHTML, languageId: "german")
        XCTAssertEqual(extracted.count, 3)
        XCTAssertTrue(extracted[0].contains("Hamburg und Kopenhagen"))
        XCTAssertTrue(extracted[2].contains("Verkehrsexperten"))
        XCTAssertFalse(extracted.joined().contains("DW auf Google"))
    }

    // 7. CurriculumStore persists News & Stories articles, quiz completions, keyword mastery, bookmarks, and awards XP
    func testCurriculumStorePersistsNewsStoriesProgressKeywordMasteryAndAwardsXP() throws {
        let store = makeIsolatedStore()
        let curatedGermanA1 = try XCTUnwrap(store.newsStoryArticles(for: "german", level: .A1).first)
        let initialXP = store.playProfile.totalXP

        let gained = store.recordNewsStoryQuizCompletion(
            article: curatedGermanA1,
            correctCount: 3,
            totalCount: 3
        )
        XCTAssertGreaterThanOrEqual(gained, 30)
        XCTAssertEqual(store.playProfile.totalXP, initialXP + gained)
        XCTAssertEqual(store.completedNewsStoryCount(for: "german"), 1)

        let firstKeyword = try XCTUnwrap(curatedGermanA1.keywords.first)
        store.toggleNewsStoryKeywordMastered(articleId: curatedGermanA1.id, keywordId: firstKeyword.id)
        store.toggleNewsStoryBookmark(articleId: curatedGermanA1.id)

        let progress = store.newsStoryProgress(for: curatedGermanA1.id)
        XCTAssertTrue(progress.isCompleted)
        XCTAssertEqual(progress.bestQuizPercent, 100)
        XCTAssertTrue(progress.masteredKeywordIds.contains(firstKeyword.id))
        XCTAssertTrue(progress.isBookmarked)

        // Verify disk persistence via cache reload
        let reloadedSnapshot = store.newsStoriesCache.loadSnapshot()
        XCTAssertEqual(reloadedSnapshot.progressByArticleId[curatedGermanA1.id]?.bestQuizPercent, 100)
        XCTAssertTrue(reloadedSnapshot.progressByArticleId[curatedGermanA1.id]?.isBookmarked == true)
    }
}
