import Foundation

// MARK: - RSS Feed Catalog & Safe XML Parser

public struct NewsRSSFeedSource: Equatable, Sendable {
    public let languageId: String
    public let publisherName: String
    public let feedURL: URL

    public init(languageId: String, publisherName: String, feedURL: URL) {
        self.languageId = languageId
        self.publisherName = publisherName
        self.feedURL = feedURL
    }
}

public enum NewsRSSFeedCatalog {
    public static func feeds(for languageId: String) -> [NewsRSSFeedSource] {
        switch LearningLanguage.normalize(languageId) {
        case "german":
            return [
                NewsRSSFeedSource(
                    languageId: "german",
                    publisherName: "Tagesschau",
                    feedURL: URL(string: "https://www.tagesschau.de/infoservices/alle-meldungen-100~rss2.xml")!
                ),
                NewsRSSFeedSource(
                    languageId: "german",
                    publisherName: "Deutsche Welle",
                    feedURL: URL(string: "https://rss.dw.com/xml/rss-de-all")!
                )
            ]
        case "french":
            return [
                NewsRSSFeedSource(
                    languageId: "french",
                    publisherName: "France 24",
                    feedURL: URL(string: "https://www.france24.com/fr/rss")!
                ),
                NewsRSSFeedSource(
                    languageId: "french",
                    publisherName: "RFI",
                    feedURL: URL(string: "https://www.rfi.fr/fr/rss")!
                )
            ]
        case "japanese":
            return [
                NewsRSSFeedSource(
                    languageId: "japanese",
                    publisherName: "NHK News",
                    feedURL: URL(string: "https://www3.nhk.or.jp/rss/news/cat0.xml")!
                )
            ]
        default:
            return [
                NewsRSSFeedSource(
                    languageId: "english",
                    publisherName: "BBC News",
                    feedURL: URL(string: "https://feeds.bbci.co.uk/news/world/rss.xml")!
                ),
                NewsRSSFeedSource(
                    languageId: "english",
                    publisherName: "The Guardian",
                    feedURL: URL(string: "https://www.theguardian.com/world/rss")!
                )
            ]
        }
    }
}

/// Parses RSS 2.0 (`<item>`) and Atom (`<entry>`) feeds into clean, verified `NewsHeadlineItem` records.
public final class NewsRSSXMLParser: NSObject, XMLParserDelegate {
    private let languageId: String
    private let sourceName: String
    private var items: [NewsHeadlineItem] = []

    private var insideEntry = false
    private var currentElement = ""
    private var currentTitle = ""
    private var currentSummary = ""
    private var currentLink = ""
    private var currentPubDate = ""

    private init(languageId: String, sourceName: String) {
        self.languageId = LearningLanguage.normalize(languageId)
        self.sourceName = sourceName
    }

    public static func parse(
        data: Data,
        languageId: String,
        sourceName: String,
        limit: Int = 12
    ) -> [NewsHeadlineItem] {
        let delegate = NewsRSSXMLParser(languageId: languageId, sourceName: sourceName)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false
        parser.parse()
        return Array(delegate.items.prefix(limit))
    }

    public func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        let lower = elementName.lowercased()
        currentElement = lower
        if lower == "item" || lower == "entry" {
            insideEntry = true
            currentTitle = ""
            currentSummary = ""
            currentLink = ""
            currentPubDate = ""
        } else if insideEntry, lower == "link", let href = attributeDict["href"], !href.isEmpty {
            let rel = attributeDict["rel"]?.lowercased() ?? "alternate"
            if currentLink.isEmpty || rel == "alternate" {
                currentLink = href
            }
        }
    }

    public func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard insideEntry else { return }
        switch currentElement {
        case "title":
            currentTitle += string
        case "description", "summary", "content", "content:encoded":
            if currentSummary.count < 1600 {
                currentSummary += string
            }
        case "link":
            currentLink += string
        case "pubdate", "published", "updated", "dc:date":
            currentPubDate += string
        default:
            break
        }
    }

    public func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let lower = elementName.lowercased()
        if lower == "item" || lower == "entry" {
            insideEntry = false
            let title = Self.cleanXMLText(currentTitle)
            let summary = Self.cleanXMLText(currentSummary)
            let link = currentLink.trimmingCharacters(in: .whitespacesAndNewlines)
            let pubISO = Self.normalizeDateISO(currentPubDate.trimmingCharacters(in: .whitespacesAndNewlines))

            guard !title.isEmpty,
                  let url = NewsArticleContentExtractor.safeURL(from: link),
                  let scheme = url.scheme?.lowercased(),
                  scheme == "https" || scheme == "http" else {
                return
            }

            let canonicalLink = url.absoluteString
            let effectiveSummary = summary.isEmpty ? title : summary
            let stableID = "\(sourceName.lowercased())::\(canonicalLink)"
            items.append(
                NewsHeadlineItem(
                    id: stableID,
                    languageId: languageId,
                    sourceName: sourceName,
                    title: title,
                    summary: effectiveSummary,
                    linkURL: canonicalLink,
                    publishedAtISO: pubISO
                )
            )
        }
        currentElement = ""
    }

    public static func cleanXMLText(_ raw: String) -> String {
        var s = raw
            .replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&mdash;", with: "—")
            .replacingOccurrences(of: "&ndash;", with: "–")
            .replacingOccurrences(of: "&laquo;", with: "«")
            .replacingOccurrences(of: "&raquo;", with: "»")

        // Decode numeric HTML character references (&#8211;, &#x2019;, etc.)
        if let rx = try? NSRegularExpression(pattern: #"&#(x?[0-9A-Fa-f]+);"#) {
            let ns = s as NSString
            let matches = rx.matches(in: s, range: NSRange(location: 0, length: ns.length))
            if !matches.isEmpty {
                let mutable = NSMutableString(string: s)
                for match in matches.reversed() {
                    let codeStr = ns.substring(with: match.range(at: 1))
                    let scalarVal: UInt32?
                    if codeStr.lowercased().hasPrefix("x") {
                        scalarVal = UInt32(codeStr.dropFirst(), radix: 16)
                    } else {
                        scalarVal = UInt32(codeStr, radix: 10)
                    }
                    if let val = scalarVal, let scalar = UnicodeScalar(val) {
                        mutable.replaceCharacters(in: match.range, with: String(Character(scalar)))
                    }
                }
                s = String(mutable)
            }
        }

        return s
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalizeDateISO(_ raw: String) -> String? {
        guard !raw.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        if iso.date(from: raw) != nil {
            return raw
        }
        let rfcFormats = [
            "EEE, dd MMM yyyy HH:mm:ss Z",
            "EEE, d MMM yyyy HH:mm:ss Z",
            "EEE, dd MMM yyyy HH:mm:ss zzz",
            "yyyy-MM-dd'T'HH:mm:ssZ",
            "yyyy-MM-dd'T'HH:mm:ss.SSSZ"
        ]
        for format in rfcFormats {
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            df.dateFormat = format
            if let date = df.date(from: raw) {
                return iso.string(from: date)
            }
        }
        return nil
    }
}

// MARK: - Full-Article HTML & JSON-LD Extractor (Tagesschau, DW, BBC, Guardian, RFI, France 24, NHK)

/// Extracts clean, multi-paragraph journalistic prose directly from publisher HTML pages
/// so learners study the full story instead of a 1-sentence RSS teaser.
public enum NewsArticleContentExtractor {

    /// Safely constructs an `http`/`https` URL even when RSS paths contain raw UTF-8 characters
    /// (e.g., German umlauts in Deutsche Welle links like `remigrationspläne`).
    public static func safeURL(from raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let direct = URL(string: trimmed),
           let scheme = direct.scheme?.lowercased(),
           (scheme == "https" || scheme == "http"),
           direct.host != nil {
            return direct
        }
        // Percent-encode non-ASCII characters in path/query while preserving URL delimiters
        var allowed = CharacterSet.urlQueryAllowed
        allowed.insert(charactersIn: ":/?#[]@!$&'()*+,;=%")
        guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: allowed),
              let url = URL(string: encoded),
              let scheme = url.scheme?.lowercased(),
              (scheme == "https" || scheme == "http"),
              url.host != nil else {
            return nil
        }
        return url
    }

    private static let boilerplateSubstrings: [String] = [
        "dw auf google bevorzugen",
        "image source,",
        "getty images",
        "cookie-einstellungen",
        "datenschutzerklärung",
        "alle rechte vorbehalten",
        "sign up for our newsletter",
        "newsletter abonnieren",
        "mehr zum thema",
        "lesen sie auch",
        "sendung vom",
        "dieses video wurde",
        "skip to main content"
    ]

    public static func extractParagraphs(
        fromHTML html: String,
        languageId: String,
        maxParagraphs: Int = 12
    ) -> [String] {
        guard !html.isEmpty else { return [] }
        let lang = LearningLanguage.normalize(languageId)
        let minParagraphLength = (lang == "japanese") ? 18 : 40

        // Strategy 1: Dedicated Tagesschau body paragraphs (<p class="...textabsatz...">)
        let tagesschauParas = extractMatchingParagraphs(
            pattern: #"<p\b[^>]*class="[^"]*textabsatz[^"]*"[^>]*>([\s\S]*?)</p>"#,
            in: stripNoiseTags(html),
            minLength: minParagraphLength
        )
        if tagesschauParas.count >= 2 && totalCharCount(tagesschauParas) >= 240 {
            return Array(deduplicate(tagesschauParas).prefix(maxParagraphs))
        }

        // Strategy 2: Structured JSON-LD `NewsArticle.articleBody` (DW, Tagesschau fallback, many publishers)
        if let articleBody = extractJSONLDArticleBody(from: html), articleBody.count >= 240 {
            let splitParas = splitArticleBodyIntoParagraphs(articleBody, minLength: minParagraphLength)
            if !splitParas.isEmpty {
                return Array(deduplicate(splitParas).prefix(maxParagraphs))
            }
        }

        // Strategy 3: Semantic <article> or <main> <p> extraction after stripping non-prose tags
        let cleanedHTML = stripNoiseTags(html)
        let scopeHTML = firstMatchGroup(pattern: #"<article\b[^>]*>([\s\S]*?)</article>"#, in: cleanedHTML)
            ?? firstMatchGroup(pattern: #"<main\b[^>]*>([\s\S]*?)</main>"#, in: cleanedHTML)
            ?? cleanedHTML

        let semanticParas = extractMatchingParagraphs(
            pattern: #"<p\b[^>]*>([\s\S]*?)</p>"#,
            in: scopeHTML,
            minLength: minParagraphLength
        )
        return Array(deduplicate(semanticParas).prefix(maxParagraphs))
    }

    private static func stripNoiseTags(_ html: String) -> String {
        let noiseTags = [
            "script", "style", "noscript", "svg", "nav", "header",
            "footer", "aside", "figure", "figcaption", "form", "button", "iframe"
        ]
        var cleaned = html
        for tag in noiseTags {
            cleaned = cleaned.replacingOccurrences(
                of: "<\(tag)\\b[^>]*>[\\s\\S]*?</\(tag)>",
                with: " ",
                options: [.regularExpression, .caseInsensitive]
            )
        }
        return cleaned
    }

    private static func extractJSONLDArticleBody(from html: String) -> String? {
        guard let rx = try? NSRegularExpression(
            pattern: #"<script\b[^>]*type=["']application/ld\+json["'][^>]*>([\s\S]*?)</script>"#,
            options: [.caseInsensitive]
        ) else {
            return nil
        }
        let ns = html as NSString
        let matches = rx.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var bestBody: String? = nil

        for match in matches {
            let range = match.range(at: 1)
            guard range.location != NSNotFound else { continue }
            let jsonRaw = ns.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let data = jsonRaw.data(using: .utf8),
                  let parsed = try? JSONSerialization.jsonObject(with: data) else {
                continue
            }
            for body in collectArticleBodies(from: parsed) {
                let cleaned = decodePreservingNewlines(body)
                if cleaned.count > (bestBody?.count ?? 0) {
                    bestBody = cleaned
                }
            }
        }
        return bestBody
    }

    private static func collectArticleBodies(from jsonObject: Any) -> [String] {
        var found: [String] = []
        if let dict = jsonObject as? [String: Any] {
            if let body = dict["articleBody"] as? String, !body.isEmpty {
                found.append(body)
            }
            if let graph = dict["@graph"] as? [Any] {
                for item in graph {
                    found.append(contentsOf: collectArticleBodies(from: item))
                }
            }
        } else if let array = jsonObject as? [Any] {
            for item in array {
                found.append(contentsOf: collectArticleBodies(from: item))
            }
        }
        return found
    }

    private static func decodePreservingNewlines(_ raw: String) -> String {
        let lines = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
            .map { NewsRSSXMLParser.cleanXMLText($0) }
            .filter { !$0.isEmpty }
        return lines.joined(separator: "\n")
    }

    private static func splitArticleBodyIntoParagraphs(_ body: String, minLength: Int) -> [String] {
        let explicitLines = body
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { isCleanProseParagraph($0, minLength: minLength) }

        if explicitLines.count >= 2 {
            return explicitLines
        }

        // If the publisher flattened `articleBody` onto one line (like Tagesschau JSON-LD),
        // group every 2–3 sentences cleanly into readable paragraphs (~360 chars).
        var sentences: [String] = []
        var current = ""
        for ch in body {
            current.append(ch)
            if ".!?。！？".contains(ch) {
                let s = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if s.count >= 12 {
                    sentences.append(s)
                    current = ""
                }
            }
        }
        let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if tail.count >= 12 { sentences.append(tail) }

        var grouped: [String] = []
        var buffer = ""
        for s in sentences {
            if buffer.isEmpty {
                buffer = s
            } else if buffer.count + s.count <= 420 {
                buffer += " " + s
            } else {
                if isCleanProseParagraph(buffer, minLength: minLength) {
                    grouped.append(buffer)
                }
                buffer = s
            }
        }
        if isCleanProseParagraph(buffer, minLength: minLength) {
            grouped.append(buffer)
        }
        return grouped.isEmpty ? [body] : grouped
    }

    private static func extractMatchingParagraphs(pattern: String, in html: String, minLength: Int) -> [String] {
        guard let rx = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return []
        }
        let ns = html as NSString
        let matches = rx.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var out: [String] = []
        for match in matches {
            let r = match.range(at: 1)
            guard r.location != NSNotFound else { continue }
            let rawInner = ns.substring(with: r)
            let clean = NewsRSSXMLParser.cleanXMLText(rawInner)
            if isCleanProseParagraph(clean, minLength: minLength) {
                out.append(clean)
            }
        }
        return out
    }

    private static func isCleanProseParagraph(_ text: String, minLength: Int) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= minLength else { return false }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") { return false }
        if lower.contains("{") && lower.contains("}") && lower.contains(":") { return false }
        if boilerplateSubstrings.contains(where: { lower.contains($0) }) { return false }
        return true
    }

    private static func firstMatchGroup(pattern: String, in text: String) -> String? {
        guard let rx = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = rx.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)),
              match.range(at: 1).location != NSNotFound else {
            return nil
        }
        return (text as NSString).substring(with: match.range(at: 1))
    }

    private static func deduplicate(_ paragraphs: [String]) -> [String] {
        var seen = Set<String>()
        return paragraphs.filter { p in
            let key = p.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            return !key.isEmpty && seen.insert(key).inserted
        }
    }

    private static func totalCharCount(_ paragraphs: [String]) -> Int {
        paragraphs.reduce(0) { $0 + $1.count }
    }
}

// MARK: - Anti-Hallucination Grounding Validator

public struct NewsStoryValidationOutcome: Sendable {
    public let article: NewsStoryArticle
    public let passedHardGate: Bool
    public let failureReasons: [String]
}

/// Deterministic post-generation verifier that catches LLM hallucinations before content reaches learners:
/// 1. Target-language script & English-leak check
/// 2. Placeholder echo rejection
/// 3. Source-to-adaptation factual number-drift detection (for grounded live news / custom articles)
/// 4. Keyword-in-text grounding (prunes phantom vocabulary not present in the article)
/// 5. Grammar example & quiz evidence anchoring to exact sentences from the article
public enum NewsStoryValidator {

    public static func validateAndRepair(
        _ rawArticle: NewsStoryArticle,
        sourceTextForGrounding: String? = nil
    ) -> NewsStoryValidationOutcome {
        let lang = LearningLanguage.normalize(rawArticle.languageId)
        let isNonEnglish = lang != "english"
        var failureReasons: [String] = []
        var notes: [String] = []

        // 1. Filter & verify paragraphs
        let cleanTitle = rawArticle.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanTitle.isEmpty || PlayContentQualityValidator.containsUnfilledPlaceholder(cleanTitle) {
            failureReasons.append("Title is empty or contains placeholder text.")
        } else if isNonEnglish && NativeAudioEngine.isPredominantlyEnglish(cleanTitle, targetLanguageId: lang) {
            failureReasons.append("Title leaked English instead of \(LearningLanguage.from(lang).name).")
        }

        let validParagraphs = rawArticle.paragraphs.compactMap { p -> NewsStoryParagraph? in
            let target = p.targetText.trimmingCharacters(in: .whitespacesAndNewlines)
            let english = p.englishTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
            guard target.count >= 12 else { return nil }
            guard !PlayContentQualityValidator.containsUnfilledPlaceholder(target) else { return nil }
            if isNonEnglish && NativeAudioEngine.isPredominantlyEnglish(target, targetLanguageId: lang) {
                return nil
            }
            return NewsStoryParagraph(
                id: p.id,
                targetText: target,
                englishTranslation: english.isEmpty ? "Translation unavailable." : english
            )
        }

        if validParagraphs.isEmpty {
            failureReasons.append("No valid target-language paragraphs produced.")
        } else if validParagraphs.count < rawArticle.paragraphs.count {
            notes.append("Filtered \(rawArticle.paragraphs.count - validParagraphs.count) paragraph(s) that did not match the target language.")
        }

        let fullText = ([cleanTitle] + validParagraphs.map(\.targetText)).joined(separator: "\n")
        let allSentences = extractSentences(from: validParagraphs.map(\.targetText))

        // 2. Factual numeric-drift check when grounded in a real source article
        var ungroundedNumbers: [String] = []
        if let sourceText = sourceTextForGrounding, !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let sourceNumbers = extractSignificantNumbers(from: sourceText)
            let adaptedNumbers = extractSignificantNumbers(from: fullText)
            for num in adaptedNumbers where !sourceNumbers.contains(num) {
                if !ungroundedNumbers.contains(num) {
                    ungroundedNumbers.append(num)
                }
            }
            if !ungroundedNumbers.isEmpty {
                notes.append("Flagged figure(s) not present in the original RSS excerpt: \(ungroundedNumbers.joined(separator: ", ")).")
            }
        }

        // 3. Keyword grounding check — keep only terms that genuinely appear in the article text
        let totalRawKeywords = rawArticle.keywords.count
        var verifiedKeywords: [NewsStoryKeyword] = []
        var seenTerms = Set<String>()
        for kw in rawArticle.keywords {
            let term = kw.term.trimmingCharacters(in: .whitespacesAndNewlines)
            let meaning = kw.meaning.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !term.isEmpty, !meaning.isEmpty else { continue }
            guard !PlayContentQualityValidator.containsUnfilledPlaceholder(term),
                  !PlayContentQualityValidator.containsUnfilledPlaceholder(meaning) else { continue }
            if isNonEnglish && NativeAudioEngine.isPredominantlyEnglish(term, targetLanguageId: lang) {
                continue
            }
            guard termAppearsInText(term, text: fullText, languageId: lang) else { continue }
            let key = normalizeForMatching(term)
            guard seenTerms.insert(key).inserted else { continue }

            let anchoredContext = bestMatchingSentence(for: term, preferred: kw.exampleInContext, in: allSentences, languageId: lang)
            verifiedKeywords.append(
                NewsStoryKeyword(
                    id: kw.id,
                    term: term,
                    reading: kw.reading?.trimmingCharacters(in: .whitespacesAndNewlines),
                    partOfSpeech: kw.partOfSpeech.isEmpty ? "Expression" : kw.partOfSpeech,
                    meaning: meaning,
                    cefrLevel: kw.cefrLevel,
                    exampleInContext: anchoredContext
                )
            )
        }
        if verifiedKeywords.count < totalRawKeywords {
            notes.append("Removed \(totalRawKeywords - verifiedKeywords.count) ungrounded keyword(s) not found in the text.")
        }

        // 4. Grammar example grounding check — anchor examples to actual sentences in the article
        var verifiedGrammar: [NewsStoryGrammarPoint] = []
        var groundedGrammarCount = 0
        for gp in rawArticle.grammarPoints {
            let title = gp.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let explanation = gp.explanation.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty, !explanation.isEmpty else { continue }
            guard !PlayContentQualityValidator.containsUnfilledPlaceholder(title) else { continue }

            let candidate = gp.exampleFromText.trimmingCharacters(in: .whitespacesAndNewlines)
            let exampleInText: String
            if sentenceAppearsInText(candidate, text: fullText, sentences: allSentences) {
                exampleInText = candidate
                groundedGrammarCount += 1
            } else if let fallbackSentence = bestMatchingSentenceOrFirst(preferred: candidate, in: allSentences) {
                exampleInText = fallbackSentence
                groundedGrammarCount += 1
            } else {
                exampleInText = candidate
            }

            verifiedGrammar.append(
                NewsStoryGrammarPoint(
                    id: gp.id,
                    title: title,
                    formula: gp.formula.trimmingCharacters(in: .whitespacesAndNewlines),
                    explanation: explanation,
                    exampleFromText: exampleInText,
                    pitfallTip: gp.pitfallTip.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            )
        }

        // 5. Quiz structural, target-language & evidence verification
        var validQuiz: [NewsStoryQuizQuestion] = []
        var skippedEnglishQuizCount = 0
        for q in rawArticle.quiz {
            let prompt = q.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !prompt.isEmpty, !PlayContentQualityValidator.containsUnfilledPlaceholder(prompt) else { continue }
            if isNonEnglish && NativeAudioEngine.isPredominantlyEnglish(prompt, targetLanguageId: lang) {
                skippedEnglishQuizCount += 1
                continue
            }
            var uniqueOptions: [String] = []
            var seenOpt = Set<String>()
            var remappedCorrect: Int? = nil
            var englishOptionCount = 0
            for (idx, opt) in q.options.enumerated() {
                let cleaned = opt.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleaned.isEmpty, !PlayContentQualityValidator.containsUnfilledPlaceholder(cleaned) else { continue }
                if isNonEnglish && NativeAudioEngine.isPredominantlyEnglish(cleaned, targetLanguageId: lang) {
                    englishOptionCount += 1
                }
                let key = cleaned.lowercased()
                if seenOpt.insert(key).inserted {
                    if idx == q.correctIndex {
                        remappedCorrect = uniqueOptions.count
                    }
                    uniqueOptions.append(cleaned)
                }
            }
            if isNonEnglish && englishOptionCount >= 2 {
                skippedEnglishQuizCount += 1
                continue
            }
            guard uniqueOptions.count >= 3, let correctIdx = remappedCorrect else { continue }

            let evidence = sentenceAppearsInText(q.evidenceQuote, text: fullText, sentences: allSentences)
                ? q.evidenceQuote.trimmingCharacters(in: .whitespacesAndNewlines)
                : (bestMatchingSentenceOrFirst(preferred: q.evidenceQuote + " " + uniqueOptions[correctIdx], in: allSentences) ?? "")

            validQuiz.append(
                NewsStoryQuizQuestion(
                    id: q.id,
                    prompt: prompt,
                    options: Array(uniqueOptions.prefix(4)),
                    correctIndex: min(correctIdx, min(uniqueOptions.count, 4) - 1),
                    explanation: q.explanation.trimmingCharacters(in: .whitespacesAndNewlines),
                    evidenceQuote: evidence
                )
            )
        }
        if skippedEnglishQuizCount > 0 {
            notes.append("Filtered \(skippedEnglishQuizCount) quiz question(s) written in English instead of \(LearningLanguage.from(lang).name).")
            if validQuiz.isEmpty {
                failureReasons.append("Quiz questions and options must be written strictly in \(LearningLanguage.from(lang).name) (CEFR \(rawArticle.cefrLevel.rawValue)), not English.")
            }
        }

        let report = NewsStoryGroundingReport(
            isSourceGrounded: sourceTextForGrounding != nil || rawArticle.kind == .curatedStory,
            verifiedKeywordCount: verifiedKeywords.count,
            totalKeywordCount: verifiedKeywords.count,
            verifiedGrammarExamples: groundedGrammarCount,
            totalGrammarPoints: verifiedGrammar.count,
            ungroundedNumbersFlagged: ungroundedNumbers,
            notes: notes
        )

        let repaired = NewsStoryArticle(
            id: rawArticle.id,
            languageId: lang,
            cefrLevel: rawArticle.cefrLevel,
            kind: rawArticle.kind,
            topicTag: rawArticle.topicTag,
            title: cleanTitle.isEmpty ? rawArticle.title : cleanTitle,
            englishSubtitle: rawArticle.englishSubtitle,
            summary: rawArticle.summary,
            paragraphs: validParagraphs.isEmpty ? rawArticle.paragraphs : validParagraphs,
            keywords: verifiedKeywords,
            grammarPoints: verifiedGrammar,
            quiz: validQuiz,
            estimatedReadMinutes: max(1, (fullText.count / 650) + 1),
            sourceName: rawArticle.sourceName,
            sourceURL: rawArticle.sourceURL,
            publishedAtISO: rawArticle.publishedAtISO,
            originalSourceExcerpt: rawArticle.originalSourceExcerpt,
            createdAtISO: rawArticle.createdAtISO,
            modelLabel: rawArticle.modelLabel,
            groundingReport: report
        )

        let hardPass = failureReasons.isEmpty && !validParagraphs.isEmpty && !verifiedKeywords.isEmpty && !validQuiz.isEmpty
        return NewsStoryValidationOutcome(article: repaired, passedHardGate: hardPass, failureReasons: failureReasons)
    }

    // MARK: - Grounding Matching Utilities

    public static func termAppearsInText(_ term: String, text: String, languageId: String) -> Bool {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if LearningLanguage.normalize(languageId) == "japanese" {
            if text.contains(trimmed) { return true }
            // Allow matching kanji/kana stem when conjugated (e.g. 借りました vs 借りる -> first 2+ chars)
            if trimmed.count >= 2 {
                let prefix = String(trimmed.prefix(max(2, trimmed.count - 1)))
                if text.contains(prefix) { return true }
            }
            return false
        }

        let normText = normalizeForMatching(text)
        let normTerm = normalizeForMatching(trimmed)
        if normText.contains(normTerm) { return true }

        // Strip leading German/French articles (der/die/das/le/la/les/l'/un/une/ein/eine)
        let strippedArticle = normTerm.replacingOccurrences(
            of: #"^(?:der|die|das|den|dem|des|ein|eine|einen|le|la|les|l'|un|une|des|sich|to)\s+"#,
            with: "",
            options: .regularExpression
        )
        if strippedArticle.count >= 3 && normText.contains(strippedArticle) {
            return true
        }

        // Inflected stem match for longer European words (e.g., bestellen -> bestellt)
        let tokens = strippedArticle.split(whereSeparator: \.isWhitespace).map(String.init)
        if let head = tokens.max(by: { $0.count < $1.count }), head.count >= 5 {
            let stem = String(head.prefix(max(4, head.count - 2)))
            if normText.contains(stem) { return true }
        }
        return false
    }

    public static func extractSignificantNumbers(from text: String) -> Set<String> {
        guard let rx = try? NSRegularExpression(pattern: #"\b\d+(?:[.,]\d+)?%|\b\d{2,}(?:[.,]\d+)?\b"#) else {
            return []
        }
        let ns = text as NSString
        let matches = rx.matches(in: text, range: NSRange(location: 0, length: ns.length))
        return Set(matches.map { ns.substring(with: $0.range) })
    }

    private static func sentenceAppearsInText(_ candidate: String, text: String, sentences: [String]) -> Bool {
        let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 6 else { return false }
        let normCand = normalizeForMatching(trimmed)
        let normText = normalizeForMatching(text)
        if normText.contains(normCand) { return true }

        // Allow minor punctuation differences if >= 70% of content words match a real sentence
        let candTokens = Set(normCand.split(whereSeparator: \.isWhitespace).filter { $0.count >= 3 }.map(String.init))
        guard !candTokens.isEmpty else { return false }
        for s in sentences {
            let sTokens = Set(normalizeForMatching(s).split(whereSeparator: \.isWhitespace).filter { $0.count >= 3 }.map(String.init))
            let overlap = candTokens.intersection(sTokens).count
            if Double(overlap) / Double(candTokens.count) >= 0.70 {
                return true
            }
        }
        return false
    }

    private static func extractSentences(from paragraphs: [String]) -> [String] {
        var result: [String] = []
        for p in paragraphs {
            var current = ""
            for ch in p {
                current.append(ch)
                if ".!?。！？".contains(ch) {
                    let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmed.count >= 6 { result.append(trimmed) }
                    current = ""
                }
            }
            let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
            if tail.count >= 6 { result.append(tail) }
        }
        return result
    }

    private static func bestMatchingSentence(for term: String, preferred: String, in sentences: [String], languageId: String) -> String {
        let cleanPreferred = preferred.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanPreferred.isEmpty,
           sentences.contains(where: { normalizeForMatching($0).contains(normalizeForMatching(cleanPreferred)) || normalizeForMatching(cleanPreferred).contains(normalizeForMatching($0)) }) {
            return cleanPreferred
        }
        if let match = sentences.first(where: { termAppearsInText(term, text: $0, languageId: languageId) }) {
            return match
        }
        return sentences.first ?? cleanPreferred
    }

    private static func bestMatchingSentenceOrFirst(preferred: String, in sentences: [String]) -> String? {
        guard !sentences.isEmpty else { return nil }
        let prefTokens = Set(normalizeForMatching(preferred).split(whereSeparator: \.isWhitespace).filter { $0.count >= 3 }.map(String.init))
        guard !prefTokens.isEmpty else { return sentences.first }
        var best = sentences[0]
        var bestScore = -1
        for s in sentences {
            let sTokens = Set(normalizeForMatching(s).split(whereSeparator: \.isWhitespace).filter { $0.count >= 3 }.map(String.init))
            let score = prefTokens.intersection(sTokens).count
            if score > bestScore {
                bestScore = score
                best = s
            }
        }
        return best
    }

    private static func normalizeForMatching(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: #"[^\p{L}\p{N}\s']"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Local Atomic Disk Cache

public final class LocalNewsStoriesCache: @unchecked Sendable {
    public static let maxStoredArticles = 40
    private let fileURL: URL
    private let lock = NSLock()
    private var snapshot: NewsStoriesCacheSnapshot

    public init(directory: URL? = nil) {
        let baseDir = directory ?? Self.defaultCacheDirectory()
        self.fileURL = baseDir.appendingPathComponent("news-stories-cache-v1.json")
        self.snapshot = Self.loadFromDisk(url: fileURL)
    }

    public static func defaultCacheDirectory() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("LinguaVerve", isDirectory: true)
    }

    public func loadSnapshot() -> NewsStoriesCacheSnapshot {
        lock.lock()
        defer { lock.unlock() }
        return snapshot
    }

    public func saveArticle(_ article: NewsStoryArticle) -> NewsStoriesCacheSnapshot {
        lock.lock()
        defer { lock.unlock() }
        snapshot.articles.removeAll { $0.id == article.id }
        snapshot.articles.insert(article, at: 0)
        if snapshot.articles.count > Self.maxStoredArticles {
            snapshot.articles = Array(snapshot.articles.prefix(Self.maxStoredArticles))
        }
        snapshot.updatedAtISO = ISO8601DateFormatter().string(from: Date())
        persistLocked()
        return snapshot
    }

    public func deleteArticle(id: String) -> NewsStoriesCacheSnapshot {
        lock.lock()
        defer { lock.unlock() }
        snapshot.articles.removeAll { $0.id == id }
        snapshot.progressByArticleId.removeValue(forKey: id)
        snapshot.updatedAtISO = ISO8601DateFormatter().string(from: Date())
        persistLocked()
        return snapshot
    }

    public func saveProgress(_ record: NewsStoryProgressRecord) -> NewsStoriesCacheSnapshot {
        lock.lock()
        defer { lock.unlock() }
        snapshot.progressByArticleId[record.articleId] = record
        snapshot.updatedAtISO = ISO8601DateFormatter().string(from: Date())
        persistLocked()
        return snapshot
    }

    public func saveHeadlines(_ headlines: [NewsHeadlineItem], languageId: String) -> NewsStoriesCacheSnapshot {
        lock.lock()
        defer { lock.unlock() }
        let lang = LearningLanguage.normalize(languageId)
        snapshot.cachedHeadlinesByLanguage[lang] = Array(headlines.prefix(20))
        snapshot.updatedAtISO = ISO8601DateFormatter().string(from: Date())
        persistLocked()
        return snapshot
    }

    private func persistLocked() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(snapshot) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    private static func loadFromDisk(url: URL) -> NewsStoriesCacheSnapshot {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(NewsStoriesCacheSnapshot.self, from: data) else {
            return NewsStoriesCacheSnapshot()
        }
        return decoded
    }
}

// MARK: - Grounded News & Stories AI + RSS Service

public enum NewsStoriesServiceError: LocalizedError, Sendable {
    case aiNotConfigured
    case noFeedsAvailable
    case emptySourceText
    case generationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .aiNotConfigured:
            return "Connect an AI provider (Ollama, LM Studio, OpenAI, Gemini, OpenRouter, or Apple Intelligence) to adapt live articles or generate graded stories."
        case .noFeedsAvailable:
            return "Could not reach live news feeds right now. Check your internet connection or study from the curated library."
        case .emptySourceText:
            return "Paste at least one short paragraph of source text to build a grounded study pack."
        case .generationFailed(let detail):
            return detail
        }
    }
}

public typealias NewsFeedDataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)

public struct NewsStoriesService: Sendable {
    private let aiClient: AIClientService
    private let feedLoader: NewsFeedDataLoader

    public init(
        aiClient: AIClientService = AIClientService(),
        feedLoader: @escaping NewsFeedDataLoader = { req in
            try await URLSession.shared.data(for: req)
        }
    ) {
        self.aiClient = aiClient
        self.feedLoader = feedLoader
    }

    // MARK: - 1. Fetch Live Grounded RSS News Headlines

    public func fetchLiveHeadlines(
        languageId: String,
        limit: Int = 10
    ) async throws -> [NewsHeadlineItem] {
        let lang = LearningLanguage.normalize(languageId)
        let feeds = NewsRSSFeedCatalog.feeds(for: lang)
        guard !feeds.isEmpty else { throw NewsStoriesServiceError.noFeedsAvailable }

        var batches: [[NewsHeadlineItem]] = []
        await withTaskGroup(of: [NewsHeadlineItem].self) { group in
            for feed in feeds {
                group.addTask {
                    var req = URLRequest(url: feed.feedURL)
                    req.timeoutInterval = 12
                    req.setValue("LinguaVerve/1.0 (macOS Language Reader)", forHTTPHeaderField: "User-Agent")
                    req.setValue("application/rss+xml, application/atom+xml, application/xml, text/xml", forHTTPHeaderField: "Accept")
                    guard let (data, response) = try? await feedLoader(req),
                          let http = response as? HTTPURLResponse,
                          (200..<300).contains(http.statusCode) else {
                        return []
                    }
                    return NewsRSSXMLParser.parse(
                        data: data,
                        languageId: lang,
                        sourceName: feed.publisherName,
                        limit: max(8, limit)
                    )
                }
            }
            for await batch in group where !batch.isEmpty {
                batches.append(batch.sorted { ($0.publishedAtISO ?? "") > ($1.publishedAtISO ?? "") })
            }
        }

        // Interleave publishers round-robin so learners see diverse sources (e.g., Tagesschau + Deutsche Welle)
        var interleaved: [NewsHeadlineItem] = []
        let maxCount = batches.map(\.count).max() ?? 0
        for idx in 0..<maxCount {
            for batch in batches where idx < batch.count {
                interleaved.append(batch[idx])
            }
        }

        var seen = Set<String>()
        let unique = interleaved.filter { item in
            let key = item.title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            return !key.isEmpty && seen.insert(key).inserted
        }
        if unique.isEmpty {
            throw NewsStoriesServiceError.noFeedsAvailable
        }
        return Array(unique.prefix(limit))
    }

    // MARK: - 1b. Fetch Full Article Body from Publisher Page (Zero Truncated Teasers)

    public func fetchFullArticleParagraphs(
        from urlString: String,
        languageId: String,
        maxParagraphs: Int = 12
    ) async -> [String] {
        guard let url = NewsArticleContentExtractor.safeURL(from: urlString) else { return [] }
        var req = URLRequest(url: url)
        req.timeoutInterval = 14
        req.setValue("LinguaVerve/1.0 (macOS Language Reader)", forHTTPHeaderField: "User-Agent")
        req.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        req.setValue("de-DE,de;q=0.9,en;q=0.8,fr;q=0.7,ja;q=0.7", forHTTPHeaderField: "Accept-Language")

        guard let (data, response) = try? await feedLoader(req),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            return []
        }

        return NewsArticleContentExtractor.extractParagraphs(
            fromHTML: html,
            languageId: languageId,
            maxParagraphs: maxParagraphs
        )
    }

    // MARK: - 2. Grounded Adaptation of Real Live News Headline -> CEFR Study Pack

    public func adaptLiveNewsHeadline(
        _ headline: NewsHeadlineItem,
        targetLevel: CEFRLevel,
        config: AIProviderConfig
    ) async -> NewsStoryArticle {
        let lang = LearningLanguage.normalize(headline.languageId)
        let effective = config.resolved(for: lang)

        // Fetch full publisher article body so both AI adaptation and verbatim reading have the complete story!
        let fetchedParagraphs = await fetchFullArticleParagraphs(
            from: headline.linkURL,
            languageId: lang,
            maxParagraphs: 12
        )
        let sourceParagraphs: [String]
        if !fetchedParagraphs.isEmpty {
            sourceParagraphs = fetchedParagraphs
        } else {
            let fallbackSummary = headline.summary.trimmingCharacters(in: .whitespacesAndNewlines)
            sourceParagraphs = fallbackSummary.isEmpty ? [headline.title] : [fallbackSummary]
        }

        let sourceCharBudget = (effective.provider == .appleFoundation) ? 1800 : 4200
        let fullSourceText = Self.assembleBoundedSourceText(
            title: headline.title,
            paragraphs: sourceParagraphs,
            maxChars: sourceCharBudget
        )

        var aiFallbackError: String? = nil
        if effective.isReady {
            do {
                let adapted = try await generateValidatedPackWithAI(
                    kind: .liveNews,
                    languageId: lang,
                    level: targetLevel,
                    topicTag: "Live News · \(headline.sourceName)",
                    sourceText: fullSourceText,
                    sourceName: headline.sourceName,
                    sourceURL: headline.linkURL,
                    publishedAtISO: headline.publishedAtISO,
                    config: effective,
                    temperature: 0.2
                )
                return Self.ensureMinimumQuizQuestions(for: adapted, minimum: 3)
            } catch {
                aiFallbackError = error.localizedDescription
            }
        }

        // Zero-hallucination deterministic fallback displaying the FULL fetched publisher paragraphs verbatim
        // with 3-4 grounded target-language context-cloze quiz questions.
        return buildDirectGroundedNewsPack(
            from: headline,
            fullParagraphs: sourceParagraphs,
            fetchedFullArticle: !fetchedParagraphs.isEmpty,
            targetLevel: targetLevel,
            aiFallbackReason: aiFallbackError
        )
    }

    private static func assembleBoundedSourceText(title: String, paragraphs: [String], maxChars: Int) -> String {
        var result = title
        for p in paragraphs {
            let trimmed = p.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if result.count + trimmed.count + 2 > maxChars && result.count > title.count + 400 {
                break
            }
            result += "\n\n" + trimmed
        }
        return result
    }

    // MARK: - 3. Grounded Adaptation of User-Pasted Article Text

    public func adaptCustomArticle(
        rawText: String,
        sourceTitle: String?,
        languageId: String,
        targetLevel: CEFRLevel,
        config: AIProviderConfig
    ) async throws -> NewsStoryArticle {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 24 else {
            throw NewsStoriesServiceError.emptySourceText
        }
        let lang = LearningLanguage.normalize(languageId)
        let effective = config.resolved(for: lang)

        if effective.isReady {
            let adapted = try await generateValidatedPackWithAI(
                kind: .customArticle,
                languageId: lang,
                level: targetLevel,
                topicTag: "Your Article",
                sourceText: trimmed,
                sourceName: sourceTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? sourceTitle : "Pasted Article",
                sourceURL: nil,
                publishedAtISO: ISO8601DateFormatter().string(from: Date()),
                config: effective,
                temperature: 0.2
            )
            return Self.ensureMinimumQuizQuestions(for: adapted, minimum: 3)
        }

        let syntheticHeadline = NewsHeadlineItem(
            id: "custom::\(UUID().uuidString)",
            languageId: lang,
            sourceName: sourceTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? sourceTitle! : "Pasted Article",
            title: sourceTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? sourceTitle! : String(trimmed.prefix(72)),
            summary: trimmed,
            linkURL: "",
            publishedAtISO: ISO8601DateFormatter().string(from: Date())
        )
        let pastedParagraphs = trimmed
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let direct = buildDirectGroundedNewsPack(
            from: syntheticHeadline,
            fullParagraphs: pastedParagraphs.isEmpty ? [trimmed] : pastedParagraphs,
            fetchedFullArticle: true,
            targetLevel: targetLevel
        )
        return NewsStoryArticle(
            id: direct.id,
            languageId: direct.languageId,
            cefrLevel: targetLevel,
            kind: .customArticle,
            topicTag: "Your Article",
            title: direct.title,
            englishSubtitle: direct.englishSubtitle,
            summary: direct.summary,
            paragraphs: direct.paragraphs,
            keywords: direct.keywords,
            grammarPoints: direct.grammarPoints,
            quiz: direct.quiz,
            estimatedReadMinutes: direct.estimatedReadMinutes,
            sourceName: direct.sourceName,
            sourceURL: nil,
            publishedAtISO: direct.publishedAtISO,
            originalSourceExcerpt: trimmed,
            modelLabel: "Direct Grounded Reader",
            groundingReport: direct.groundingReport
        )
    }

    // MARK: - 4. CEFR-Graded Story Generator (Explicitly Labeled Fiction, Anti-Hallucination Verified)

    public func generateGradedStory(
        languageId: String,
        level: CEFRLevel,
        topic: String,
        config: AIProviderConfig
    ) async throws -> NewsStoryArticle {
        let lang = LearningLanguage.normalize(languageId)
        let effective = config.resolved(for: lang)
        guard effective.isReady else {
            throw NewsStoriesServiceError.aiNotConfigured
        }
        let cleanTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? NewsStoryTopicPreset.dailyLife.rawValue
            : topic.trimmingCharacters(in: .whitespacesAndNewlines)

        let story = try await generateValidatedPackWithAI(
            kind: .aiStory,
            languageId: lang,
            level: level,
            topicTag: cleanTopic,
            sourceText: nil,
            sourceName: nil,
            sourceURL: nil,
            publishedAtISO: nil,
            config: effective,
            temperature: 0.35
        )
        return Self.ensureMinimumQuizQuestions(for: story, minimum: 3)
    }

    // MARK: - Structured AI Request + Deterministic Validation & Corrective Retry

    private struct RawAIStudyPackDTO: Decodable {
        struct ParagraphDTO: Decodable {
            let targetText: String
            let englishTranslation: String
        }
        struct KeywordDTO: Decodable {
            let term: String
            let reading: String?
            let partOfSpeech: String?
            let meaning: String
            let exampleInContext: String?
        }
        struct GrammarDTO: Decodable {
            let title: String
            let formula: String?
            let explanation: String
            let exampleFromText: String
            let pitfallTip: String?
        }
        struct QuizDTO: Decodable {
            let prompt: String
            let options: [String]
            let correctIndex: Int
            let explanation: String
            let evidenceQuote: String?
        }

        let title: String
        let englishSubtitle: String?
        let summary: String?
        let paragraphs: [ParagraphDTO]
        let keywords: [KeywordDTO]
        let grammarPoints: [GrammarDTO]
        let quiz: [QuizDTO]
    }

    private func generateValidatedPackWithAI(
        kind: NewsStoryContentKind,
        languageId: String,
        level: CEFRLevel,
        topicTag: String,
        sourceText: String?,
        sourceName: String?,
        sourceURL: String?,
        publishedAtISO: String?,
        config: AIProviderConfig,
        temperature: Double
    ) async throws -> NewsStoryArticle {
        var groundedConfig = config
        groundedConfig.temperature = temperature

        let lang = LearningLanguage.from(languageId)
        let profile = CEFRDifficultyProfile.profile(for: level)
        let modelLabel = "\(config.provider.label) · \(config.model)"

        let groundingRules: String
        let userTask: String
        if let sourceText {
            groundingRules = """
            STRICT ANTI-HALLUCINATION GROUNDING RULES:
            - Adapt ONLY the facts explicitly stated in the SOURCE ARTICLE below into natural \(lang.name) at CEFR \(level.rawValue).
            - Cover all main points from the full SOURCE ARTICLE across 3–5 well-structured paragraphs so the learner gets the full story (not just a 1-sentence teaser).
            - NEVER invent new statistics, numbers, years, percentages, people, quotes, locations, or events not present in the SOURCE ARTICLE.
            - If the source excerpt is brief, keep the adapted article concise (2–3 crisp paragraphs) rather than fabricating extra facts.
            """
            userTask = """
            Adapt this real source article for a CEFR \(level.rawValue) \(lang.name) learner and return the JSON study pack:

            SOURCE (\(sourceName ?? "Article")):
            \(sourceText)
            """
        } else {
            groundingRules = """
            STRICT QUALITY & ANTI-HALLUCINATION RULES:
            - Write an original, coherent, everyday fictional short story in 100% pure \(lang.name) strictly calibrated to CEFR \(level.rawValue).
            - Do NOT pretend to report real-world breaking news, real politicians, or fake statistics.
            """
            userTask = """
            Write a fresh 3-paragraph CEFR \(level.rawValue) \(lang.name) short story on the topic "\(topicTag)" and return the JSON study pack.
            """
        }

        let japaneseRule = languageId == "japanese"
            ? "- Write ALL targetText strictly in natural Japanese script (kanji/hiragana/katakana, NEVER romaji), and put hiragana reading in keyword `reading`."
            : "- Put German noun gender articles (`der/die/das`) or base verbs in keyword `reading` when helpful."

        let systemPrompt = """
        You are a precision \(lang.name) CEFR \(level.rawValue) language editor and linguist.
        \(groundingRules)
        \(profile.promptRulesBlock)
        \(japaneseRule)
        - Every keyword `term` MUST appear verbatim (or inflected) inside `paragraphs[].targetText`.
        - Every grammar point `exampleFromText` MUST be copied verbatim from `paragraphs[].targetText`.
        - CRITICAL QUIZ LANGUAGE RULE: Write EVERY quiz `prompt`, all 4 `options`, and `explanation` strictly in \(lang.name) at CEFR \(level.rawValue) (NEVER in English when teaching \(lang.name)!), answerable strictly from `paragraphs[].targetText` with a verbatim `evidenceQuote`.
        - Return ONLY valid raw JSON (no markdown fences, no commentary) with this exact structure:
        {
          "title": "Target-language headline/title",
          "englishSubtitle": "Concise English subtitle",
          "summary": "1-sentence English overview",
          "paragraphs": [
            {"targetText": "Pure \(lang.name) paragraph...", "englishTranslation": "Accurate English translation..."}
          ],
          "keywords": [
            {"term": "exact word from text", "reading": "article/base form or kana", "partOfSpeech": "Noun|Verb|Adjective|Phrase", "meaning": "concise English meaning", "exampleInContext": "verbatim sentence from paragraphs"}
          ],
          "grammarPoints": [
            {"title": "Grammar rule name", "formula": "concise pattern formula", "explanation": "1-2 sentence practical explanation", "exampleFromText": "verbatim sentence from paragraphs", "pitfallTip": "common learner trap to avoid"}
          ],
          "quiz": [
            {"prompt": "Clear \(lang.name) comprehension question at CEFR \(level.rawValue)", "options": ["\(lang.name) option 1", "\(lang.name) option 2", "\(lang.name) option 3", "\(lang.name) option 4"], "correctIndex": 0, "explanation": "Brief \(lang.name) reason", "evidenceQuote": "verbatim sentence from paragraphs"}
          ]
        }
        Generate 3–5 paragraphs (covering the full story without truncating), 6–8 keywords, 2–3 grammarPoints, and 3–4 quiz questions.
        """

        var lastError: Error = NewsStoriesServiceError.generationFailed("AI did not return a valid study pack.")
        var correctionFeedback = ""

        for attempt in 0..<2 {
            let promptText = correctionFeedback.isEmpty
                ? userTask
                : "\(userTask)\n\nCORRECTION REQUIRED FROM PREVIOUS ATTEMPT: \(correctionFeedback)"

            do {
                let rawReply = try await aiClient.chat(
                    config: groundedConfig,
                    messages: [
                        AIChatMessage(role: "system", content: systemPrompt),
                        AIChatMessage(role: "user", content: promptText)
                    ]
                )
                let dto = try decodePackDTO(from: rawReply)
                let candidate = NewsStoryArticle(
                    id: "\(kind.rawValue)-\(languageId)-\(level.rawValue.lowercased())-\(UUID().uuidString.prefix(8))",
                    languageId: languageId,
                    cefrLevel: level,
                    kind: kind,
                    topicTag: topicTag,
                    title: dto.title,
                    englishSubtitle: dto.englishSubtitle ?? "",
                    summary: dto.summary ?? "",
                    paragraphs: dto.paragraphs.enumerated().map { idx, p in
                        NewsStoryParagraph(id: "p-\(idx)", targetText: p.targetText, englishTranslation: p.englishTranslation)
                    },
                    keywords: dto.keywords.enumerated().map { idx, k in
                        NewsStoryKeyword(
                            id: "k-\(idx)",
                            term: k.term,
                            reading: k.reading,
                            partOfSpeech: k.partOfSpeech ?? "Expression",
                            meaning: k.meaning,
                            cefrLevel: level,
                            exampleInContext: k.exampleInContext ?? ""
                        )
                    },
                    grammarPoints: dto.grammarPoints.enumerated().map { idx, g in
                        NewsStoryGrammarPoint(
                            id: "g-\(idx)",
                            title: g.title,
                            formula: g.formula ?? "",
                            explanation: g.explanation,
                            exampleFromText: g.exampleFromText,
                            pitfallTip: g.pitfallTip ?? ""
                        )
                    },
                    quiz: dto.quiz.enumerated().map { idx, q in
                        NewsStoryQuizQuestion(
                            id: "q-\(idx)",
                            prompt: q.prompt,
                            options: q.options,
                            correctIndex: q.correctIndex,
                            explanation: q.explanation,
                            evidenceQuote: q.evidenceQuote ?? ""
                        )
                    },
                    sourceName: sourceName,
                    sourceURL: sourceURL,
                    publishedAtISO: publishedAtISO,
                    originalSourceExcerpt: sourceText,
                    modelLabel: modelLabel
                )

                let outcome = NewsStoryValidator.validateAndRepair(candidate, sourceTextForGrounding: sourceText)
                let hasNumberDrift = !(outcome.article.groundingReport?.ungroundedNumbersFlagged.isEmpty ?? true)
                let hasEnoughQuiz = outcome.article.quiz.count >= 3

                if outcome.passedHardGate && ((!hasNumberDrift && hasEnoughQuiz) || attempt == 1) {
                    return Self.ensureMinimumQuizQuestions(for: outcome.article, minimum: 3)
                }

                var reasons = outcome.failureReasons
                if hasNumberDrift, let nums = outcome.article.groundingReport?.ungroundedNumbersFlagged {
                    reasons.append("Remove numbers not present in the source article: \(nums.joined(separator: ", ")).")
                }
                if outcome.article.keywords.isEmpty {
                    reasons.append("Ensure all keywords appear verbatim in paragraphs[].targetText.")
                }
                if outcome.article.quiz.count < 3 {
                    reasons.append("Include at least 3 to 4 distinct 4-option comprehension questions written strictly in \(lang.name) (you only returned \(outcome.article.quiz.count)).")
                }
                correctionFeedback = reasons.joined(separator: " ")
                lastError = NewsStoriesServiceError.generationFailed(correctionFeedback)
            } catch {
                lastError = error
                correctionFeedback = "Return strictly valid raw JSON matching the required keys without markdown fences."
            }
        }

        throw lastError
    }

    private func decodePackDTO(from raw: String) throws -> RawAIStudyPackDTO {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            cleaned = cleaned
                .replacingOccurrences(of: #"^```(?:json)?\s*"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"\s*```$"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}") {
            cleaned = String(cleaned[start...end])
        }
        guard let data = cleaned.data(using: .utf8) else {
            throw NewsStoriesServiceError.generationFailed("Could not read UTF-8 JSON from AI response.")
        }
        return try JSONDecoder().decode(RawAIStudyPackDTO.self, from: data)
    }

    // MARK: - Zero-AI Deterministic Grounded Reader Fallback & Multi-Question Quiz Synthesizer

    /// Guarantees every News & Stories pack has at least `minimum` (typically 3–4) grounded,
    /// target-language quiz questions by synthesizing context-cloze items directly from real paragraphs.
    public static func ensureMinimumQuizQuestions(
        for article: NewsStoryArticle,
        minimum: Int = 3
    ) -> NewsStoryArticle {
        guard article.quiz.count < minimum else { return article }
        let targetCount = max(minimum, 4)
        let needed = targetCount - article.quiz.count
        let existingPrompts = Set(article.quiz.map { $0.prompt.lowercased() })
        let synthesized = buildGroundedContextQuizQuestions(
            title: article.title,
            paragraphs: article.paragraphs.map(\.targetText),
            sourceName: article.sourceName,
            languageId: article.languageId,
            targetCount: targetCount
        ).filter { !existingPrompts.contains($0.prompt.lowercased()) }

        let combined = article.quiz + Array(synthesized.prefix(needed))
        guard combined.count > article.quiz.count else { return article }

        return NewsStoryArticle(
            id: article.id,
            languageId: article.languageId,
            cefrLevel: article.cefrLevel,
            kind: article.kind,
            topicTag: article.topicTag,
            title: article.title,
            englishSubtitle: article.englishSubtitle,
            summary: article.summary,
            paragraphs: article.paragraphs,
            keywords: article.keywords,
            grammarPoints: article.grammarPoints,
            quiz: combined,
            estimatedReadMinutes: article.estimatedReadMinutes,
            sourceName: article.sourceName,
            sourceURL: article.sourceURL,
            publishedAtISO: article.publishedAtISO,
            originalSourceExcerpt: article.originalSourceExcerpt,
            createdAtISO: article.createdAtISO,
            modelLabel: article.modelLabel,
            groundingReport: article.groundingReport
        )
    }

    private static let quizStopWordsByLang: [String: Set<String>] = [
        "german": [
            "nicht", "immer", "wieder", "einem", "einer", "einen", "eines", "durch", "unter",
            "gegen", "diese", "dieser", "dieses", "diesem", "diesen", "haben", "werden", "wurde",
            "wurden", "können", "müssen", "sollen", "hatte", "hatten", "damit", "jedoch", "allerdings",
            "sondern", "bereits", "zwischen", "während", "selbst", "etwas", "viele", "mehrere",
            "heute", "gestern", "morgen", "waren", "seien", "würde", "würden", "ihrer", "ihren",
            "seine", "seiner", "seinen", "unser", "unsere", "dabei", "davon", "dafür", "darauf"
        ],
        "french": [
            "cette", "comme", "après", "avant", "entre", "depuis", "pendant", "selon", "autres",
            "encore", "aussi", "alors", "toujours", "jamais", "avoir", "étaient", "serait", "notre",
            "leurs", "elles", "chaque", "toute", "toutes", "plusieurs", "ainsi", "donc"
        ],
        "english": [
            "their", "there", "these", "those", "which", "where", "while", "about", "after",
            "before", "under", "between", "through", "could", "would", "should", "being", "having",
            "other", "every", "never", "always", "because", "although", "however", "during"
        ]
    ]

    private static let fallbackDistractorsByLang: [String: (capitalized: [String], lowercase: [String])] = [
        "german": (
            capitalized: ["Entscheidung", "Veränderung", "Entwicklung", "Regierung", "Gesellschaft", "Wirtschaft", "Verkehr", "Bildung"],
            lowercase: ["geplant", "verhindert", "beschlossen", "verändert", "gestiegen", "kritisiert", "erwartet", "gefordert"]
        ),
        "french": (
            capitalized: ["Décision", "Évolution", "Société", "Économie", "Gouvernement", "Transport"],
            lowercase: ["nouvelle", "importante", "prévue", "proposée", "difficile", "rapide", "durable", "locale"]
        ),
        "japanese": (
            capitalized: ["発表", "計画", "影響", "対策", "変化", "調査", "地域", "課題"],
            lowercase: ["発表", "計画", "影響", "対策", "変化", "調査", "地域", "課題"]
        ),
        "english": (
            capitalized: ["Agreement", "Policy", "Report", "Committee", "Proposal", "Economy"],
            lowercase: ["expected", "planned", "reported", "proposed", "reduced", "expanded", "delayed", "approved"]
        )
    ]

    /// Builds up to `targetCount` 100%-grounded, target-language context-cloze quiz questions directly
    /// from the real article paragraphs (plus a publisher check only if needed to reach `targetCount`).
    public static func buildGroundedContextQuizQuestions(
        title: String,
        paragraphs: [String],
        sourceName: String?,
        languageId: String,
        targetCount: Int = 4
    ) -> [NewsStoryQuizQuestion] {
        let lang = LearningLanguage.normalize(languageId)
        let stopWords = quizStopWordsByLang[lang] ?? []
        let minWordLen = (lang == "japanese") ? 2 : 5

        // Extract clean sentences tagged with their paragraph index so we spread questions across the article
        var sentences: [(paraIndex: Int, text: String)] = []
        for (pIdx, para) in paragraphs.enumerated() {
            var current = ""
            for ch in para {
                current.append(ch)
                if ".!?。！？".contains(ch) {
                    let s = current.trimmingCharacters(in: .whitespacesAndNewlines)
                    let minLen = (lang == "japanese") ? 14 : 28
                    if s.count >= minLen && s.count <= 240 {
                        sentences.append((pIdx, s))
                    }
                    current = ""
                }
            }
            let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
            let minLen = (lang == "japanese") ? 14 : 28
            if tail.count >= minLen && tail.count <= 240 {
                sentences.append((pIdx, tail))
            }
        }
        if sentences.isEmpty {
            let fallbackText = paragraphs.first ?? title
            if !fallbackText.isEmpty {
                sentences.append((0, String(fallbackText.prefix(220))))
            }
        }

        // Gather verified content words across the whole article for authentic, same-register distractors
        var articleWords: [String] = []
        var seenWordKeys = Set<String>()
        for (_, sent) in sentences {
            for rawTok in PlayTextTokenizer.tokenize(sent, languageId: lang) {
                let cleaned = rawTok.trimmingCharacters(in: .punctuationCharacters.union(.whitespacesAndNewlines))
                guard cleaned.count >= minWordLen,
                      cleaned.unicodeScalars.allSatisfy({ CharacterSet.letters.contains($0) || $0 == "-" }),
                      !stopWords.contains(cleaned.lowercased()) else {
                    continue
                }
                if seenWordKeys.insert(cleaned.lowercased()).inserted {
                    articleWords.append(cleaned)
                }
            }
        }

        var questions: [NewsStoryQuizQuestion] = []
        var usedSentences = Set<String>()
        var usedAnswers = Set<String>()
        var usedParagraphs = Set<Int>()

        // Prefer 1 question per distinct paragraph first, then allow second sentence from longer paragraphs
        let orderedPasses = [true, false]
        for distinctParaOnly in orderedPasses {
            for (pIdx, sentence) in sentences {
                guard questions.count < targetCount else { break }
                if distinctParaOnly && usedParagraphs.contains(pIdx) { continue }
                guard !usedSentences.contains(sentence) else { continue }

                let candidates = PlayTextTokenizer.tokenize(sentence, languageId: lang)
                    .map { $0.trimmingCharacters(in: .punctuationCharacters.union(.whitespacesAndNewlines)) }
                    .filter { tok in
                        tok.count >= minWordLen
                        && tok.unicodeScalars.allSatisfy({ CharacterSet.letters.contains($0) || $0 == "-" })
                        && !stopWords.contains(tok.lowercased())
                        && !usedAnswers.contains(tok.lowercased())
                    }
                    .sorted { $0.count > $1.count }

                guard let targetWord = candidates.first,
                      let blanked = replaceFirstWholeWord(targetWord, in: sentence, with: "_____", languageId: lang),
                      blanked != sentence else {
                    continue
                }

                let isCapitalized = targetWord.first?.isUppercase == true
                let sameCaseArticleDistractors = articleWords.filter { w in
                    w.lowercased() != targetWord.lowercased()
                    && !sentence.lowercased().contains(w.lowercased())
                    && (lang == "japanese" || (w.first?.isUppercase == true) == isCapitalized)
                }
                let fallbackBank = fallbackDistractorsByLang[lang] ?? fallbackDistractorsByLang["english"]!
                let sameCaseFallbacks = (isCapitalized ? fallbackBank.capitalized : fallbackBank.lowercase)
                    .filter { $0.lowercased() != targetWord.lowercased() && !sentence.lowercased().contains($0.lowercased()) }

                var distractors: [String] = []
                var seenOpt = Set<String>([targetWord.lowercased()])
                for poolWord in sameCaseArticleDistractors + sameCaseFallbacks {
                    guard distractors.count < 3 else { break }
                    if seenOpt.insert(poolWord.lowercased()).inserted {
                        distractors.append(poolWord)
                    }
                }
                guard distractors.count == 3 else { continue }

                // Deterministically place the correct answer across indices 0...3
                var options = distractors
                let insertIdx = abs(sentence.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }) % 4
                options.insert(targetWord, at: insertIdx)

                let prompt: String
                let explanation: String
                switch lang {
                case "german":
                    prompt = "„\(blanked)“ — Welches Wort passt laut Artikel genau in diese Lücke?"
                    explanation = "Im Artikel steht an dieser Stelle genau das Wort „\(targetWord)“."
                case "french":
                    prompt = "« \(blanked) » — Quel mot convient exactement selon l'article ?"
                    explanation = "Dans l'article, le mot exact employé ici est « \(targetWord) »."
                case "japanese":
                    prompt = "「\(blanked)」— 記事の本文に合う言葉はどれですか。"
                    explanation = "記事の本文では「\(targetWord)」が使われています。"
                default:
                    prompt = "\"\(blanked)\" — Which word fits this blank according to the article?"
                    explanation = "The article uses \"\(targetWord)\" in this sentence."
                }

                questions.append(
                    NewsStoryQuizQuestion(
                        id: "ctx-q-\(questions.count)-\(abs(targetWord.hashValue) % 10000)",
                        prompt: prompt,
                        options: options,
                        correctIndex: insertIdx,
                        explanation: explanation,
                        evidenceQuote: sentence
                    )
                )
                usedSentences.insert(sentence)
                usedAnswers.insert(targetWord.lowercased())
                usedParagraphs.insert(pIdx)
            }
        }

        // If the source was a very short 1-sentence teaser (< targetCount cloze questions), add a source attribution question
        if questions.count < targetCount, let publisher = sourceName, !publisher.isEmpty {
            let sourceQuestion: NewsStoryQuizQuestion
            switch lang {
            case "german":
                sourceQuestion = NewsStoryQuizQuestion(
                    id: "direct-source-q",
                    prompt: "Von welcher Nachrichtenquelle stammt dieser Artikel?",
                    options: ["Ein ungeprüfter Beitrag", publisher, "Ein fiktiver Beispieltext", "Ein Offline-Lehrbuch"],
                    correctIndex: 1,
                    explanation: "Dieser Artikel wurde direkt von \(publisher) geladen.",
                    evidenceQuote: title
                )
            case "french":
                sourceQuestion = NewsStoryQuizQuestion(
                    id: "direct-source-q",
                    prompt: "De quel média provient cet article ?",
                    options: ["Une publication non vérifiée", publisher, "Un texte fictif de démonstration", "Un manuel hors ligne"],
                    correctIndex: 1,
                    explanation: "Cet article provient directement de \(publisher).",
                    evidenceQuote: title
                )
            case "japanese":
                sourceQuestion = NewsStoryQuizQuestion(
                    id: "direct-source-q",
                    prompt: "この記事はどのニュースメディアから配信されましたか。",
                    options: ["未確認の投稿", publisher, "架空のデモ記事", "オフライン教材"],
                    correctIndex: 1,
                    explanation: "この記事は\(publisher)から直接取得されました。",
                    evidenceQuote: title
                )
            default:
                sourceQuestion = NewsStoryQuizQuestion(
                    id: "direct-source-q",
                    prompt: "Which publisher originally reported this article?",
                    options: ["Unverified Social Post", publisher, "Fictional Demo Feed", "Offline Textbook"],
                    correctIndex: 1,
                    explanation: "This article was fetched directly from \(publisher).",
                    evidenceQuote: title
                )
            }
            questions.append(sourceQuestion)
        }

        return questions
    }

    private static func replaceFirstWholeWord(
        _ word: String,
        in sentence: String,
        with replacement: String,
        languageId: String
    ) -> String? {
        if languageId == "japanese" {
            guard let range = sentence.range(of: word) else { return nil }
            var copy = sentence
            copy.replaceSubrange(range, with: replacement)
            return copy
        }
        let escaped = NSRegularExpression.escapedPattern(for: word)
        guard let rx = try? NSRegularExpression(pattern: "(?<!\\p{L})\(escaped)(?!\\p{L})"),
              let match = rx.firstMatch(in: sentence, range: NSRange(location: 0, length: (sentence as NSString).length)) else {
            return nil
        }
        let mutable = NSMutableString(string: sentence)
        mutable.replaceCharacters(in: match.range, with: replacement)
        return String(mutable)
    }

    public func buildDirectGroundedNewsPack(
        from headline: NewsHeadlineItem,
        fullParagraphs: [String] = [],
        fetchedFullArticle: Bool = false,
        targetLevel: CEFRLevel,
        aiFallbackReason: String? = nil
    ) -> NewsStoryArticle {
        let lang = LearningLanguage.normalize(headline.languageId)
        let fallbackBody = headline.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawParas = fullParagraphs.isEmpty
            ? [fallbackBody.isEmpty ? headline.title : fallbackBody]
            : fullParagraphs

        let paragraphs: [NewsStoryParagraph] = rawParas.enumerated().map { idx, para in
            NewsStoryParagraph(
                id: "direct-p\(idx)",
                targetText: para,
                englishTranslation: "Connect an AI provider (CPU icon in toolbar) to generate line-by-line English translations and CEFR \(targetLevel.rawValue) adaptation."
            )
        }

        // Extract distinctive target-language tokens verbatim across the full article, anchored to their exact paragraph
        let fullJoined = ([headline.title] + rawParas).joined(separator: "\n")
        let tokens = PlayTextTokenizer.tokenize(fullJoined, languageId: lang)
            .map { $0.trimmingCharacters(in: .punctuationCharacters.union(.whitespacesAndNewlines)) }
            .filter { token in
                lang == "japanese" ? token.count >= 2 : token.count >= 6
            }

        var seen = Set<String>()
        let uniqueTokens = tokens.filter { seen.insert($0.lowercased()).inserted }
        let keywords: [NewsStoryKeyword] = uniqueTokens.prefix(8).enumerated().map { idx, term in
            let contextSentence = rawParas.first { NewsStoryValidator.termAppearsInText(term, text: $0, languageId: lang) }
                ?? rawParas.first
                ?? headline.title
            return NewsStoryKeyword(
                id: "direct-k-\(idx)",
                term: term,
                partOfSpeech: "Key Term",
                meaning: "Connect AI for instant gloss or tap to hear native pronunciation",
                cefrLevel: targetLevel,
                exampleInContext: contextSentence
            )
        }

        let grammar = [
            NewsStoryGrammarPoint(
                id: "direct-g-0",
                title: "Authentic \(LearningLanguage.from(lang).name) News Register",
                formula: "Verbatim \(headline.sourceName) Article (\(paragraphs.count) \(paragraphs.count == 1 ? "paragraph" : "paragraphs"))",
                explanation: "This article is shown verbatim from \(headline.sourceName) with zero AI rewriting. Notice how native journalism presents the lead facts in paragraph 1 before unpacking context and quotes.",
                exampleFromText: rawParas.first ?? headline.title,
                pitfallTip: "Tap 0.75× slow audio first to shadow natural news cadence, then connect AI to adapt to \(targetLevel.rawValue)."
            )
        ]

        let quiz = Self.buildGroundedContextQuizQuestions(
            title: headline.title,
            paragraphs: rawParas,
            sourceName: headline.sourceName,
            languageId: lang,
            targetCount: 4
        )

        var notes: [String] = []
        if let aiFallbackReason, !aiFallbackReason.isEmpty {
            notes.append("AI adaptation fell back to the full verbatim article (\(aiFallbackReason)).")
        }
        notes.append(
            fetchedFullArticle
                ? "Loaded full article directly from \(headline.sourceName) (\(paragraphs.count) paragraphs, \(fullJoined.count) chars · zero AI rewriting)."
                : "Loaded RSS teaser from \(headline.sourceName) (publisher article page was unavailable)."
        )

        let report = NewsStoryGroundingReport(
            isSourceGrounded: true,
            verifiedKeywordCount: keywords.count,
            totalKeywordCount: keywords.count,
            verifiedGrammarExamples: 1,
            totalGrammarPoints: 1,
            ungroundedNumbersFlagged: [],
            notes: notes
        )

        let readMinutes = max(1, (fullJoined.count / 850) + 1)
        return NewsStoryArticle(
            id: "direct-\(abs(headline.id.hashValue))-\(targetLevel.rawValue.lowercased())",
            languageId: lang,
            cefrLevel: targetLevel,
            kind: .liveNews,
            topicTag: "Live News · \(headline.sourceName)",
            title: headline.title,
            englishSubtitle: fetchedFullArticle
                ? "Full Verbatim \(headline.sourceName) Article (\(paragraphs.count) paragraphs) · Connect AI for \(targetLevel.rawValue) Adaptation"
                : "Verbatim \(headline.sourceName) Dispatch · Connect AI for \(targetLevel.rawValue) Adaptation",
            summary: headline.summary,
            paragraphs: paragraphs,
            keywords: keywords,
            grammarPoints: grammar,
            quiz: quiz,
            estimatedReadMinutes: readMinutes,
            sourceName: headline.sourceName,
            sourceURL: headline.linkURL,
            publishedAtISO: headline.publishedAtISO,
            originalSourceExcerpt: fullJoined,
            modelLabel: "Verbatim RSS Feed",
            groundingReport: report
        )
    }
}
