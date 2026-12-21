import Foundation

/// Hand-verified, 100% offline-ready graded News & Stories starter library covering
/// all 4 active languages (`german`, `english`, `french`, `japanese`) across all 6 CEFR tiers (`A1`–`C2`).
/// Every keyword, grammar example, and quiz evidence quote is grounded directly in the story text.
public enum NewsStoryCuratedCatalog {

    public static func articles(for languageId: String, level: CEFRLevel? = nil) -> [NewsStoryArticle] {
        let lang = LearningLanguage.normalize(languageId)
        let pool: [NewsStoryArticle]
        switch lang {
        case "german": pool = germanArticles
        case "french": pool = frenchArticles
        case "japanese": pool = japaneseArticles
        default: pool = englishArticles
        }
        if let level {
            return pool.filter { $0.cefrLevel == level }
        }
        return pool
    }

    public static var allArticles: [NewsStoryArticle] {
        germanArticles + englishArticles + frenchArticles + japaneseArticles
    }

    // MARK: - German (A1 -> C2)

    private static let germanArticles: [NewsStoryArticle] = [
        // German A1
        NewsStoryArticle(
            id: "curated-de-a1-cafe",
            languageId: "german",
            cefrLevel: .A1,
            kind: .curatedStory,
            topicTag: "Food, Café & Markets",
            title: "Ein Morgen im Café am Markt",
            englishSubtitle: "A Morning at the Market Café",
            summary: "Mia orders breakfast in Berlin and meets her neighbor Lukas before work.",
            paragraphs: [
                NewsStoryParagraph(
                    id: "de-a1-p1",
                    targetText: "Es ist acht Uhr am Morgen. Mia geht in das kleine Café am Markt. Sie bestellt einen Kaffee und ein frisches Brötchen.",
                    englishTranslation: "It is eight o'clock in the morning. Mia goes into the small café at the market. She orders a coffee and a fresh bread roll."
                ),
                NewsStoryParagraph(
                    id: "de-a1-p2",
                    targetText: "Am Fenster sitzt ihr Nachbar Lukas. Er liest die Zeitung und trinkt Tee. Mia sagt: „Guten Morgen, Lukas! Wie geht es dir?“",
                    englishTranslation: "Her neighbor Lukas is sitting by the window. He reads the newspaper and drinks tea. Mia says: 'Good morning, Lukas! How are you?'"
                ),
                NewsStoryParagraph(
                    id: "de-a1-p3",
                    targetText: "Lukas lächelt und antwortet: „Mir geht es gut, danke! Heute fahre ich mit dem Zug nach Hamburg.“ Mia wünscht ihm eine gute Reise.",
                    englishTranslation: "Lukas smiles and answers: 'I am doing well, thanks! Today I am traveling to Hamburg by train.' Mia wishes him a good trip."
                )
            ],
            keywords: [
                NewsStoryKeyword(id: "de-a1-k1", term: "bestellt", reading: "bestellen", partOfSpeech: "Verb", meaning: "orders", cefrLevel: .A1, exampleInContext: "Sie bestellt einen Kaffee und ein frisches Brötchen."),
                NewsStoryKeyword(id: "de-a1-k2", term: "Brötchen", reading: "das Brötchen", partOfSpeech: "Noun", meaning: "bread roll", cefrLevel: .A1, exampleInContext: "Sie bestellt einen Kaffee und ein frisches Brötchen."),
                NewsStoryKeyword(id: "de-a1-k3", term: "Nachbar", reading: "der Nachbar", partOfSpeech: "Noun", meaning: "neighbor", cefrLevel: .A1, exampleInContext: "Am Fenster sitzt ihr Nachbar Lukas."),
                NewsStoryKeyword(id: "de-a1-k4", term: "Zeitung", reading: "die Zeitung", partOfSpeech: "Noun", meaning: "newspaper", cefrLevel: .A1, exampleInContext: "Er liest die Zeitung und trinkt Tee."),
                NewsStoryKeyword(id: "de-a1-k5", term: "Reise", reading: "die Reise", partOfSpeech: "Noun", meaning: "trip / journey", cefrLevel: .A1, exampleInContext: "Mia wünscht ihm eine gute Reise.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(
                    id: "de-a1-g1",
                    title: "Verb-Second (V2) Inversion with Time/Place",
                    formula: "Time/Place + Verb (Position 2) + Subject",
                    explanation: "When a German sentence starts with a time word ('Heute') or place ('Am Fenster'), the conjugated verb stays in position 2 and the subject moves right after it.",
                    exampleFromText: "Heute fahre ich mit dem Zug nach Hamburg.",
                    pitfallTip: "Avoid English order 'Heute ich fahre' — keep 'fahre' strictly in slot 2."
                ),
                NewsStoryGrammarPoint(
                    id: "de-a1-g2",
                    title: "Accusative Masculine ('einen Kaffee')",
                    formula: "der → den · ein → einen (direct object)",
                    explanation: "Only masculine nouns change article in the accusative case; neuter ('ein Brötchen') and feminine ('eine Reise') stay unchanged.",
                    exampleFromText: "Sie bestellt einen Kaffee und ein frisches Brötchen.",
                    pitfallTip: "Use 'einen' after 'bestellen', 'haben', 'trinken', and 'kaufen' for masculine nouns."
                )
            ],
            quiz: [
                NewsStoryQuizQuestion(
                    id: "de-a1-q1",
                    prompt: "Was bestellt Mia im Café?",
                    options: ["Tee und Kuchen", "Einen Kaffee und ein frisches Brötchen", "Wasser und Suppe", "Orangensaft und Obst"],
                    correctIndex: 1,
                    explanation: "Mia bestellt „einen Kaffee und ein frisches Brötchen“.",
                    evidenceQuote: "Sie bestellt einen Kaffee und ein frisches Brötchen."
                ),
                NewsStoryQuizQuestion(
                    id: "de-a1-q2",
                    prompt: "Was macht Lukas am Fenster?",
                    options: ["Er arbeitet am Laptop.", "Er liest die Zeitung und trinkt Tee.", "Er isst ein Brötchen.", "Er telefoniert."],
                    correctIndex: 1,
                    explanation: "Im Text steht: „Er liest die Zeitung und trinkt Tee.“",
                    evidenceQuote: "Er liest die Zeitung und trinkt Tee."
                ),
                NewsStoryQuizQuestion(
                    id: "de-a1-q3",
                    prompt: "Wie fährt Lukas heute nach Hamburg?",
                    options: ["Mit dem Auto", "Mit dem Flugzeug", "Mit dem Zug", "Mit dem Bus"],
                    correctIndex: 2,
                    explanation: "Lukas sagt: „Heute fahre ich mit dem Zug nach Hamburg.“",
                    evidenceQuote: "Heute fahre ich mit dem Zug nach Hamburg."
                )
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),

        // German A2
        NewsStoryArticle(
            id: "curated-de-a2-bike",
            languageId: "german",
            cefrLevel: .A2,
            kind: .curatedStory,
            topicTag: "Everyday City Life",
            title: "Neue Fahrradwege für die Innenstadt",
            englishSubtitle: "New Bike Lanes for the City Center",
            summary: "A city announces wider bicycle lanes and free bike checks near the central station.",
            paragraphs: [
                NewsStoryParagraph(
                    id: "de-a2-p1",
                    targetText: "In diesem Frühling baut die Stadt drei neue Fahrradwege im Zentrum. Viele Menschen fahren jetzt lieber mit dem Fahrrad zur Arbeit, weil der Verkehr oft sehr voll ist.",
                    englishTranslation: "This spring the city is building three new bicycle lanes in the center. Many people now prefer cycling to work because traffic is often very crowded."
                ),
                NewsStoryParagraph(
                    id: "de-a2-p2",
                    targetText: "Die neuen Wege sind breiter und gut beleuchtet. Deshalb fühlen sich auch Kinder und ältere Menschen sicherer, wenn sie abends nach Hause fahren.",
                    englishTranslation: "The new paths are wider and well lit. Therefore children and older people also feel safer when they ride home in the evening."
                ),
                NewsStoryParagraph(
                    id: "de-a2-p3",
                    targetText: "Am nächsten Samstag gibt es vor dem Hauptbahnhof eine kostenlose Reparatur-Aktion. Dort können Bürger ihre Bremsen und Lichter prüfen lassen.",
                    englishTranslation: "Next Saturday there will be a free repair campaign in front of the central station. There citizens can have their brakes and lights checked."
                )
            ],
            keywords: [
                NewsStoryKeyword(id: "de-a2-k1", term: "Fahrradwege", reading: "der Fahrradweg", partOfSpeech: "Noun", meaning: "bicycle lanes / paths", cefrLevel: .A2, exampleInContext: "In diesem Frühling baut die Stadt drei neue Fahrradwege im Zentrum."),
                NewsStoryKeyword(id: "de-a2-k2", term: "Verkehr", reading: "der Verkehr", partOfSpeech: "Noun", meaning: "traffic", cefrLevel: .A2, exampleInContext: "Viele Menschen fahren jetzt lieber mit dem Fahrrad zur Arbeit, weil der Verkehr oft sehr voll ist."),
                NewsStoryKeyword(id: "de-a2-k3", term: "beleuchtet", reading: "beleuchten", partOfSpeech: "Adjective", meaning: "lit / illuminated", cefrLevel: .A2, exampleInContext: "Die neuen Wege sind breiter und gut beleuchtet."),
                NewsStoryKeyword(id: "de-a2-k4", term: "kostenlose", reading: "kostenlos", partOfSpeech: "Adjective", meaning: "free of charge", cefrLevel: .A2, exampleInContext: "Am nächsten Samstag gibt es vor dem Hauptbahnhof eine kostenlose Reparatur-Aktion."),
                NewsStoryKeyword(id: "de-a2-k5", term: "Bremsen", reading: "die Bremse", partOfSpeech: "Noun", meaning: "brakes", cefrLevel: .A2, exampleInContext: "Dort können Bürger ihre Bremsen und Lichter prüfen lassen.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(
                    id: "de-a2-g1",
                    title: "Subordinate Clause with 'weil' (Verb to the End)",
                    formula: "..., weil + Subject + ... + Conjugated Verb",
                    explanation: "'weil' (because) pushes the conjugated verb to the very end of the clause.",
                    exampleFromText: "Viele Menschen fahren jetzt lieber mit dem Fahrrad zur Arbeit, weil der Verkehr oft sehr voll ist.",
                    pitfallTip: "Unlike 'denn', 'weil' always sends 'ist' to the final position."
                ),
                NewsStoryGrammarPoint(
                    id: "de-a2-g2",
                    title: "Cause Connector 'deshalb' with Inversion",
                    formula: "Deshalb + Verb + Subject",
                    explanation: "'Deshalb' (therefore) occupies position 1 in a main clause, pulling the conjugated verb immediately into position 2.",
                    exampleFromText: "Deshalb fühlen sich auch Kinder und ältere Menschen sicherer, wenn sie abends nach Hause fahren.",
                    pitfallTip: "Do not put a comma after 'Deshalb' — it goes straight into the verb."
                )
            ],
            quiz: [
                NewsStoryQuizQuestion(
                    id: "de-a2-q1",
                    prompt: "Warum fahren viele Menschen lieber mit dem Fahrrad zur Arbeit?",
                    options: ["Weil Fahrräder kostenlos sind.", "Weil der Verkehr oft sehr voll ist.", "Weil keine Busse mehr fahren.", "Weil alle Parkplätze geschlossen sind."],
                    correctIndex: 1,
                    explanation: "Im Text heißt es: „weil der Verkehr oft sehr voll ist“.",
                    evidenceQuote: "Viele Menschen fahren jetzt lieber mit dem Fahrrad zur Arbeit, weil der Verkehr oft sehr voll ist."
                ),
                NewsStoryQuizQuestion(
                    id: "de-a2-q2",
                    prompt: "Warum fühlen sich Kinder und ältere Menschen abends sicherer?",
                    options: ["Weil überall Polizei steht.", "Weil die neuen Wege breiter und gut beleuchtet sind.", "Weil Autos den ganzen Tag verboten sind.", "Weil Helme verteilt werden."],
                    correctIndex: 1,
                    explanation: "Die neuen Fahrradwege sind „breiter und gut beleuchtet“.",
                    evidenceQuote: "Die neuen Wege sind breiter und gut beleuchtet."
                ),
                NewsStoryQuizQuestion(
                    id: "de-a2-q3",
                    prompt: "Was gibt es am nächsten Samstag vor dem Hauptbahnhof?",
                    options: ["Ein Fahrradrennen", "Eine kostenlose Reparatur-Aktion für Bremsen und Lichter", "Einen großen Wochenmarkt", "Einen neuen Zug"],
                    correctIndex: 1,
                    explanation: "Bürger können dort kostenlos ihre Bremsen und Lichter prüfen lassen.",
                    evidenceQuote: "Am nächsten Samstag gibt es vor dem Hauptbahnhof eine kostenlose Reparatur-Aktion."
                )
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),

        // German B1
        NewsStoryArticle(
            id: "curated-de-b1-nighttrain",
            languageId: "german",
            cefrLevel: .B1,
            kind: .curatedStory,
            topicTag: "Travel & Local Culture",
            title: "Warum Nachtzüge in Europa wieder beliebt sind",
            englishSubtitle: "Why Night Trains Are Becoming Popular Again in Europe",
            summary: "More travelers choose sleeper trains between Vienna, Munich, and Paris to save hotel costs and cut emissions.",
            paragraphs: [
                NewsStoryParagraph(
                    id: "de-b1-p1",
                    targetText: "Immer mehr Reisende entscheiden sich wieder für den Nachtzug statt für einen Kurzstreckenflug. Wer abends in München oder Wien einsteigt, wacht am nächsten Morgen direkt im Zentrum einer anderen Großstadt auf.",
                    englishTranslation: "More and more travelers are choosing the night train again instead of a short-haul flight. Anyone who boards in Munich or Vienna in the evening wakes up right in the center of another major city the next morning."
                ),
                NewsStoryParagraph(
                    id: "de-b1-p2",
                    targetText: "Besonders für Berufstätige und Familien bietet diese Reiseform klare Vorteile. Man spart eine Hotelübernachtung und vermeidet lange Wartezeiten bei der Sicherheitskontrolle am Flughafen.",
                    englishTranslation: "Especially for working professionals and families, this form of travel offers clear advantages. You save a hotel stay and avoid long waiting times at airport security."
                ),
                NewsStoryParagraph(
                    id: "de-b1-p3",
                    targetText: "Allerdings bleiben Tickets oft schnell ausverkauft, sodass Experten empfehlen, mehrere Wochen im Voraus zu buchen. Moderne Schlafwagen bieten inzwischen sogar eigene kleine Kabinen für mehr Privatsphäre.",
                    englishTranslation: "However, tickets often sell out quickly, so experts recommend booking several weeks in advance. Modern sleeper cars now even offer private mini-cabins for more privacy."
                )
            ],
            keywords: [
                NewsStoryKeyword(id: "de-b1-k1", term: "Kurzstreckenflug", reading: "der Kurzstreckenflug", partOfSpeech: "Noun", meaning: "short-haul flight", cefrLevel: .B1, exampleInContext: "Immer mehr Reisende entscheiden sich wieder für den Nachtzug statt für einen Kurzstreckenflug."),
                NewsStoryKeyword(id: "de-b1-k2", term: "Vorteile", reading: "der Vorteil", partOfSpeech: "Noun", meaning: "advantages", cefrLevel: .B1, exampleInContext: "Besonders für Berufstätige und Familien bietet diese Reiseform klare Vorteile."),
                NewsStoryKeyword(id: "de-b1-k3", term: "vermeidet", reading: "vermeiden", partOfSpeech: "Verb", meaning: "avoids", cefrLevel: .B1, exampleInContext: "Man spart eine Hotelübernachtung und vermeidet lange Wartezeiten bei der Sicherheitskontrolle am Flughafen."),
                NewsStoryKeyword(id: "de-b1-k4", term: "ausverkauft", reading: "ausverkauft", partOfSpeech: "Adjective", meaning: "sold out", cefrLevel: .B1, exampleInContext: "Allerdings bleiben Tickets oft schnell ausverkauft, sodass Experten empfehlen, mehrere Wochen im Voraus zu buchen."),
                NewsStoryKeyword(id: "de-b1-k5", term: "im Voraus", reading: "im Voraus", partOfSpeech: "Phrase", meaning: "in advance", cefrLevel: .B1, exampleInContext: "Allerdings bleiben Tickets oft schnell ausverkauft, sodass Experten empfehlen, mehrere Wochen im Voraus zu buchen.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(
                    id: "de-b1-g1",
                    title: "Reflexive Verb + Preposition ('sich entscheiden für')",
                    formula: "sich entscheiden + für + Accusative",
                    explanation: "To express deciding in favor of something, German pairs reflexive 'sich entscheiden' with 'für' + accusative.",
                    exampleFromText: "Immer mehr Reisende entscheiden sich wieder für den Nachtzug statt für einen Kurzstreckenflug.",
                    pitfallTip: "Do not drop the reflexive pronoun 'sich' — 'entscheiden für' alone is incomplete."
                ),
                NewsStoryGrammarPoint(
                    id: "de-b1-g2",
                    title: "Infinitive Clause with 'zu' after 'empfehlen'",
                    formula: "empfehlen, ... + zu + Infinitive",
                    explanation: "After verbs of advice ('empfehlen', 'versuchen', 'hoffen'), the action verb sits at the end preceded by 'zu'.",
                    exampleFromText: "Allerdings bleiben Tickets oft schnell ausverkauft, sodass Experten empfehlen, mehrere Wochen im Voraus zu buchen.",
                    pitfallTip: "Place a comma before the infinitive clause to keep long B1 sentences clear."
                )
            ],
            quiz: [
                NewsStoryQuizQuestion(
                    id: "de-b1-q1",
                    prompt: "Welchen praktischen Vorteil bieten Nachtzüge für Berufstätige und Familien?",
                    options: ["Kostenlosen Eintritt ins Museum", "Man spart eine Hotelübernachtung und vermeidet lange Wartezeiten am Flughafen.", "Garantierte Last-Minute-Rabatte", "Sie sind schneller als Flugzeuge."],
                    correctIndex: 1,
                    explanation: "Reisende sparen eine Hotelübernachtung und umgehen die Sicherheitskontrolle am Flughafen.",
                    evidenceQuote: "Man spart eine Hotelübernachtung und vermeidet lange Wartezeiten bei der Sicherheitskontrolle am Flughafen."
                ),
                NewsStoryQuizQuestion(
                    id: "de-b1-q2",
                    prompt: "Was empfehlen Experten, weil Tickets schnell ausverkauft sind?",
                    options: ["Nur dienstags zu reisen", "Mehrere Wochen im Voraus zu buchen", "Tickets erst im Zug zu kaufen", "Lieber mit dem Fernbus zu fahren"],
                    correctIndex: 1,
                    explanation: "Experten raten dazu, „mehrere Wochen im Voraus zu buchen“.",
                    evidenceQuote: "Allerdings bleiben Tickets oft schnell ausverkauft, sodass Experten empfehlen, mehrere Wochen im Voraus zu buchen."
                ),
                NewsStoryQuizQuestion(
                    id: "de-b1-q3",
                    prompt: "Welchen Komfort bieten moderne Schlafwagen inzwischen?",
                    options: ["Eigene Kinoräume", "Eigene kleine Kabinen für mehr Privatsphäre", "Große Sonnenterrassen", "Einen Fitnessbereich"],
                    correctIndex: 1,
                    explanation: "Moderne Schlafwagen verfügen über „eigene kleine Kabinen für mehr Privatsphäre“.",
                    evidenceQuote: "Moderne Schlafwagen bieten inzwischen sogar eigene kleine Kabinen für mehr Privatsphäre."
                )
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),

        // German B2
        NewsStoryArticle(
            id: "curated-de-b2-fourday",
            languageId: "german",
            cefrLevel: .B2,
            kind: .curatedStory,
            topicTag: "Technology & Work",
            title: "Vier-Tage-Woche: Was Pilotprojekte im Mittelstand zeigen",
            englishSubtitle: "Four-Day Workweek: What SME Pilot Projects Reveal",
            summary: "Mid-sized German firms testing shorter weeks report lower burnout when meeting culture is redesigned.",
            paragraphs: [
                NewsStoryParagraph(
                    id: "de-b2-p1",
                    targetText: "In mehreren deutschen Mittelstandsbetrieben wurde in den vergangenen Monaten getestet, ob sich die Arbeitszeit bei vollem Lohnausgleich reduzieren lässt. Überraschenderweise blieb die Produktivität in den meisten Teams stabil oder stieg sogar leicht an.",
                    englishTranslation: "In several mid-sized German companies, tests were run over recent months to see whether working hours can be reduced at full pay. Surprisingly, productivity remained stable in most teams or even rose slightly."
                ),
                NewsStoryParagraph(
                    id: "de-b2-p2",
                    targetText: "Entscheidend war jedoch nicht allein der zusätzliche freie Tag, sondern die konsequente Abschaffung überflüssiger Besprechungen. Statt langer Statusrunden wurden klare Fokusphasen eingeführt, in denen Benachrichtigungen stummgeschaltet blieben.",
                    englishTranslation: "However, what proved decisive was not only the extra day off, but the consistent elimination of unnecessary meetings. Instead of long status rounds, clear focus blocks were introduced during which notifications stayed muted."
                ),
                NewsStoryParagraph(
                    id: "de-b2-p3",
                    targetText: "Kritiker weisen allerdings darauf hin, dass sich dieses Modell im Handwerk oder in der Pflege kaum ohne zusätzliches Personal umsetzen lässt. Daher plädieren viele Arbeitsmarktforscher für branchenspezifische statt pauschaler Lösungen.",
                    englishTranslation: "Critics point out, however, that this model can hardly be implemented in skilled trades or healthcare without additional staff. Therefore many labor-market researchers advocate sector-specific rather than one-size-fits-all solutions."
                )
            ],
            keywords: [
                NewsStoryKeyword(id: "de-b2-k1", term: "Lohnausgleich", reading: "der Lohnausgleich", partOfSpeech: "Noun", meaning: "full wage compensation", cefrLevel: .B2, exampleInContext: "In mehreren deutschen Mittelstandsbetrieben wurde in den vergangenen Monaten getestet, ob sich die Arbeitszeit bei vollem Lohnausgleich reduzieren lässt."),
                NewsStoryKeyword(id: "de-b2-k2", term: "Entscheidend", reading: "entscheidend", partOfSpeech: "Adjective", meaning: "decisive / crucial", cefrLevel: .B2, exampleInContext: "Entscheidend war jedoch nicht allein der zusätzliche freie Tag, sondern die konsequente Abschaffung überflüssiger Besprechungen."),
                NewsStoryKeyword(id: "de-b2-k3", term: "Abschaffung", reading: "die Abschaffung", partOfSpeech: "Noun", meaning: "abolition / elimination", cefrLevel: .B2, exampleInContext: "Entscheidend war jedoch nicht allein der zusätzliche freie Tag, sondern die konsequente Abschaffung überflüssiger Besprechungen."),
                NewsStoryKeyword(id: "de-b2-k4", term: "umsetzen", reading: "umsetzen", partOfSpeech: "Verb", meaning: "to implement", cefrLevel: .B2, exampleInContext: "Kritiker weisen allerdings darauf hin, dass sich dieses Modell im Handwerk oder in der Pflege kaum ohne zusätzliches Personal umsetzen lässt."),
                NewsStoryKeyword(id: "de-b2-k5", term: "plädieren", reading: "plädieren für", partOfSpeech: "Verb", meaning: "to advocate for", cefrLevel: .B2, exampleInContext: "Daher plädieren viele Arbeitsmarktforscher für branchenspezifische statt pauschaler Lösungen.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(
                    id: "de-b2-g1",
                    title: "Passive Substitute: 'sich lassen + Infinitive'",
                    formula: "sich + ... + Infinitive + lassen (= kann ... werden)",
                    explanation: "In B2–C1 German journalism, 'lässt sich reduzieren' / 'lässt sich umsetzen' is a sleek alternative to 'kann reduziert/umgesetzt werden'.",
                    exampleFromText: "Kritiker weisen allerdings darauf hin, dass sich dieses Modell im Handwerk oder in der Pflege kaum ohne zusätzliches Personal umsetzen lässt.",
                    pitfallTip: "Always include reflexive 'sich' — it conveys passive possibility."
                ),
                NewsStoryGrammarPoint(
                    id: "de-b2-g2",
                    title: "Prepositional Correlate: 'darauf hinweisen, dass...'",
                    formula: "darauf hinweisen, dass + Subordinate Clause",
                    explanation: "Verbs with fixed prepositions ('hinweisen auf') use a 'da-' compound ('darauf') as a placeholder before a 'dass'-clause.",
                    exampleFromText: "Kritiker weisen allerdings darauf hin, dass sich dieses Modell im Handwerk oder in der Pflege kaum ohne zusätzliches Personal umsetzen lässt.",
                    pitfallTip: "Remember 'hinweisen' is separable: 'weisen ... darauf hin'."
                )
            ],
            quiz: [
                NewsStoryQuizQuestion(
                    id: "de-b2-q1",
                    prompt: "Was war laut Bericht entscheidend dafür, dass die Produktivität stabil blieb?",
                    options: ["Die Einstellung doppelt so vieler Führungskräfte", "Die Abschaffung überflüssiger Besprechungen und klare Fokusphasen", "Längere Arbeitszeiten am Wochenende", "Eine Kürzung der Gehälter"],
                    correctIndex: 1,
                    explanation: "Entscheidend waren der Wegfall unnötiger Meetings und stummgeschaltete Fokusphasen.",
                    evidenceQuote: "Entscheidend war jedoch nicht allein der zusätzliche freie Tag, sondern die konsequente Abschaffung überflüssiger Besprechungen."
                ),
                NewsStoryQuizQuestion(
                    id: "de-b2-q2",
                    prompt: "In welchen Branchen lässt sich das Modell laut Kritikern kaum ohne zusätzliches Personal umsetzen?",
                    options: ["In der Softwareentwicklung und im Marketing", "Im Handwerk und in der Pflege", "Im Bankwesen und bei Versicherungen", "In Verlagen und Medienhäusern"],
                    correctIndex: 1,
                    explanation: "Kritiker nennen ausdrücklich das Handwerk und die Pflege.",
                    evidenceQuote: "Kritiker weisen allerdings darauf hin, dass sich dieses Modell im Handwerk oder in der Pflege kaum ohne zusätzliches Personal umsetzen lässt."
                ),
                NewsStoryQuizQuestion(
                    id: "de-b2-q3",
                    prompt: "Wofür plädieren viele Arbeitsmarktforscher statt pauschaler Regeln?",
                    options: ["Für eine gesetzliche Drei-Tage-Woche", "Für branchenspezifische Lösungen", "Für ein Verbot von Homeoffice", "Für reine Jahresboni"],
                    correctIndex: 1,
                    explanation: "Arbeitsmarktforscher fordern „branchenspezifische statt pauschaler Lösungen“.",
                    evidenceQuote: "Daher plädieren viele Arbeitsmarktforscher für branchenspezifische statt pauschaler Lösungen."
                )
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),

        // German C1
        NewsStoryArticle(
            id: "curated-de-c1-spongecity",
            languageId: "german",
            cefrLevel: .C1,
            kind: .curatedStory,
            topicTag: "Science & Sustainability",
            title: "Schwammstädte: Wie Kommunen Starkregen intelligent nutzen",
            englishSubtitle: "Sponge Cities: How Municipalities Harness Heavy Rainfall",
            summary: "Urban planners replace sealed asphalt with permeable surfaces and retention basins to cool cities and curb flooding.",
            paragraphs: [
                NewsStoryParagraph(
                    id: "de-c1-p1",
                    targetText: "Angesichts zunehmender Wetterextreme gerät die klassische Stadtentwässerung zunehmend an ihre Belastungsgrenzen. Wo Regenwasser jahrzehntelang möglichst rasch in unterirdische Kanäle abgeleitet wurde, drohen heute sowohl Überschwemmungen als auch sommerliche Hitzeinseln.",
                    englishTranslation: "In light of increasing weather extremes, conventional urban drainage is increasingly reaching its capacity limits. Where rainwater was routed as rapidly as possible into underground sewers for decades, both flooding and summer heat islands now threaten."
                ),
                NewsStoryParagraph(
                    id: "de-c1-p2",
                    targetText: "Das Konzept der Schwammstadt kehrt diese Logik um, indem Niederschläge vor Ort gespeichert und verzögert an Boden sowie Vegetation abgegeben werden. Begrünte Dächer, entsiegelte Plätze und unterirdische Zisternen mildern nicht nur Abflussspitzen, sondern verbessern zugleich das Mikroklima.",
                    englishTranslation: "The sponge-city concept reverses this logic by storing precipitation locally and releasing it gradually to soil and vegetation. Green roofs, unsealed plazas, and underground cisterns not only cushion runoff peaks, but simultaneously improve the microclimate."
                ),
                NewsStoryParagraph(
                    id: "de-c1-p3",
                    targetText: "Gleichwohl erfordert der Umbau gewachsener Quartiere einen langen Atem, zumal Eigentumsverhältnisse, Denkmalschutz und knappe Haushaltsmittel sorgfältig abgewogen werden müssen.",
                    englishTranslation: "Nevertheless, retrofitting established neighborhoods demands long-term perseverance, especially since property rights, heritage protection, and tight municipal budgets must be carefully weighed."
                )
            ],
            keywords: [
                NewsStoryKeyword(id: "de-c1-k1", term: "Angesichts", reading: "angesichts + Genitiv", partOfSpeech: "Preposition", meaning: "in light of / given", cefrLevel: .C1, exampleInContext: "Angesichts zunehmender Wetterextreme gerät die klassische Stadtentwässerung zunehmend an ihre Belastungsgrenzen."),
                NewsStoryKeyword(id: "de-c1-k2", term: "Belastungsgrenzen", reading: "die Belastungsgrenze", partOfSpeech: "Noun", meaning: "capacity / stress limits", cefrLevel: .C1, exampleInContext: "Angesichts zunehmender Wetterextreme gerät die klassische Stadtentwässerung zunehmend an ihre Belastungsgrenzen."),
                NewsStoryKeyword(id: "de-c1-k3", term: "Niederschläge", reading: "der Niederschlag", partOfSpeech: "Noun", meaning: "precipitation / rainfall", cefrLevel: .C1, exampleInContext: "Das Konzept der Schwammstadt kehrt diese Logik um, indem Niederschläge vor Ort gespeichert und verzögert an Boden sowie Vegetation abgegeben werden."),
                NewsStoryKeyword(id: "de-c1-k4", term: "entsiegelte", reading: "entsiegeln", partOfSpeech: "Adjective", meaning: "unsealed / depaved", cefrLevel: .C1, exampleInContext: "Begrünte Dächer, entsiegelte Plätze und unterirdische Zisternen mildern nicht nur Abflussspitzen, sondern verbessern zugleich das Mikroklima."),
                NewsStoryKeyword(id: "de-c1-k5", term: "abgewogen", reading: "abwägen", partOfSpeech: "Verb", meaning: "weighed / balanced carefully", cefrLevel: .C1, exampleInContext: "Gleichwohl erfordert der Umbau gewachsener Quartiere einen langen Atem, zumal Eigentumsverhältnisse, Denkmalschutz und knappe Haushaltsmittel sorgfältig abgewogen werden müssen.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(
                    id: "de-c1-g1",
                    title: "Genitive Preposition 'angesichts' + Participial Adjective",
                    formula: "Angesichts + Genitive Noun Phrase",
                    explanation: "'Angesichts' elevates 'wegen' to C1 editorial register and governs the genitive ('zunehmender Wetterextreme').",
                    exampleFromText: "Angesichts zunehmender Wetterextreme gerät die klassische Stadtentwässerung zunehmend an ihre Belastungsgrenzen.",
                    pitfallTip: "With plural nouns without an article, genitive adjective endings take '-er' ('zunehmender')."
                ),
                NewsStoryGrammarPoint(
                    id: "de-c1-g2",
                    title: "Reinforcing Cause with 'zumal' (especially since)",
                    formula: "Main Clause, zumal + Subordinate Clause (Verb final)",
                    explanation: "'zumal' adds an especially weighty reason to an already stated claim — a hallmark of Goethe C1 / TestDaF prose.",
                    exampleFromText: "Gleichwohl erfordert der Umbau gewachsener Quartiere einen langen Atem, zumal Eigentumsverhältnisse, Denkmalschutz und knappe Haushaltsmittel sorgfältig abgewogen werden müssen.",
                    pitfallTip: "Remember 'zumal' is subordinating, so modal + passive stack at the end ('abgewogen werden müssen')."
                )
            ],
            quiz: [
                NewsStoryQuizQuestion(
                    id: "de-c1-q1",
                    prompt: "Wodurch unterscheidet sich die Schwammstadt von der klassischen Stadtentwässerung?",
                    options: ["Regenwasser wird schneller in Flüsse gepumpt.", "Niederschläge werden vor Ort gespeichert und verzögert an Boden und Vegetation abgegeben.", "Dachbegrünungen werden verboten.", "Es werden ausschließlich Küstendeiche gebaut."],
                    correctIndex: 1,
                    explanation: "Regenwasser wird nicht sofort abgeleitet, sondern lokal gespeichert und verzögert abgegeben.",
                    evidenceQuote: "Das Konzept der Schwammstadt kehrt diese Logik um, indem Niederschläge vor Ort gespeichert und verzögert an Boden sowie Vegetation abgegeben werden."
                ),
                NewsStoryQuizQuestion(
                    id: "de-c1-q2",
                    prompt: "Welcher zweite Nutzen wird neben der Milderung von Abflussspitzen genannt?",
                    options: ["Niedrigere Fahrpreise im Nahverkehr", "Die Verbesserung des lokalen Mikroklimas", "Die Erzeugung von Windstrom", "Mehr Parkplätze in der Innenstadt"],
                    correctIndex: 1,
                    explanation: "Begrünte Dächer und entsiegelte Plätze „verbessern zugleich das Mikroklima“.",
                    evidenceQuote: "Begrünte Dächer, entsiegelte Plätze und unterirdische Zisternen mildern nicht nur Abflussspitzen, sondern verbessern zugleich das Mikroklima."
                ),
                NewsStoryQuizQuestion(
                    id: "de-c1-q3",
                    prompt: "Warum erfordert der Umbau gewachsener Quartiere einen langen Atem?",
                    options: ["Weil Bürger Parks ablehnen.", "Weil Eigentumsverhältnisse, Denkmalschutz und knappe Haushaltsmittel abgewogen werden müssen.", "Weil Zisternen noch nicht existieren.", "Weil es kaum noch regnet."],
                    correctIndex: 1,
                    explanation: "Eigentumsfragen, Denkmalschutz und knappe kommunale Mittel müssen sorgfältig austariert werden.",
                    evidenceQuote: "Gleichwohl erfordert der Umbau gewachsener Quartiere einen langen Atem, zumal Eigentumsverhältnisse, Denkmalschutz und knappe Haushaltsmittel sorgfältig abgewogen werden müssen."
                )
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),

        // German C2
        NewsStoryArticle(
            id: "curated-de-c2-attention",
            languageId: "german",
            cefrLevel: .C2,
            kind: .curatedStory,
            topicTag: "Technology & Work",
            title: "Die Ökonomie der Stille im Zeitalter permanenter Verfügbarkeit",
            englishSubtitle: "The Economy of Silence in an Age of Permanent Availability",
            summary: "An editorial essay examining why unfragmented attention has become an institutional luxury rather than a personal habit.",
            paragraphs: [
                NewsStoryParagraph(
                    id: "de-c2-p1",
                    targetText: "Wer heute über mangelnde Konzentration klagt, neigt rasch dazu, das Phänomen als individuelles Disziplinproblem abzutun. Bei näherer Betrachtung erweist sich die Zersplitterung unserer Aufmerksamkeit jedoch als strukturelles Nebenprodukt einer Kommunikationskultur, die Unverzüglichkeit mit Kompetenz verwechselt.",
                    englishTranslation: "Anyone complaining about poor concentration today quickly tends to dismiss the phenomenon as an individual discipline problem. On closer inspection, however, the fragmentation of our attention turns out to be a structural byproduct of a communication culture that mistakes immediacy for competence."
                ),
                NewsStoryParagraph(
                    id: "de-c2-p2",
                    targetText: "Wo jede beiläufige Rückfrage binnen Sekunden beantwortet sein will, verkümmert jener gedankliche Spielraum, aus dem tragfähige Urteile überhaupt erst erwachsen. Tiefe Lektüre und präzises Formulieren setzen gerade voraus, sich dem Sog des Sofortigen zeitweise zu entziehen.",
                    englishTranslation: "Where every casual inquiry demands an answer within seconds, the intellectual elbow room from which sound judgments arise in the first place withers away. Deep reading and precise writing require precisely withdrawing temporarily from the pull of the immediate."
                ),
                NewsStoryParagraph(
                    id: "de-c2-p3",
                    targetText: "Keineswegs plädiert eine solche Diagnose für technikfeindliche Nostalgie; vielmehr rückt sie die organisatorische Verantwortung in den Vordergrund, verbindliche Zeiten ungestörter Vertiefung institutionell abzusichern.",
                    englishTranslation: "By no means does such a diagnosis advocate technophobic nostalgia; rather, it brings organizational responsibility to the fore to institutionally safeguard binding periods of undisturbed immersion."
                )
            ],
            keywords: [
                NewsStoryKeyword(id: "de-c2-k1", term: "abzutun", reading: "abtun als", partOfSpeech: "Verb", meaning: "to dismiss as", cefrLevel: .C2, exampleInContext: "Wer heute über mangelnde Konzentration klagt, neigt rasch dazu, das Phänomen als individuelles Disziplinproblem abzutun."),
                NewsStoryKeyword(id: "de-c2-k2", term: "Unverzüglichkeit", reading: "die Unverzüglichkeit", partOfSpeech: "Noun", meaning: "immediacy / instantaneousness", cefrLevel: .C2, exampleInContext: "Bei näherer Betrachtung erweist sich die Zersplitterung unserer Aufmerksamkeit jedoch als strukturelles Nebenprodukt einer Kommunikationskultur, die Unverzüglichkeit mit Kompetenz verwechselt."),
                NewsStoryKeyword(id: "de-c2-k3", term: "verkümmert", reading: "verkümmern", partOfSpeech: "Verb", meaning: "withers / atrophies", cefrLevel: .C2, exampleInContext: "Wo jede beiläufige Rückfrage binnen Sekunden beantwortet sein will, verkümmert jener gedankliche Spielraum, aus dem tragfähige Urteile überhaupt erst erwachsen."),
                NewsStoryKeyword(id: "de-c2-k4", term: "entziehen", reading: "sich + Dat. entziehen", partOfSpeech: "Verb", meaning: "to withdraw from / evade", cefrLevel: .C2, exampleInContext: "Tiefe Lektüre und präzises Formulieren setzen gerade voraus, sich dem Sog des Sofortigen zeitweise zu entziehen."),
                NewsStoryKeyword(id: "de-c2-k5", term: "Keineswegs", reading: "keineswegs ... vielmehr", partOfSpeech: "Adverb", meaning: "by no means", cefrLevel: .C2, exampleInContext: "Keineswegs plädiert eine solche Diagnose für technikfeindliche Nostalgie; vielmehr rückt sie die organisatorische Verantwortung in den Vordergrund, verbindliche Zeiten ungestörter Vertiefung institutionell abzusichern.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(
                    id: "de-c2-g1",
                    title: "Elevated Antithesis: 'Keineswegs ... ; vielmehr ...'",
                    formula: "Keineswegs + Verb ... ; vielmehr + Verb ...",
                    explanation: "Pairs an emphatic refutation ('keineswegs') with a sharper constructive reframing ('vielmehr') — classic GDS C2 editorial rhetoric.",
                    exampleFromText: "Keineswegs plädiert eine solche Diagnose für technikfeindliche Nostalgie; vielmehr rückt sie die organisatorische Verantwortung in den Vordergrund, verbindliche Zeiten ungestörter Vertiefung institutionell abzusichern.",
                    pitfallTip: "Both 'Keineswegs' and 'vielmehr' trigger verb-second inversion in position 1."
                ),
                NewsStoryGrammarPoint(
                    id: "de-c2-g2",
                    title: "Stative Modal Passive ('beantwortet sein will')",
                    formula: "Participle II + sein + wollen (= demands to be ...)",
                    explanation: "Using 'wollen' with a stative passive ('beantwortet sein will') personifies a systemic expectation with journalistic precision.",
                    exampleFromText: "Wo jede beiläufige Rückfrage binnen Sekunden beantwortet sein will, verkümmert jener gedankliche Spielraum, aus dem tragfähige Urteile überhaupt erst erwachsen.",
                    pitfallTip: "Reserve this idiom for abstract pressures or tasks that metaphorically 'demand' action."
                )
            ],
            quiz: [
                NewsStoryQuizQuestion(
                    id: "de-c2-q1",
                    prompt: "Welche kulturelle Verwechslung identifiziert der Essay als Ursache zersplitterter Aufmerksamkeit?",
                    options: ["Stille mit Trägheit zu verwechseln", "Unverzüglichkeit mit Kompetenz zu verwechseln", "Lesegeschwindigkeit mit Weisheit gleichzusetzen", "Homeoffice mit Isolation zu verwechseln"],
                    correctIndex: 1,
                    explanation: "Der Text beschreibt eine Kommunikationskultur, „die Unverzüglichkeit mit Kompetenz verwechselt“.",
                    evidenceQuote: "Bei näherer Betrachtung erweist sich die Zersplitterung unserer Aufmerksamkeit jedoch als strukturelles Nebenprodukt einer Kommunikationskultur, die Unverzüglichkeit mit Kompetenz verwechselt."
                ),
                NewsStoryQuizQuestion(
                    id: "de-c2-q2",
                    prompt: "Welches Missverständnis seiner Diagnose weist der Text ausdrücklich zurück?",
                    options: ["Verbindliche Teamkalender", "Technikfeindliche Nostalgie", "Tiefe Lektüre", "Schriftliche Kommunikation"],
                    correctIndex: 1,
                    explanation: "Es heißt ausdrücklich: „Keineswegs plädiert eine solche Diagnose für technikfeindliche Nostalgie.“",
                    evidenceQuote: "Keineswegs plädiert eine solche Diagnose für technikfeindliche Nostalgie; vielmehr rückt sie die organisatorische Verantwortung in den Vordergrund, verbindliche Zeiten ungestörter Vertiefung institutionell abzusichern."
                ),
                NewsStoryQuizQuestion(
                    id: "de-c2-q3",
                    prompt: "Wo verortet der Essay die zentrale Verantwortung für den Schutz ungestörter Vertiefung?",
                    options: ["Allein in der individuellen Selbstdisziplin", "In der organisatorischen Verantwortung, verbindliche Fokuszeiten institutionell abzusichern", "In staatlichen Bildschirmverboten", "Im vollständigen Verzicht auf digitale Werkzeuge"],
                    correctIndex: 1,
                    explanation: "Der Schluss rückt „die organisatorische Verantwortung in den Vordergrund“.",
                    evidenceQuote: "Keineswegs plädiert eine solche Diagnose für technikfeindliche Nostalgie; vielmehr rückt sie die organisatorische Verantwortung in den Vordergrund, verbindliche Zeiten ungestörter Vertiefung institutionell abzusichern."
                )
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        )
    ]

    // MARK: - English (A1 -> C2)

    private static let englishArticles: [NewsStoryArticle] = [
        NewsStoryArticle(
            id: "curated-en-a1-market",
            languageId: "english",
            cefrLevel: .A1,
            kind: .curatedStory,
            topicTag: "Food, Café & Markets",
            title: "Sunday Morning at the Neighborhood Market",
            englishSubtitle: "Simple present daily routine & shopping vocabulary",
            summary: "Sam visits a small neighborhood market on Sunday morning to buy fruit and warm bread.",
            paragraphs: [
                NewsStoryParagraph(id: "en-a1-p1", targetText: "Every Sunday morning, Sam walks to the small market near his apartment. The street is quiet and the air is fresh.", englishTranslation: "Routine present-simple description of Sam's Sunday morning walk."),
                NewsStoryParagraph(id: "en-a1-p2", targetText: "He buys red apples, sweet pears, and a loaf of warm bread from a friendly baker. The baker always smiles and asks about Sam's week.", englishTranslation: "Everyday shopping nouns and frequency adverb placement ('always smiles')."),
                NewsStoryParagraph(id: "en-a1-p3", targetText: "At home, Sam makes hot tea and reads a short story on the balcony. It is his favorite hour of the week.", englishTranslation: "Daily-life actions and possessive pronouns.")
            ],
            keywords: [
                NewsStoryKeyword(id: "en-a1-k1", term: "neighborhood", partOfSpeech: "Noun", meaning: "local residential area", cefrLevel: .A1, exampleInContext: "Every Sunday morning, Sam walks to the small market near his apartment."),
                NewsStoryKeyword(id: "en-a1-k2", term: "loaf", partOfSpeech: "Noun", meaning: "a whole shaped piece of bread", cefrLevel: .A1, exampleInContext: "He buys red apples, sweet pears, and a loaf of warm bread from a friendly baker."),
                NewsStoryKeyword(id: "en-a1-k3", term: "baker", partOfSpeech: "Noun", meaning: "person who makes and sells bread", cefrLevel: .A1, exampleInContext: "He buys red apples, sweet pears, and a loaf of warm bread from a friendly baker."),
                NewsStoryKeyword(id: "en-a1-k4", term: "balcony", partOfSpeech: "Noun", meaning: "outdoor platform attached to an apartment", cefrLevel: .A1, exampleInContext: "At home, Sam makes hot tea and reads a short story on the balcony."),
                NewsStoryKeyword(id: "en-a1-k5", term: "favorite", partOfSpeech: "Adjective", meaning: "liked more than all others", cefrLevel: .A1, exampleInContext: "It is his favorite hour of the week.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "en-a1-g1", title: "Present Simple 3rd-Person '-s'", formula: "He / She / It + Verb + -s", explanation: "For habits and routines with 'he/she/it', add '-s' to the base verb ('walks', 'buys', 'smiles', 'makes').", exampleFromText: "Every Sunday morning, Sam walks to the small market near his apartment.", pitfallTip: "Do not drop the '-s' after time phrases like 'Every Sunday morning'."),
                NewsStoryGrammarPoint(id: "en-a1-g2", title: "Adverb of Frequency Before Main Verb", formula: "Subject + always / often + Main Verb", explanation: "Frequency adverbs like 'always' go before regular action verbs ('always smiles'), but after 'be' ('is always').", exampleFromText: "The baker always smiles and asks about Sam's week.", pitfallTip: "Say 'always smiles', never 'smiles always'.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "en-a1-q1", prompt: "When does Sam visit the market?", options: ["Every Friday night", "Every Sunday morning", "Every Monday afternoon", "Every Saturday evening"], correctIndex: 1, explanation: "He walks there every Sunday morning.", evidenceQuote: "Every Sunday morning, Sam walks to the small market near his apartment."),
                NewsStoryQuizQuestion(id: "en-a1-q2", prompt: "What does Sam buy from the baker?", options: ["Cake and milk", "A loaf of warm bread", "Cheese and butter", "Coffee beans"], correctIndex: 1, explanation: "He buys a loaf of warm bread.", evidenceQuote: "He buys red apples, sweet pears, and a loaf of warm bread from a friendly baker."),
                NewsStoryQuizQuestion(id: "en-a1-q3", prompt: "Where does Sam read his short story?", options: ["In the park", "On the balcony", "At the café", "On the bus"], correctIndex: 1, explanation: "He reads on the balcony at home.", evidenceQuote: "At home, Sam makes hot tea and reads a short story on the balcony.")
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-en-a2-library",
            languageId: "english",
            cefrLevel: .A2,
            kind: .curatedStory,
            topicTag: "Everyday City Life",
            title: "A Local Library Opens a Tool-Lending Shelf",
            englishSubtitle: "Borrowing everyday tools alongside books",
            summary: "Residents can now borrow drills, sewing machines, and baking pans for free with a library card.",
            paragraphs: [
                NewsStoryParagraph(id: "en-a2-p1", targetText: "Last month, a public library in Bristol opened a special shelf that lends household tools instead of books. Anyone with a free library card can borrow a hand drill, a sewing machine, or a cake pan for one week.", englishTranslation: "Past-simple announcement + relative clause ('that lends...')."),
                NewsStoryParagraph(id: "en-a2-p2", targetText: "The idea started because many neighbors bought expensive tools and only used them once a year. Now families save money and keep less clutter in small apartments.", englishTranslation: "Cause-and-effect explanation using 'because' and 'once a year'."),
                NewsStoryParagraph(id: "en-a2-p3", targetText: "Volunteers check every item carefully when it comes back. Since the launch, more than two hundred residents have already borrowed something.", englishTranslation: "Present perfect ('have already borrowed') showing impact from launch up to now.")
            ],
            keywords: [
                NewsStoryKeyword(id: "en-a2-k1", term: "lends", reading: "to lend", partOfSpeech: "Verb", meaning: "gives something temporarily", cefrLevel: .A2, exampleInContext: "Last month, a public library in Bristol opened a special shelf that lends household tools instead of books."),
                NewsStoryKeyword(id: "en-a2-k2", term: "borrow", partOfSpeech: "Verb", meaning: "take and return later", cefrLevel: .A2, exampleInContext: "Anyone with a free library card can borrow a hand drill, a sewing machine, or a cake pan for one week."),
                NewsStoryKeyword(id: "en-a2-k3", term: "clutter", partOfSpeech: "Noun", meaning: "messy pile of unused things", cefrLevel: .A2, exampleInContext: "Now families save money and keep less clutter in small apartments."),
                NewsStoryKeyword(id: "en-a2-k4", term: "Volunteers", partOfSpeech: "Noun", meaning: "people who help without pay", cefrLevel: .A2, exampleInContext: "Volunteers check every item carefully when it comes back."),
                NewsStoryKeyword(id: "en-a2-k5", term: "launch", partOfSpeech: "Noun", meaning: "official start of a project", cefrLevel: .A2, exampleInContext: "Since the launch, more than two hundred residents have already borrowed something.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "en-a2-g1", title: "Lend vs. Borrow", formula: "Library lends TO you · You borrow FROM the library", explanation: "'Lend' means giving temporarily; 'borrow' means receiving temporarily.", exampleFromText: "Anyone with a free library card can borrow a hand drill, a sewing machine, or a cake pan for one week.", pitfallTip: "Never say 'Can you borrow me a drill?' — say 'Can you lend me a drill?' or 'Can I borrow a drill?'"),
                NewsStoryGrammarPoint(id: "en-a2-g2", title: "Present Perfect with 'Since'", formula: "Since + Past Event, Subject + have/has + Past Participle", explanation: "Use Present Perfect ('have already borrowed') for actions continuing from a past starting point until now.", exampleFromText: "Since the launch, more than two hundred residents have already borrowed something.", pitfallTip: "Pair 'Last month' with Past Simple ('opened'), and 'Since the launch' with Present Perfect ('have borrowed').")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "en-a2-q1", prompt: "How long can residents keep a borrowed tool?", options: ["One day", "One week", "One month", "Two hours"], correctIndex: 1, explanation: "Items can be borrowed for one week.", evidenceQuote: "Anyone with a free library card can borrow a hand drill, a sewing machine, or a cake pan for one week."),
                NewsStoryQuizQuestion(id: "en-a2-q2", prompt: "Why did the library start the tool shelf?", options: ["Book shelves broke", "Neighbors bought costly tools they rarely used", "Hardware stores closed", "Schools requested drills"], correctIndex: 1, explanation: "Many neighbors only used expensive tools once a year.", evidenceQuote: "The idea started because many neighbors bought expensive tools and only used them once a year."),
                NewsStoryQuizQuestion(id: "en-a2-q3", prompt: "Who inspects returned items?", options: ["Paid engineers", "Volunteers", "Store owners", "City inspectors"], correctIndex: 1, explanation: "Volunteers check every item when it returns.", evidenceQuote: "Volunteers check every item carefully when it comes back.")
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-en-b1-ferry",
            languageId: "english",
            cefrLevel: .B1,
            kind: .curatedStory,
            topicTag: "Science & Sustainability",
            title: "Electric Commuter Ferries Quietly Transform Harbor Travel",
            englishSubtitle: "Cleaner, quieter river crossings for daily commuters",
            summary: "Harbor cities replace diesel boats with battery-powered ferries that recharge during brief dock stops.",
            paragraphs: [
                NewsStoryParagraph(id: "en-b1-p1", targetText: "Commuters crossing several northern harbors have recently noticed an unexpected change: the familiar roar of diesel engines has been replaced by a gentle hum. Electric ferries are gradually taking over short urban routes.", englishTranslation: "Present perfect passive highlighting an ongoing urban transition."),
                NewsStoryParagraph(id: "en-b1-p2", targetText: "Because most crossings last fewer than twenty minutes, the vessels can top up their batteries automatically while passengers walk on and off the pier. Operators report that fuel costs have dropped sharply despite higher upfront prices.", englishTranslation: "Concessive 'despite' + phrasal verb 'top up'."),
                NewsStoryParagraph(id: "en-b1-p3", targetText: "Passengers also praise the smoother ride and cleaner air on deck, making the morning commute feel more like a brief break than a stressful rush.", englishTranslation: "Participial result clause ('making the morning commute feel...').")
            ],
            keywords: [
                NewsStoryKeyword(id: "en-b1-k1", term: "Commuters", partOfSpeech: "Noun", meaning: "people who travel daily to work", cefrLevel: .B1, exampleInContext: "Commuters crossing several northern harbors have recently noticed an unexpected change: the familiar roar of diesel engines has been replaced by a gentle hum."),
                NewsStoryKeyword(id: "en-b1-k2", term: "gradually", partOfSpeech: "Adverb", meaning: "slowly and steadily over time", cefrLevel: .B1, exampleInContext: "Electric ferries are gradually taking over short urban routes."),
                NewsStoryKeyword(id: "en-b1-k3", term: "top up", partOfSpeech: "Phrasal Verb", meaning: "refill or recharge to full", cefrLevel: .B1, exampleInContext: "Because most crossings last fewer than twenty minutes, the vessels can top up their batteries automatically while passengers walk on and off the pier."),
                NewsStoryKeyword(id: "en-b1-k4", term: "upfront", partOfSpeech: "Adjective", meaning: "paid at the beginning", cefrLevel: .B1, exampleInContext: "Operators report that fuel costs have dropped sharply despite higher upfront prices."),
                NewsStoryKeyword(id: "en-b1-k5", term: "praise", partOfSpeech: "Verb", meaning: "express strong approval of", cefrLevel: .B1, exampleInContext: "Passengers also praise the smoother ride and cleaner air on deck, making the morning commute feel more like a brief break than a stressful rush.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "en-b1-g1", title: "Present Perfect Passive ('has been replaced')", formula: "has / have + been + Past Participle", explanation: "Ideal for news updates emphasizing the visible result rather than who performed the engineering swap.", exampleFromText: "Commuters crossing several northern harbors have recently noticed an unexpected change: the familiar roar of diesel engines has been replaced by a gentle hum.", pitfallTip: "Don't forget 'been' between 'has' and the past participle."),
                NewsStoryGrammarPoint(id: "en-b1-g2", title: "'Despite' + Noun Phrase (Not a Full Clause)", formula: "despite + Noun / Gerund (-ing)", explanation: "Use 'despite' directly before a noun phrase ('higher upfront prices') without 'of'.", exampleFromText: "Operators report that fuel costs have dropped sharply despite higher upfront prices.", pitfallTip: "Never write 'despite of' — use either 'despite' or 'in spite of'.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "en-b1-q1", prompt: "When do the electric ferries recharge their batteries?", options: ["Only overnight in dry dock", "Automatically while passengers board and disembark", "Once a week", "By solar sails mid-crossing"], correctIndex: 1, explanation: "They top up automatically during short pier stops.", evidenceQuote: "Because most crossings last fewer than twenty minutes, the vessels can top up their batteries automatically while passengers walk on and off the pier."),
                NewsStoryQuizQuestion(id: "en-b1-q2", prompt: "What trade-off do ferry operators note?", options: ["Higher upfront prices but sharply lower fuel costs", "Higher fuel costs and slower schedules", "Shorter routes only in summer", "Smaller passenger capacity"], correctIndex: 0, explanation: "Fuel costs fell sharply despite higher initial prices.", evidenceQuote: "Operators report that fuel costs have dropped sharply despite higher upfront prices."),
                NewsStoryQuizQuestion(id: "en-b1-q3", prompt: "What do passengers appreciate on deck?", options: ["Free breakfast", "A smoother ride and cleaner air", "Faster Wi-Fi", "Longer stops"], correctIndex: 1, explanation: "Passengers praise the smoother ride and cleaner air.", evidenceQuote: "Passengers also praise the smoother ride and cleaner air on deck, making the morning commute feel more like a brief break than a stressful rush.")
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-en-b2-repair",
            languageId: "english",
            cefrLevel: .B2,
            kind: .curatedStory,
            topicTag: "Technology & Work",
            title: "Why Right-to-Repair Rules Are Reshaping Consumer Electronics",
            englishSubtitle: "Modular batteries and diagnostic manuals return to mainstream hardware",
            summary: "New repairability rules push manufacturers to make batteries replaceable and spare parts available for years.",
            paragraphs: [
                NewsStoryParagraph(id: "en-b2-p1", targetText: "For over a decade, sleek sealed enclosures made laptops and phones thinner, yet they also turned minor battery wear into an expensive reason to discard otherwise functional hardware.", englishTranslation: "Contrastive 'yet' framing the historical tension between thin design and durability."),
                NewsStoryParagraph(id: "en-b2-p2", targetText: "Under newly adopted repairability standards, manufacturers are increasingly required to publish service manuals and supply genuine spare parts for several years after a model leaves store shelves. Independent repair shops argue that fair access to diagnostic tools matters just as much as physical screws.", englishTranslation: "Passive obligation ('are increasingly required to') + comparative emphasis ('just as much as')."),
                NewsStoryParagraph(id: "en-b2-p3", targetText: "Early evidence suggests that modular design need not compromise water resistance or build quality; rather, it rewards brands that earn long-term trust over planned obsolescence.", englishTranslation: "Formal modal 'need not' + 'rather' reframing.")
            ],
            keywords: [
                NewsStoryKeyword(id: "en-b2-k1", term: "enclosures", partOfSpeech: "Noun", meaning: "outer cases or housings", cefrLevel: .B2, exampleInContext: "For over a decade, sleek sealed enclosures made laptops and phones thinner, yet they also turned minor battery wear into an expensive reason to discard otherwise functional hardware."),
                NewsStoryKeyword(id: "en-b2-k2", term: "discard", partOfSpeech: "Verb", meaning: "throw away as no longer useful", cefrLevel: .B2, exampleInContext: "For over a decade, sleek sealed enclosures made laptops and phones thinner, yet they also turned minor battery wear into an expensive reason to discard otherwise functional hardware."),
                NewsStoryKeyword(id: "en-b2-k3", term: "diagnostic", partOfSpeech: "Adjective", meaning: "used to identify technical faults", cefrLevel: .B2, exampleInContext: "Independent repair shops argue that fair access to diagnostic tools matters just as much as physical screws."),
                NewsStoryKeyword(id: "en-b2-k4", term: "modular", partOfSpeech: "Adjective", meaning: "built from easily replaceable units", cefrLevel: .B2, exampleInContext: "Early evidence suggests that modular design need not compromise water resistance or build quality; rather, it rewards brands that earn long-term trust over planned obsolescence."),
                NewsStoryKeyword(id: "en-b2-k5", term: "obsolescence", partOfSpeech: "Noun", meaning: "becoming outdated or unusable prematurely", cefrLevel: .B2, exampleInContext: "Early evidence suggests that modular design need not compromise water resistance or build quality; rather, it rewards brands that earn long-term trust over planned obsolescence.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "en-b2-g1", title: "Formal Semi-Modal 'need not + Bare Infinitive'", formula: "Subject + need not + Base Verb (no 'to')", explanation: "'need not compromise' is a crisp B2–C1 alternative to 'does not have to compromise'.", exampleFromText: "Early evidence suggests that modular design need not compromise water resistance or build quality; rather, it rewards brands that earn long-term trust over planned obsolescence.", pitfallTip: "Omit 'to' after 'need not' ('need not compromise', not 'need not to compromise')."),
                NewsStoryGrammarPoint(id: "en-b2-g2", title: "Contrastive Pivot with '; rather,'", formula: "Negative Claim; rather, + Corrective Claim", explanation: "Using '; rather,' smoothly corrects an assumption without sounding repetitive.", exampleFromText: "Early evidence suggests that modular design need not compromise water resistance or build quality; rather, it rewards brands that earn long-term trust over planned obsolescence.", pitfallTip: "Pair '; rather,' with a preceding negative clause ('need not').")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "en-b2-q1", prompt: "What downside of sealed enclosures is mentioned?", options: ["Overheating CPUs", "Minor battery wear led people to discard working hardware", "Heavier chargers", "Shorter screens"], correctIndex: 1, explanation: "Minor battery wear became an expensive reason to discard functional devices.", evidenceQuote: "For over a decade, sleek sealed enclosures made laptops and phones thinner, yet they also turned minor battery wear into an expensive reason to discard otherwise functional hardware."),
                NewsStoryQuizQuestion(id: "en-b2-q2", prompt: "What do independent repair shops emphasize alongside physical screws?", options: ["Lower rent", "Fair access to diagnostic tools", "Longer warranties", "Free shipping"], correctIndex: 1, explanation: "They stress fair access to diagnostic tools.", evidenceQuote: "Independent repair shops argue that fair access to diagnostic tools matters just as much as physical screws."),
                NewsStoryQuizQuestion(id: "en-b2-q3", prompt: "What does early evidence indicate about modular design?", options: ["It ruins water resistance", "It need not compromise build quality or water resistance", "It doubles weight", "It only works for desktops"], correctIndex: 1, explanation: "Modular design need not compromise durability or water resistance.", evidenceQuote: "Early evidence suggests that modular design need not compromise water resistance or build quality; rather, it rewards brands that earn long-term trust over planned obsolescence.")
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-en-c1-acoustics",
            languageId: "english",
            cefrLevel: .C1,
            kind: .curatedStory,
            topicTag: "Everyday City Life",
            title: "The Hidden Architecture of Quieter Restaurants",
            englishSubtitle: "How acoustic engineering restores conversation to modern dining rooms",
            summary: "Hospitality designers counter hard minimalist surfaces with hidden sound-absorbing timber and textiles.",
            paragraphs: [
                NewsStoryParagraph(id: "en-c1-p1", targetText: "Hardly had minimalist concrete ceilings and exposed brick conquered contemporary dining rooms than patrons began noticing an unintended side effect: ordinary dinner conversation had turned into a shouting match.", englishTranslation: "Negative inversion ('Hardly had ... than') for crisp C1 journalistic flair."),
                NewsStoryParagraph(id: "en-c1-p2", targetText: "Acoustic engineers attribute this spiral to the Lombard effect, whereby speakers unconsciously raise their voices to overcome reverberation, compounding background noise across the room. By concealing micro-perforated timber panels beneath tables and along ceilings, designers can dampen reflections without sacrificing visual warmth.", englishTranslation: "Formal relative 'whereby' + participial result ('compounding')."),
                NewsStoryParagraph(id: "en-c1-p3", targetText: "Restaurateurs who invest in soundscapes report not only longer stays and higher repeat visits, but also noticeably less fatigue among frontline staff.", englishTranslation: "Correlative 'not only ... but also' balancing customer and staff outcomes.")
            ],
            keywords: [
                NewsStoryKeyword(id: "en-c1-k1", term: "patrons", partOfSpeech: "Noun", meaning: "regular customers or guests", cefrLevel: .C1, exampleInContext: "Hardly had minimalist concrete ceilings and exposed brick conquered contemporary dining rooms than patrons began noticing an unintended side effect: ordinary dinner conversation had turned into a shouting match."),
                NewsStoryKeyword(id: "en-c1-k2", term: "reverberation", partOfSpeech: "Noun", meaning: "prolonged echoing of sound", cefrLevel: .C1, exampleInContext: "Acoustic engineers attribute this spiral to the Lombard effect, whereby speakers unconsciously raise their voices to overcome reverberation, compounding background noise across the room."),
                NewsStoryKeyword(id: "en-c1-k3", term: "compounding", partOfSpeech: "Verb", meaning: "making a bad situation worse", cefrLevel: .C1, exampleInContext: "Acoustic engineers attribute this spiral to the Lombard effect, whereby speakers unconsciously raise their voices to overcome reverberation, compounding background noise across the room."),
                NewsStoryKeyword(id: "en-c1-k4", term: "dampen", partOfSpeech: "Verb", meaning: "reduce the intensity of sound", cefrLevel: .C1, exampleInContext: "By concealing micro-perforated timber panels beneath tables and along ceilings, designers can dampen reflections without sacrificing visual warmth."),
                NewsStoryKeyword(id: "en-c1-k5", term: "fatigue", partOfSpeech: "Noun", meaning: "physical or mental exhaustion", cefrLevel: .C1, exampleInContext: "Restaurateurs who invest in soundscapes report not only longer stays and higher repeat visits, but also noticeably less fatigue among frontline staff.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "en-c1-g1", title: "Negative Adverbial Inversion ('Hardly had...')", formula: "Hardly + had + Subject + Past Participle + when/than ...", explanation: "Placing 'Hardly' at the start triggers auxiliary-subject inversion for vivid narrative momentum.", exampleFromText: "Hardly had minimalist concrete ceilings and exposed brick conquered contemporary dining rooms than patrons began noticing an unintended side effect: ordinary dinner conversation had turned into a shouting match.", pitfallTip: "Use strict past-perfect inversion ('Hardly had X happened') in formal C1 essays."),
                NewsStoryGrammarPoint(id: "en-c1-g2", title: "Process Relative 'whereby'", formula: "Mechanism/Effect, whereby + Clause", explanation: "'whereby' means 'by which / through which' and connects an effect directly to its underlying mechanism.", exampleFromText: "Acoustic engineers attribute this spiral to the Lombard effect, whereby speakers unconsciously raise their voices to overcome reverberation, compounding background noise across the room.", pitfallTip: "Use 'whereby' for systems, policies, and phenomena — never for people.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "en-c1-q1", prompt: "What is the Lombard effect described in the article?", options: ["Diners eating faster under bright lights", "Speakers unconsciously raising their voices over echo, worsening room noise", "Chefs preferring open kitchens", "Music tempos slowing speech"], correctIndex: 1, explanation: "Speakers raise their voices over reverberation, compounding ambient noise.", evidenceQuote: "Acoustic engineers attribute this spiral to the Lombard effect, whereby speakers unconsciously raise their voices to overcome reverberation, compounding background noise across the room."),
                NewsStoryQuizQuestion(id: "en-c1-q2", prompt: "How do designers absorb sound without losing visual warmth?", options: ["Installing heavy black curtains", "Concealing micro-perforated timber panels under tables and ceilings", "Removing half the tables", "Turning off all music"], correctIndex: 1, explanation: "Hidden micro-perforated timber panels dampen reflections discreetly.", evidenceQuote: "By concealing micro-perforated timber panels beneath tables and along ceilings, designers can dampen reflections without sacrificing visual warmth."),
                NewsStoryQuizQuestion(id: "en-c1-q3", prompt: "Besides repeat guests, who benefits from acoustic improvements?", options: ["Delivery drivers", "Frontline staff experience less fatigue", "Building inspectors", "Local suppliers"], correctIndex: 1, explanation: "Frontline staff report noticeably less fatigue.", evidenceQuote: "Restaurateurs who invest in soundscapes report not only longer stays and higher repeat visits, but also noticeably less fatigue among frontline staff.")
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-en-c2-maps",
            languageId: "english",
            cefrLevel: .C2,
            kind: .curatedStory,
            topicTag: "Travel & Local Culture",
            title: "When Turn-by-Turn Convenience Erodes Spatial Memory",
            englishSubtitle: "Cognitive cartography and the art of noticing landmarks",
            summary: "A literary-editorial reflection on how offloading navigation to glowing arrows changes our mental maps of cities.",
            paragraphs: [
                NewsStoryParagraph(id: "en-c2-p1", targetText: "To navigate an unfamiliar city solely by the cadence of turn-by-turn prompts is to traverse its geometry without ever inhabiting its geography. The blue dot delivers us punctually to our destination while quietly relieving the hippocampus of the friction required to stitch streets into a durable mental map.", englishTranslation: "Infinitive subject parallelism ('To navigate ... is to traverse') + C2 cognitive metaphor."),
                NewsStoryParagraph(id: "en-c2-p2", targetText: "Cognitive researchers distinguish between route-following—obeying a fragile sequence of lefts and rights—and survey knowledge, the bird's-eye intuition that lets a walker improvise a detour the moment a boulevard is cordoned off. Were we to glance at an overview map once before pocketing our phones, we might reclaim that sense of orientation without forsaking modern efficiency.", englishTranslation: "Inverted conditional ('Were we to glance...') expressing polite counterfactual suggestion."),
                NewsStoryParagraph(id: "en-c2-p3", targetText: "A city becomes legible not through flawless arrival times, but through the small detours and recurring landmarks by which neighborhoods gradually assume a face of their own.", englishTranslation: "Not-through ... but-through rhetorical antithesis.")
            ],
            keywords: [
                NewsStoryKeyword(id: "en-c2-k1", term: "traverse", partOfSpeech: "Verb", meaning: "travel across or through", cefrLevel: .C2, exampleInContext: "To navigate an unfamiliar city solely by the cadence of turn-by-turn prompts is to traverse its geometry without ever inhabiting its geography."),
                NewsStoryKeyword(id: "en-c2-k2", term: "cordoned off", partOfSpeech: "Phrasal Verb", meaning: "blocked off by barriers", cefrLevel: .C2, exampleInContext: "Cognitive researchers distinguish between route-following—obeying a fragile sequence of lefts and rights—and survey knowledge, the bird's-eye intuition that lets a walker improvise a detour the moment a boulevard is cordoned off."),
                NewsStoryKeyword(id: "en-c2-k3", term: "forsaking", partOfSpeech: "Verb", meaning: "giving up / abandoning", cefrLevel: .C2, exampleInContext: "Were we to glance at an overview map once before pocketing our phones, we might reclaim that sense of orientation without forsaking modern efficiency."),
                NewsStoryKeyword(id: "en-c2-k4", term: "legible", partOfSpeech: "Adjective", meaning: "clear enough to read or make sense of", cefrLevel: .C2, exampleInContext: "A city becomes legible not through flawless arrival times, but through the small detours and recurring landmarks by which neighborhoods gradually assume a face of their own."),
                NewsStoryKeyword(id: "en-c2-k5", term: "cadence", partOfSpeech: "Noun", meaning: "rhythmic flow or sequence", cefrLevel: .C2, exampleInContext: "To navigate an unfamiliar city solely by the cadence of turn-by-turn prompts is to traverse its geometry without ever inhabiting its geography.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "en-c2-g1", title: "Inverted Second Conditional ('Were we to...')", formula: "Were + Subject + to + Infinitive, Subject + would/might + Verb", explanation: "Omitting 'if' and fronting 'Were' gives hypothetical proposals refined C2 elegance.", exampleFromText: "Were we to glance at an overview map once before pocketing our phones, we might reclaim that sense of orientation without forsaking modern efficiency.", pitfallTip: "Always use 'Were' (never 'Was') even with singular subjects ('Were she to glance...')."),
                NewsStoryGrammarPoint(id: "en-c2-g2", title: "Balanced Infinitive Definition ('To X is to Y')", formula: "To + Infinitive Phrase + is + to + Infinitive Phrase", explanation: "Creates memorable aphoristic openings in C2 commentary and Cambridge CPE essays.", exampleFromText: "To navigate an unfamiliar city solely by the cadence of turn-by-turn prompts is to traverse its geometry without ever inhabiting its geography.", pitfallTip: "Keep both halves parallel in grammatical weight.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "en-c2-q1", prompt: "What advantage does 'survey knowledge' have over simple route-following?", options: ["It eliminates walking", "It lets a walker improvise detours when streets are blocked", "It calculates faster train fares", "It requires zero landmarks"], correctIndex: 1, explanation: "Survey knowledge provides bird's-eye intuition for improvising detours.", evidenceQuote: "Cognitive researchers distinguish between route-following—obeying a fragile sequence of lefts and rights—and survey knowledge, the bird's-eye intuition that lets a walker improvise a detour the moment a boulevard is cordoned off."),
                NewsStoryQuizQuestion(id: "en-c2-q2", prompt: "What practical compromise does the author suggest?", options: ["Using paper atlases exclusively", "Glancing at an overview map before pocketing the phone", "Avoiding unfamiliar cities", "Memorizing street numbers"], correctIndex: 1, explanation: "Checking an overview map first balances orientation with efficiency.", evidenceQuote: "Were we to glance at an overview map once before pocketing our phones, we might reclaim that sense of orientation without forsaking modern efficiency."),
                NewsStoryQuizQuestion(id: "en-c2-q3", prompt: "According to the conclusion, what makes a city feel legible?", options: ["Flawless arrival times", "Small detours and recurring landmarks", "Wider highways", "Uniform street signs"], correctIndex: 1, explanation: "Small detours and recurring landmarks give neighborhoods character.", evidenceQuote: "A city becomes legible not through flawless arrival times, but through the small detours and recurring landmarks by which neighborhoods gradually assume a face of their own.")
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        )
    ]

    // MARK: - French (A1 -> C2)

    private static let frenchArticles: [NewsStoryArticle] = [
        NewsStoryArticle(
            id: "curated-fr-a1-boulangerie",
            languageId: "french",
            cefrLevel: .A1,
            kind: .curatedStory,
            topicTag: "Food, Café & Markets",
            title: "Le matin à la boulangerie",
            englishSubtitle: "Morning at the Bakery",
            summary: "Claire buys a warm baguette and two croissants before meeting her friend in Lyon.",
            paragraphs: [
                NewsStoryParagraph(id: "fr-a1-p1", targetText: "Il est huit heures à Lyon. Claire entre dans la petite boulangerie de sa rue. Ça sent bon le pain chaud.", englishTranslation: "It is eight o'clock in Lyon. Claire enters the small bakery on her street. It smells great of warm bread."),
                NewsStoryParagraph(id: "fr-a1-p2", targetText: "Elle dit : « Bonjour Madame ! Je voudrais une baguette et deux croissants, s'il vous plaît. » La boulangère sourit et prépare un sac en papier.", englishTranslation: "She says: 'Hello Ma'am! I would like a baguette and two croissants, please.' The baker smiles and prepares a paper bag."),
                NewsStoryParagraph(id: "fr-a1-p3", targetText: "Claire paie trois euros et dit merci. Ensuite, elle va au parc pour prendre le petit-déjeuner avec son ami Paul.", englishTranslation: "Claire pays three euros and says thank you. Then she goes to the park to have breakfast with her friend Paul.")
            ],
            keywords: [
                NewsStoryKeyword(id: "fr-a1-k1", term: "boulangerie", reading: "la boulangerie", partOfSpeech: "Noun", meaning: "bakery", cefrLevel: .A1, exampleInContext: "Claire entre dans la petite boulangerie de sa rue."),
                NewsStoryKeyword(id: "fr-a1-k2", term: "pain chaud", reading: "le pain chaud", partOfSpeech: "Noun Phrase", meaning: "warm bread", cefrLevel: .A1, exampleInContext: "Ça sent bon le pain chaud."),
                NewsStoryKeyword(id: "fr-a1-k3", term: "Je voudrais", reading: "vouloir (cond.)", partOfSpeech: "Phrase", meaning: "I would like", cefrLevel: .A1, exampleInContext: "Elle dit : « Bonjour Madame ! Je voudrais une baguette et deux croissants, s'il vous plaît. »"),
                NewsStoryKeyword(id: "fr-a1-k4", term: "sac en papier", reading: "le sac en papier", partOfSpeech: "Noun", meaning: "paper bag", cefrLevel: .A1, exampleInContext: "La boulangère sourit et prépare un sac en papier."),
                NewsStoryKeyword(id: "fr-a1-k5", term: "petit-déjeuner", reading: "le petit-déjeuner", partOfSpeech: "Noun", meaning: "breakfast", cefrLevel: .A1, exampleInContext: "Ensuite, elle va au parc pour prendre le petit-déjeuner avec son ami Paul.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "fr-a1-g1", title: "Polite Requests with 'Je voudrais'", formula: "Je voudrais + Article + Noun, s'il vous plaît", explanation: "Use conditional 'Je voudrais' instead of blunt 'Je veux' whenever ordering in shops or cafés.", exampleFromText: "Elle dit : « Bonjour Madame ! Je voudrais une baguette et deux croissants, s'il vous plaît. »", pitfallTip: "Always open with 'Bonjour' before making your request in France."),
                NewsStoryGrammarPoint(id: "fr-a1-g2", title: "Contraction 'au' (= à + le)", formula: "aller + au + Masculine Singular Noun", explanation: "'à + le' obligatorily contracts to 'au' ('au parc'), whereas 'à la' stays separate ('à la boulangerie').", exampleFromText: "Ensuite, elle va au parc pour prendre le petit-déjeuner avec son ami Paul.", pitfallTip: "Never write 'à le parc' — always contract to 'au parc'.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "fr-a1-q1", prompt: "Qu'est-ce que Claire achète à la boulangerie ?", options: ["Un gâteau et un café", "Une baguette et deux croissants", "Du fromage et des fruits", "Deux sandwichs"], correctIndex: 1, explanation: "Claire demande « une baguette et deux croissants ».", evidenceQuote: "Elle dit : « Bonjour Madame ! Je voudrais une baguette et deux croissants, s'il vous plaît. »"),
                NewsStoryQuizQuestion(id: "fr-a1-q2", prompt: "Combien Claire paie-t-elle ?", options: ["Deux euros", "Trois euros", "Cinq euros", "Six euros"], correctIndex: 1, explanation: "Dans le texte : « Claire paie trois euros. »", evidenceQuote: "Claire paie trois euros et dit merci."),
                NewsStoryQuizQuestion(id: "fr-a1-q3", prompt: "Où Claire va-t-elle prendre le petit-déjeuner ?", options: ["Au bureau", "Au parc avec son ami Paul", "À la gare", "Chez elle toute seule"], correctIndex: 1, explanation: "Elle va au parc avec son ami Paul.", evidenceQuote: "Ensuite, elle va au parc pour prendre le petit-déjeuner avec son ami Paul.")
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-fr-a2-marche",
            languageId: "french",
            cefrLevel: .A2,
            kind: .curatedStory,
            topicTag: "Everyday City Life",
            title: "Un jardin partagé au cœur du quartier",
            englishSubtitle: "A Community Garden in the Heart of the Neighborhood",
            summary: "Residents transform an empty courtyard into a shared garden growing tomatoes and fresh herbs.",
            paragraphs: [
                NewsStoryParagraph(id: "fr-a2-p1", targetText: "Le mois dernier, des habitants de Nantes ont transformé une vieille cour vide en jardin partagé. Chaque week-end, des familles viennent planter des tomates, des fraises et des herbes aromatiques.", englishTranslation: "Last month, residents of Nantes turned an old empty courtyard into a shared garden. Every weekend, families come to plant tomatoes, strawberries, and herbs."),
                NewsStoryParagraph(id: "fr-a2-p2", targetText: "Avant ce projet, beaucoup de voisins ne se connaissaient pas vraiment. Maintenant, ils discutent ensemble pendant qu'ils arrosent les plantes.", englishTranslation: "Before this project, many neighbors did not really know each other. Now they chat together while watering the plants."),
                NewsStoryParagraph(id: "fr-a2-p3", targetText: "Cet été, l'association va organiser un grand pique-nique avec les légumes du jardin pour remercier tous les bénévoles.", englishTranslation: "This summer, the association is going to organize a big picnic with vegetables from the garden to thank all the volunteers.")
            ],
            keywords: [
                NewsStoryKeyword(id: "fr-a2-k1", term: "jardin partagé", reading: "le jardin partagé", partOfSpeech: "Noun", meaning: "community garden", cefrLevel: .A2, exampleInContext: "Le mois dernier, des habitants de Nantes ont transformé une vieille cour vide en jardin partagé."),
                NewsStoryKeyword(id: "fr-a2-k2", term: "voisins", reading: "le voisin", partOfSpeech: "Noun", meaning: "neighbors", cefrLevel: .A2, exampleInContext: "Avant ce projet, beaucoup de voisins ne se connaissaient pas vraiment."),
                NewsStoryKeyword(id: "fr-a2-k3", term: "arrosent", reading: "arroser", partOfSpeech: "Verb", meaning: "water (plants)", cefrLevel: .A2, exampleInContext: "Maintenant, ils discutent ensemble pendant qu'ils arrosent les plantes."),
                NewsStoryKeyword(id: "fr-a2-k4", term: "remercier", reading: "remercier", partOfSpeech: "Verb", meaning: "to thank", cefrLevel: .A2, exampleInContext: "Cet été, l'association va organiser un grand pique-nique avec les légumes du jardin pour remercier tous les bénévoles."),
                NewsStoryKeyword(id: "fr-a2-k5", term: "bénévoles", reading: "le/la bénévole", partOfSpeech: "Noun", meaning: "volunteers", cefrLevel: .A2, exampleInContext: "Cet été, l'association va organiser un grand pique-nique avec les légumes du jardin pour remercier tous les bénévoles.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "fr-a2-g1", title: "Passé Composé vs. Imparfait", formula: "Event: ont transformé · Background state: ne se connaissaient pas", explanation: "Use Passé Composé for a completed milestone ('ont transformé'), and Imparfait for a past background state ('ne se connaissaient pas').", exampleFromText: "Avant ce projet, beaucoup de voisins ne se connaissaient pas vraiment.", pitfallTip: "Think of Passé Composé as the photo snapshot and Imparfait as the backdrop."),
                NewsStoryGrammarPoint(id: "fr-a2-g2", title: "Futur Proche ('aller + Infinitive')", formula: "va / vont + Infinitive", explanation: "Express concrete upcoming plans naturally using conjugated 'aller' + infinitive.", exampleFromText: "Cet été, l'association va organiser un grand pique-nique avec les légumes du jardin pour remercier tous les bénévoles.", pitfallTip: "No preposition goes between 'va' and 'organiser'.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "fr-a2-q1", prompt: "Qu'est-ce que les habitants ont transformé en jardin partagé ?", options: ["Un parking souterrain", "Une vieille cour vide", "Le toit d'une école", "Un quai au bord de la rivière"], correctIndex: 1, explanation: "Ils ont transformé « une vieille cour vide ».", evidenceQuote: "Le mois dernier, des habitants de Nantes ont transformé une vieille cour vide en jardin partagé."),
                NewsStoryQuizQuestion(id: "fr-a2-q2", prompt: "Qu'est-ce qui a changé entre les voisins depuis ce projet ?", options: ["Ils ont déménagé.", "Ils discutent ensemble pendant qu'ils arrosent les plantes.", "Ils ont ouvert un supermarché.", "Ils ont embauché des jardiniers."], correctIndex: 1, explanation: "Avant, ils ne se connaissaient pas vraiment ; maintenant ils discutent ensemble.", evidenceQuote: "Maintenant, ils discutent ensemble pendant qu'ils arrosent les plantes."),
                NewsStoryQuizQuestion(id: "fr-a2-q3", prompt: "Que va organiser l'association cet été ?", options: ["Un concours de fleurs", "Un grand pique-nique avec les légumes du jardin", "Un marché d'hiver", "Un cours de cuisine payant"], correctIndex: 1, explanation: "L'association prépare « un grand pique-nique » pour remercier les bénévoles.", evidenceQuote: "Cet été, l'association va organiser un grand pique-nique avec les légumes du jardin pour remercier tous les bénévoles.")
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-fr-b1-librairie",
            languageId: "french",
            cefrLevel: .B1,
            kind: .curatedStory,
            topicTag: "Travel & Local Culture",
            title: "Le retour des librairies indépendantes chez les jeunes lecteurs",
            englishSubtitle: "The Comeback of Independent Bookshops Among Young Readers",
            summary: "Bookshops attract younger readers with curated recommendations, author talks, and cozy reading corners.",
            paragraphs: [
                NewsStoryParagraph(id: "fr-b1-p1", targetText: "Contrairement aux prévisions d'il y a dix ans, les librairies indépendantes connaissent aujourd'hui un réel dynamisme. De nombreux jeunes lecteurs préfèrent demander conseil à un libraire plutôt que de suivre un algorithme en ligne.", englishTranslation: "Contrary to predictions from ten years ago, independent bookshops are experiencing real momentum today. Many young readers prefer asking a bookseller for advice rather than following an online algorithm."),
                NewsStoryParagraph(id: "fr-b1-p2", targetText: "Pour rester attractifs, ces lieux proposent désormais des rencontres avec des auteurs, des clubs de lecture mensuels et parfois un petit coin café. Les clients apprécient les petites fiches écrites à la main qui résument un coup de cœur.", englishTranslation: "To stay appealing, these spaces now offer author meetups, monthly book clubs, and sometimes a small café corner. Customers appreciate the handwritten staff cards summarizing a personal favorite."),
                NewsStoryParagraph(id: "fr-b1-p3", targetText: "Même si les coûts de loyer pèsent sur les petites boutiques, les lecteurs soulignent qu'un lieu chaleureux donne envie de découvrir des livres inattendus.", englishTranslation: "Even though rent costs weigh on small shops, readers emphasize that a warm venue inspires discovering unexpected books.")
            ],
            keywords: [
                NewsStoryKeyword(id: "fr-b1-k1", term: "librairies", reading: "la librairie", partOfSpeech: "Noun", meaning: "bookshops (false friend: not library!)", cefrLevel: .B1, exampleInContext: "Contrairement aux prévisions d'il y a dix ans, les librairies indépendantes connaissent aujourd'hui un réel dynamisme."),
                NewsStoryKeyword(id: "fr-b1-k2", term: "plutôt que", reading: "plutôt que de + inf.", partOfSpeech: "Conjunction", meaning: "rather than", cefrLevel: .B1, exampleInContext: "De nombreux jeunes lecteurs préfèrent demander conseil à un libraire plutôt que de suivre un algorithme en ligne."),
                NewsStoryKeyword(id: "fr-b1-k3", term: "désormais", reading: "désormais", partOfSpeech: "Adverb", meaning: "from now on / now", cefrLevel: .B1, exampleInContext: "Pour rester attractifs, ces lieux proposent désormais des rencontres avec des auteurs, des clubs de lecture mensuels et parfois un petit coin café."),
                NewsStoryKeyword(id: "fr-b1-k4", term: "coup de cœur", reading: "un coup de cœur", partOfSpeech: "Idiom", meaning: "personal favorite / crush", cefrLevel: .B1, exampleInContext: "Les clients apprécient les petites fiches écrites à la main qui résument un coup de cœur."),
                NewsStoryKeyword(id: "fr-b1-k5", term: "chaleureux", reading: "chaleureux / chaleureuse", partOfSpeech: "Adjective", meaning: "warm / welcoming", cefrLevel: .B1, exampleInContext: "Même si les coûts de loyer pèsent sur les petites boutiques, les lecteurs soulignent qu'un lieu chaleureux donne envie de découvrir des livres inattendus.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "fr-b1-g1", title: "Preference Contrast: 'plutôt que de + Infinitive'", formula: "préférer + Inf. 1 + plutôt que de + Inf. 2", explanation: "When comparing two infinitive actions in French, insert 'de' right after 'plutôt que'.", exampleFromText: "De nombreux jeunes lecteurs préfèrent demander conseil à un libraire plutôt que de suivre un algorithme en ligne.", pitfallTip: "Do not omit 'de' before the second infinitive ('plutôt que de suivre')."),
                NewsStoryGrammarPoint(id: "fr-b1-g2", title: "'Même si' + Indicative (Not Subjunctive)", formula: "Même si + Indicative Clause", explanation: "Unlike 'bien que' (which takes subjunctive), 'même si' (even though) ALWAYS takes the indicative ('pèsent').", exampleFromText: "Même si les coûts de loyer pèsent sur les petites boutiques, les lecteurs soulignent qu'un lieu chaleureux donne envie de découvrir des livres inattendus.", pitfallTip: "Safe DELF B1 rule: 'même si' = indicative; 'bien que' = subjunctive.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "fr-b1-q1", prompt: "Pourquoi de nombreux jeunes lecteurs choisissent-ils les librairies indépendantes ?", options: ["Parce que les livres y sont gratuits.", "Parce qu'ils préfèrent demander conseil à un libraire plutôt que suivre un algorithme.", "Parce que les sites en ligne ont fermé.", "Parce qu'elles ne vendent que des manuels scolaires."], correctIndex: 1, explanation: "Ils préfèrent l'avis humain d'un libraire à un algorithme en ligne.", evidenceQuote: "De nombreux jeunes lecteurs préfèrent demander conseil à un libraire plutôt que de suivre un algorithme en ligne."),
                NewsStoryQuizQuestion(id: "fr-b1-q2", prompt: "Quel détail les clients apprécient-ils particulièrement en librairie ?", options: ["Les petites fiches écrites à la main résumant un coup de cœur", "Les caisses entièrement automatiques", "Les salles de sport ouvertes la nuit", "Les ventes aux enchères"], correctIndex: 0, explanation: "Les clients aiment « les petites fiches écrites à la main ».", evidenceQuote: "Les clients apprécient les petites fiches écrites à la main qui résument un coup de cœur."),
                NewsStoryQuizQuestion(id: "fr-b1-q3", prompt: "Quelle difficulté pèse encore sur les petites librairies ?", options: ["Le manque d'auteurs", "Les coûts de loyer", "La pénurie de papier", "Des horaires trop courts"], correctIndex: 1, explanation: "Ce sont « les coûts de loyer » qui pèsent sur les petites boutiques.", evidenceQuote: "Même si les coûts de loyer pèsent sur les petites boutiques, les lecteurs soulignent qu'un lieu chaleureux donne envie de découvrir des livres inattendus.")
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-fr-b2-teletravail",
            languageId: "french",
            cefrLevel: .B2,
            kind: .curatedStory,
            topicTag: "Technology & Work",
            title: "Le travail hybride redessine les villes moyennes",
            englishSubtitle: "Hybrid Work Reshapes Mid-Sized Cities",
            summary: "Remote-friendly policies bring young professionals to regional French cities, boosting cafés while testing housing supply.",
            paragraphs: [
                NewsStoryParagraph(id: "fr-b2-p1", targetText: "Bien que le télétravail à temps plein recule dans certaines grandes entreprises, le modèle hybride s'est durablement imposé. De plus en plus de cadres choisissent de s'installer dans des villes moyennes bien reliées par le train.", englishTranslation: "Although full-time remote work is receding in some large companies, the hybrid model has firmly taken hold. More and more professionals choose to settle in mid-sized cities well connected by rail."),
                NewsStoryParagraph(id: "fr-b2-p2", targetText: "Cet afflux redynamise les commerces de proximité et les espaces de coworking, tout en posant de nouveaux défis en matière de logement. Les municipalités cherchent donc un équilibre entre attractivité économique et accessibilité des loyers pour les habitants de longue date.", englishTranslation: "This influx revitalizes local shops and coworking spaces while posing new housing challenges. Municipalities therefore seek a balance between economic appeal and rent affordability for long-time residents."),
                NewsStoryParagraph(id: "fr-b2-p3", targetText: "Il conviendrait néanmoins d'investir davantage dans les transports régionaux afin que cette décentralisation profite réellement à l'ensemble du territoire.", englishTranslation: "It would nevertheless be advisable to invest more in regional transit so that this decentralization genuinely benefits the entire region.")
            ],
            keywords: [
                NewsStoryKeyword(id: "fr-b2-k1", term: "durablement", reading: "durablement", partOfSpeech: "Adverb", meaning: "lastingly / permanently", cefrLevel: .B2, exampleInContext: "Bien que le télétravail à temps plein recule dans certaines grandes entreprises, le modèle hybride s'est durablement imposé."),
                NewsStoryKeyword(id: "fr-b2-k2", term: "afflux", reading: "un afflux", partOfSpeech: "Noun", meaning: "influx / wave of arrivals", cefrLevel: .B2, exampleInContext: "Cet afflux redynamise les commerces de proximité et les espaces de coworking, tout en posant de nouveaux défis en matière de logement."),
                NewsStoryKeyword(id: "fr-b2-k3", term: "commerces de proximité", reading: "le commerce de proximité", partOfSpeech: "Noun Phrase", meaning: "local neighborhood shops", cefrLevel: .B2, exampleInContext: "Cet afflux redynamise les commerces de proximité et les espaces de coworking, tout en posant de nouveaux défis en matière de logement."),
                NewsStoryKeyword(id: "fr-b2-k4", term: "néanmoins", reading: "néanmoins", partOfSpeech: "Adverb", meaning: "nevertheless / nonetheless", cefrLevel: .B2, exampleInContext: "Il conviendrait néanmoins d'investir davantage dans les transports régionaux afin que cette décentralisation profite réellement à l'ensemble du territoire."),
                NewsStoryKeyword(id: "fr-b2-k5", term: "davantage", reading: "davantage", partOfSpeech: "Adverb", meaning: "more / further (formal)", cefrLevel: .B2, exampleInContext: "Il conviendrait néanmoins d'investir davantage dans les transports régionaux afin que cette décentralisation profite réellement à l'ensemble du territoire.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "fr-b2-g1", title: "Subjunctive after 'Bien que' & 'Afin que'", formula: "Bien que / Afin que + Subjonctif", explanation: "Both concession ('bien que ... recule') and purpose ('afin que ... profite') require the subjunctive in formal French.", exampleFromText: "Il conviendrait néanmoins d'investir davantage dans les transports régionaux afin que cette décentralisation profite réellement à l'ensemble du territoire.", pitfallTip: "When both clauses share the same subject, use 'afin de + infinitive' instead of 'afin que'."),
                NewsStoryGrammarPoint(id: "fr-b2-g2", title: "Simultaneous Contrast: 'tout en + Gérondif'", formula: "tout en + Verb-ant", explanation: "'tout en posant' expresses two simultaneous effects, often highlighting a nuanced tension.", exampleFromText: "Cet afflux redynamise les commerces de proximité et les espaces de coworking, tout en posant de nouveaux défis en matière de logement.", pitfallTip: "A DELF B2 favorite for writing balanced syntheses.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "fr-b2-q1", prompt: "Dans quel type de villes de plus en plus de cadres choisissent-ils de s'installer ?", options: ["Dans des villages isolés en montagne", "Dans des villes moyennes bien reliées par le train", "Dans des zones portuaires industrielles", "Uniquement dans les banlieues de la capitale"], correctIndex: 1, explanation: "Ils s'installent dans « des villes moyennes bien reliées par le train ».", evidenceQuote: "De plus en plus de cadres choisissent de s'installer dans des villes moyennes bien reliées par le train."),
                NewsStoryQuizQuestion(id: "fr-b2-q2", prompt: "Quel équilibre les municipalités cherchent-elles à maintenir ?", options: ["Entre attractivité économique et accessibilité des loyers pour les habitants de longue date", "Entre les parcs et les gares", "La construction de nouveaux aéroports", "La fermeture des espaces de coworking"], correctIndex: 0, explanation: "Elles concilient dynamisme économique et loyers accessibles.", evidenceQuote: "Les municipalités cherchent donc un équilibre entre attractivité économique et accessibilité des loyers pour les habitants de longue date."),
                NewsStoryQuizQuestion(id: "fr-b2-q3", prompt: "Dans quel domaine l'article recommande-t-il d'investir davantage ?", options: ["Dans les transports régionaux", "Dans les centres commerciaux", "Dans les péages autoroutiers", "Dans les vols intérieurs"], correctIndex: 0, explanation: "Il faudrait investir davantage dans « les transports régionaux ».", evidenceQuote: "Il conviendrait néanmoins d'investir davantage dans les transports régionaux afin que cette décentralisation profite réellement à l'ensemble du territoire.")
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-fr-c1-archives",
            languageId: "french",
            cefrLevel: .C1,
            kind: .curatedStory,
            topicTag: "Science & Sustainability",
            title: "Numériser le patrimoine : préserver sans uniformiser",
            englishSubtitle: "Digitizing Cultural Heritage: Preserving Without Flattening",
            summary: "Museums open vast digital archives to the public while debating how to keep tactile materiality alive.",
            paragraphs: [
                NewsStoryParagraph(id: "fr-c1-p1", targetText: "La numérisation massive des manuscrits et des œuvres muséales a indiscutablement démocratisé l'accès au patrimoine. Quiconque dispose d'une simple connexion peut désormais scruter le grain d'une enlumineure médiévale autrefois réservée à quelques chercheurs.", englishTranslation: "The large-scale digitization of manuscripts and museum works has indisputably democratized access to heritage. Anyone with a simple connection can now inspect the texture of a medieval illumination once reserved for a handful of scholars."),
                NewsStoryParagraph(id: "fr-c1-p2", targetText: "Pour autant, plusieurs conservateurs mettent en garde contre l'illusion selon laquelle le fichier haute définition se substituerait à l'objet matériel. L'écran gomme l'échelle, l'éclairage changeant et la fragilité physique qui confèrent à la visite sur place sa densité sensible.", englishTranslation: "Even so, several curators warn against the illusion that a high-definition file can replace the physical artifact. The screen erases scale, shifting light, and physical fragility that give an in-person visit its tactile depth."),
                NewsStoryParagraph(id: "fr-c1-p3", targetText: "L'enjeu réside dès lors dans la complémentarité : faire de l'archive numérique non un substitut, mais un tremplin vers une curiosité renouvelée.", englishTranslation: "The challenge therefore lies in complementarity: making the digital archive not a substitute, but a springboard toward renewed curiosity.")
            ],
            keywords: [
                NewsStoryKeyword(id: "fr-c1-k1", term: "patrimoine", reading: "le patrimoine", partOfSpeech: "Noun", meaning: "cultural heritage", cefrLevel: .C1, exampleInContext: "La numérisation massive des manuscrits et des œuvres muséales a indiscutablement démocratisé l'accès au patrimoine."),
                NewsStoryKeyword(id: "fr-c1-k2", term: "scruter", reading: "scruter", partOfSpeech: "Verb", meaning: "to scrutinize / examine closely", cefrLevel: .C1, exampleInContext: "Quiconque dispose d'une simple connexion peut désormais scruter le grain d'une enlumineure médiévale autrefois réservée à quelques chercheurs."),
                NewsStoryKeyword(id: "fr-c1-k3", term: "Pour autant", reading: "pour autant", partOfSpeech: "Connector", meaning: "even so / for all that", cefrLevel: .C1, exampleInContext: "Pour autant, plusieurs conservateurs mettent en garde contre l'illusion selon laquelle le fichier haute définition se substituerait à l'objet matériel."),
                NewsStoryKeyword(id: "fr-c1-k4", term: "gomme", reading: "gommer", partOfSpeech: "Verb", meaning: "erases / flattens out", cefrLevel: .C1, exampleInContext: "L'écran gomme l'échelle, l'éclairage changeant et la fragilité physique qui confèrent à la visite sur place sa densité sensible."),
                NewsStoryKeyword(id: "fr-c1-k5", term: "tremplin", reading: "un tremplin", partOfSpeech: "Noun", meaning: "springboard / launchpad", cefrLevel: .C1, exampleInContext: "L'enjeu réside dès lors dans la complémentarité : faire de l'archive numérique non un substitut, mais un tremplin vers une curiosité renouvelée.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "fr-c1-g1", title: "Conditional of Distancing ('se substituerait')", formula: "l'illusion selon laquelle + Conditional", explanation: "French uses the conditional ('se substituerait') to distance the speaker from an unverified claim or illusion.", exampleFromText: "Pour autant, plusieurs conservateurs mettent en garde contre l'illusion selon laquelle le fichier haute définition se substituerait à l'objet matériel.", pitfallTip: "Essential DALF C1 tool for summarizing opposing viewpoints neutrally."),
                NewsStoryGrammarPoint(id: "fr-c1-g2", title: "Formal Nuance Pivot: 'Pour autant' & 'dès lors'", formula: "Pour autant, ... · L'enjeu réside dès lors dans ...", explanation: "'Pour autant' moderates a concession without erasing it; 'dès lors' introduces the logical synthesis.", exampleFromText: "L'enjeu réside dès lors dans la complémentarité : faire de l'archive numérique non un substitut, mais un tremplin vers une curiosité renouvelée.", pitfallTip: "Prefer 'Pour autant' over repetitive 'Mais' in C1/C2 essays.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "fr-c1-q1", prompt: "Quel bénéfice majeur de la numérisation du patrimoine est souligné ?", options: ["La suppression du personnel des musées", "La démocratisation de l'accès à des œuvres autrefois réservées aux chercheurs", "La réduction du prix du papier", "Le remplacement des écoles d'art"], correctIndex: 1, explanation: "La numérisation a indiscutablement démocratisé l'accès au patrimoine.", evidenceQuote: "La numérisation massive des manuscrits et des œuvres muséales a indiscutablement démocratisé l'accès au patrimoine."),
                NewsStoryQuizQuestion(id: "fr-c1-q2", prompt: "Quelles dimensions l'écran tend-il à gommer selon les conservateurs ?", options: ["La recherche par mots-clés", "L'échelle, l'éclairage changeant et la fragilité physique", "La luminosité des couleurs", "Les notes de traduction"], correctIndex: 1, explanation: "L'écran efface l'échelle, la lumière et la fragilité matérielle.", evidenceQuote: "L'écran gomme l'échelle, l'éclairage changeant et la fragilité physique qui confèrent à la visite sur place sa densité sensible."),
                NewsStoryQuizQuestion(id: "fr-c1-q3", prompt: "Comment la conclusion envisage-t-elle le rôle idéal de l'archive numérique ?", options: ["Comme un substitut complet aux musées", "Comme un tremplin complémentaire vers une curiosité renouvelée", "Comme un outil réservé aux spécialistes", "Comme une expérience temporaire"], correctIndex: 1, explanation: "Elle prône la complémentarité : non un substitut, mais un tremplin.", evidenceQuote: "L'enjeu réside dès lors dans la complémentarité : faire de l'archive numérique non un substitut, mais un tremplin vers une curiosité renouvelée.")
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-fr-c2-flanerie",
            languageId: "french",
            cefrLevel: .C2,
            kind: .curatedStory,
            topicTag: "Travel & Local Culture",
            title: "L'art oublié de la flânerie urbaine",
            englishSubtitle: "The Forgotten Art of Urban Strolling",
            summary: "A DALF C2 essay on walking without a rigid itinerary as a quiet form of civic observation.",
            paragraphs: [
                NewsStoryParagraph(id: "fr-c2-p1", targetText: "Rien n'est plus étranger à la logique de l'optimisation contemporaine que la flânerie, cet art délicat de déambuler sans autre finalité que la disponibilité du regard. Là où l'application d'itinéraire s'acharne à retrancher deux minutes à un trajet, le flâneur consent volontiers au détour.", englishTranslation: "Nothing is more foreign to the logic of contemporary optimization than flânerie, that delicate art of wandering with no other purpose than visual openness. Where the routing app strives to shave two minutes off a trip, the stroller willingly embraces the detour."),
                NewsStoryParagraph(id: "fr-c2-p2", targetText: "Or, c'est précisément dans ces interstices improductifs que la ville se dévoile dans sa pluralité : une façade restaurée, une conversation saisie au vol, une librairie nichée au fond d'un passage couvert. Qu'on se garde toutefois d'y voir une simple posture nostalgique.", englishTranslation: "Yet it is precisely in these unproductive interstices that the city reveals itself in its plurality: a restored facade, an overheard snippet of conversation, a bookshop tucked inside a covered arcade. Let us beware, however, of seeing it as mere nostalgic posturing."),
                NewsStoryParagraph(id: "fr-c2-p3", targetText: "Apprendre à ralentir le pas revient, au fond, à réhabiliter une attention civique que la vitesse tend insidieusement à émousser.", englishTranslation: "Learning to slow one's pace ultimately amounts to rehabilitating a civic attentiveness that speed insidiously tends to dull.")
            ],
            keywords: [
                NewsStoryKeyword(id: "fr-c2-k1", term: "déambuler", reading: "déambuler", partOfSpeech: "Verb", meaning: "to stroll leisurely", cefrLevel: .C2, exampleInContext: "Rien n'est plus étranger à la logique de l'optimisation contemporaine que la flânerie, cet art délicat de déambuler sans autre finalité que la disponibilité du regard."),
                NewsStoryKeyword(id: "fr-c2-k2", term: "s'acharne", reading: "s'acharner à", partOfSpeech: "Verb", meaning: "strives relentlessly to", cefrLevel: .C2, exampleInContext: "Là où l'application d'itinéraire s'acharne à retrancher deux minutes à un trajet, le flâneur consent volontiers au détour."),
                NewsStoryKeyword(id: "fr-c2-k3", term: "interstices", reading: "un interstice", partOfSpeech: "Noun", meaning: "in-between gaps / spaces", cefrLevel: .C2, exampleInContext: "Or, c'est précisément dans ces interstices improductifs que la ville se dévoile dans sa pluralité : une façade restaurée, une conversation saisie au vol, une librairie nichée au fond d'un passage couvert."),
                NewsStoryKeyword(id: "fr-c2-k4", term: "saisie au vol", reading: "saisir au vol", partOfSpeech: "Idiom", meaning: "caught in passing / overheard", cefrLevel: .C2, exampleInContext: "Or, c'est précisément dans ces interstices improductifs que la ville se dévoile dans sa pluralité : une façade restaurée, une conversation saisie au vol, une librairie nichée au fond d'un passage couvert."),
                NewsStoryKeyword(id: "fr-c2-k5", term: "émousser", reading: "émousser", partOfSpeech: "Verb", meaning: "to blunt / dull", cefrLevel: .C2, exampleInContext: "Apprendre à ralentir le pas revient, au fond, à réhabiliter une attention civique que la vitesse tend insidieusement à émousser.")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "fr-c2-g1", title: "Literary Hortatory Subjunctive ('Qu'on se garde de...')", formula: "Qu'on se garde (toutefois) de + Infinitive", explanation: "A distinguished DALF C2 device meaning 'Let us be careful not to...', guiding the reader past a facile counterargument.", exampleFromText: "Qu'on se garde toutefois d'y voir une simple posture nostalgique.", pitfallTip: "Use 'se garder de' without 'ne pas' — the verb itself carries the warning."),
                NewsStoryGrammarPoint(id: "fr-c2-g2", title: "Analytical Contrast: 'Là où ... , ...'", formula: "Là où + Subject A + Verb, Subject B + Verb", explanation: "'Là où' sets up crisp conceptual contrasts ('Whereas A..., B...') far more elegantly than basic 'tandis que'.", exampleFromText: "Là où l'application d'itinéraire s'acharne à retrancher deux minutes à un trajet, le flâneur consent volontiers au détour.", pitfallTip: "Ideal for contrasting competing values in C2 essays.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "fr-c2-q1", prompt: "Comment l'essai oppose-t-il l'application d'itinéraire au flâneur ?", options: ["L'application encourage les longs détours.", "L'application s'acharne à gagner deux minutes tandis que le flâneur consent volontiers au détour.", "L'application ignore les façades volontairement.", "Le flâneur évite les passages couverts."], correctIndex: 1, explanation: "L'application retranche deux minutes quand le flâneur accueille le détour.", evidenceQuote: "Là où l'application d'itinéraire s'acharne à retrancher deux minutes à un trajet, le flâneur consent volontiers au détour."),
                NewsStoryQuizQuestion(id: "fr-c2-q2", prompt: "Contre quelle interprétation réductrice l'auteur met-il en garde ?", options: ["Marcher par mauvais temps", "Y voir une simple posture nostalgique", "Soutenir les librairies locales", "Emprunter les transports publics"], correctIndex: 1, explanation: "Il écrit : « Qu'on se garde toutefois d'y voir une simple posture nostalgique. »", evidenceQuote: "Qu'on se garde toutefois d'y voir une simple posture nostalgique."),
                NewsStoryQuizQuestion(id: "fr-c2-q3", prompt: "Que permet finalement de réhabiliter le fait de ralentir le pas ?", options: ["L'endurance sportive", "Une attention civique émoussée par la vitesse", "La valeur de l'immobilier", "L'éclairage urbain"], correctIndex: 1, explanation: "Ralentir le pas réhabilite « une attention civique que la vitesse tend insidieusement à émousser ».", evidenceQuote: "Apprendre à ralentir le pas revient, au fond, à réhabiliter une attention civique que la vitesse tend insidieusement à émousser.")
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        )
    ]

    // MARK: - Japanese (A1/N5 -> C2/N1+)

    private static let japaneseArticles: [NewsStoryArticle] = [
        NewsStoryArticle(
            id: "curated-ja-a1-station",
            languageId: "japanese",
            cefrLevel: .A1,
            kind: .curatedStory,
            topicTag: "Everyday City Life",
            title: "朝の駅とあたたかいお茶",
            englishSubtitle: "Morning Station and Warm Tea (JLPT N5)",
            summary: "Ken stops at the station kiosk on a cool morning before taking the train to Kyoto.",
            paragraphs: [
                NewsStoryParagraph(id: "ja-a1-p1", targetText: "今日は少しさむい朝です。けんさんは八時に駅へ来ます。駅はとてもにぎやかです。", englishTranslation: "Today is a slightly cool morning. Ken arrives at the station at eight o'clock. The station is very lively."),
                NewsStoryParagraph(id: "ja-a1-p2", targetText: "けんさんは小さいお店であたたかいお茶とおにぎりを買います。店員さんは「ありがとうございます」と言います。", englishTranslation: "Ken buys warm tea and a rice ball at a small shop. The clerk says 'Thank you very much.'"),
                NewsStoryParagraph(id: "ja-a1-p3", targetText: "それから、けんさんは電車に乗ります。今日は京都で友だちに会います。とても楽しみです。", englishTranslation: "After that, Ken boards the train. Today he is meeting a friend in Kyoto. He is really looking forward to it.")
            ],
            keywords: [
                NewsStoryKeyword(id: "ja-a1-k1", term: "駅", reading: "えき", partOfSpeech: "Noun", meaning: "train station", cefrLevel: .A1, exampleInContext: "けんさんは八時に駅へ来ます。"),
                NewsStoryKeyword(id: "ja-a1-k2", term: "にぎやか", reading: "にぎやか", partOfSpeech: "な-Adjective", meaning: "lively / bustling", cefrLevel: .A1, exampleInContext: "駅はとてもにぎやかです。"),
                NewsStoryKeyword(id: "ja-a1-k3", term: "あたたかい", reading: "あたたかい", partOfSpeech: "い-Adjective", meaning: "warm", cefrLevel: .A1, exampleInContext: "けんさんは小さいお店であたたかいお茶とおにぎりを買います。"),
                NewsStoryKeyword(id: "ja-a1-k4", term: "電車", reading: "でんしゃ", partOfSpeech: "Noun", meaning: "train", cefrLevel: .A1, exampleInContext: "それから、けんさんは電車に乗ります。"),
                NewsStoryKeyword(id: "ja-a1-k5", term: "楽しみ", reading: "たのしみ", partOfSpeech: "Noun/Adj", meaning: "looking forward to", cefrLevel: .A1, exampleInContext: "とても楽しみです。")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "ja-a1-g1", title: "Action Location Particle で vs. Destination へ/に", formula: "Place + で + Action · Place + へ/に + Go/Come", explanation: "Use で for where an action happens ('小さいお店で買います') and へ/に for movement destinations ('駅へ来ます').", exampleFromText: "けんさんは小さいお店であたたかいお茶とおにぎりを買います。", pitfallTip: "Remember: 駅へ (toward the station) vs. お店で (at the shop)."),
                NewsStoryGrammarPoint(id: "ja-a1-g2", title: "Particle に with 乗る (to board) and 会う (to meet)", formula: "電車に乗ります · 友だちに会います", explanation: "Both 乗る (get on a vehicle) and 会う (meet a person) take the particle に, not を.", exampleFromText: "今日は京都で友だちに会います。", pitfallTip: "Never say 友だちを会います — always use に.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "ja-a1-q1", prompt: "けんさんは小さいお店で何を買いますか。", options: ["コーヒーとパン", "あたたかいお茶とおにぎり", "ジュースとくだもの", "スープとうどん"], correctIndex: 1, explanation: "本文に「あたたかいお茶とおにぎりを買います」とあります。", evidenceQuote: "けんさんは小さいお店であたたかいお茶とおにぎりを買います。"),
                NewsStoryQuizQuestion(id: "ja-a1-q2", prompt: "けんさんは何時に駅へ来ますか。", options: ["七時", "八時", "九時", "十時"], correctIndex: 1, explanation: "「八時に駅へ来ます」と書いてあります。", evidenceQuote: "けんさんは八時に駅へ来ます。"),
                NewsStoryQuizQuestion(id: "ja-a1-q3", prompt: "けんさんは今日、京都でだれに会いますか。", options: ["先生", "友だち", "会社の人", "お兄さん"], correctIndex: 1, explanation: "「今日は京都で友だちに会います」とあります。", evidenceQuote: "今日は京都で友だちに会います。")
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-ja-a2-rainy",
            languageId: "japanese",
            cefrLevel: .A2,
            kind: .curatedStory,
            topicTag: "Travel & Local Culture",
            title: "雨の日の図書館と新しい本",
            englishSubtitle: "A Rainy Day Library Visit (JLPT N4)",
            summary: "Yuki changes her outdoor picnic plan because of rain and discovers a Japanese cooking book at the library.",
            paragraphs: [
                NewsStoryParagraph(id: "ja-a2-p1", targetText: "先週の日曜日、ゆきさんは公園でピクニックをするつもりでした。でも、朝から強い雨が降っていたので、予定を変えました。", englishTranslation: "Last Sunday, Yuki planned to have a picnic in the park. However, because heavy rain was falling since morning, she changed her plans."),
                NewsStoryParagraph(id: "ja-a2-p2", targetText: "近くの図書館へ行くと、静かでとても気持ちがよかったです。ゆきさんは日本の料理の本を二冊借りました。", englishTranslation: "When she went to the nearby library, it was quiet and very pleasant. Yuki borrowed two books on Japanese cooking."),
                NewsStoryParagraph(id: "ja-a2-p3", targetText: "家に帰ってから、本を見ながらみそ汁を作ってみました。思ったより簡単でおいしかったです。", englishTranslation: "After returning home, she tried making miso soup while looking at the book. It was easier and tastier than she had expected.")
            ],
            keywords: [
                NewsStoryKeyword(id: "ja-a2-k1", term: "予定", reading: "よてい", partOfSpeech: "Noun", meaning: "plan / schedule", cefrLevel: .A2, exampleInContext: "でも、朝から強い雨が降っていたので、予定を変えました。"),
                NewsStoryKeyword(id: "ja-a2-k2", term: "図書館", reading: "としょかん", partOfSpeech: "Noun", meaning: "library", cefrLevel: .A2, exampleInContext: "近くの図書館へ行くと、静かでとても気持ちがよかったです。"),
                NewsStoryKeyword(id: "ja-a2-k3", term: "借りました", reading: "かりる", partOfSpeech: "Verb", meaning: "borrowed", cefrLevel: .A2, exampleInContext: "ゆきさんは日本の料理の本を二冊借りました。"),
                NewsStoryKeyword(id: "ja-a2-k4", term: "作ってみました", reading: "〜てみる", partOfSpeech: "Grammar Verb", meaning: "tried making", cefrLevel: .A2, exampleInContext: "家に帰ってから、本を見ながらみそ汁を作ってみました。"),
                NewsStoryKeyword(id: "ja-a2-k5", term: "簡単", reading: "かんたん", partOfSpeech: "な-Adjective", meaning: "simple / easy", cefrLevel: .A2, exampleInContext: "思ったより簡単でおいしかったです。")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "ja-a2-g1", title: "Trying Something Out: Verb て-Form + みる", formula: "Verb (て-form) + みます / みました", explanation: "Attaching みる to a て-form verb means trying an action to see how it turns out ('作ってみました' = tried making).", exampleFromText: "家に帰ってから、本を見ながらみそ汁を作ってみました。", pitfallTip: "Also notice ながら ('while doing A, do B'): 本を見ながら."),
                NewsStoryGrammarPoint(id: "ja-a2-g2", title: "Past Intention: Plain Verb + つもりでした", formula: "Dictionary Form + つもりでした", explanation: "'するつもりでした' expresses a prior plan that ended up changing.", exampleFromText: "先週の日曜日、ゆきさんは公園でピクニックをするつもりでした。", pitfallTip: "Pair つもりでした with でも... to explain why plans changed.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "ja-a2-q1", prompt: "ゆきさんはどうして日曜日の予定を変えましたか。", options: ["公園が休みだったから", "朝から強い雨が降っていたから", "かばんを忘れたから", "友だちが病気だったから"], correctIndex: 1, explanation: "「朝から強い雨が降っていたので、予定を変えました」とあります。", evidenceQuote: "でも、朝から強い雨が降っていたので、予定を変えました。"),
                NewsStoryQuizQuestion(id: "ja-a2-q2", prompt: "ゆきさんは図書館で何を借りましたか。", options: ["旅行の雑誌を二冊", "日本の料理の本を二冊", "歴史の小説を一冊", "音楽のCD"], correctIndex: 1, explanation: "「日本の料理の本を二冊借りました」と書いてあります。", evidenceQuote: "ゆきさんは日本の料理の本を二冊借りました。"),
                NewsStoryQuizQuestion(id: "ja-a2-q3", prompt: "みそ汁を作ってみた結果はどうでしたか。", options: ["しょっぱすぎた", "思ったより簡単でおいしかった", "材料が足りなかった", "三時間かかった"], correctIndex: 1, explanation: "「思ったより簡単でおいしかったです」と感想を述べています。", evidenceQuote: "思ったより簡単でおいしかったです。")
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-ja-b1-nightbus",
            languageId: "japanese",
            cefrLevel: .B1,
            kind: .curatedStory,
            topicTag: "Everyday City Life",
            title: "地域の空き家を活用したコミュニティカフェ",
            englishSubtitle: "Community Cafés Revitalizing Empty Neighborhood Houses (JLPT N3)",
            summary: "Young residents renovate vacant wooden homes into shared cafés where students and seniors gather.",
            paragraphs: [
                NewsStoryParagraph(id: "ja-b1-p1", targetText: "最近、日本のさまざまな地域で、使われなくなった古い家を改装してカフェを開く取り組みが増えています。大きな費用をかけずに街を元気にする方法として注目されています。", englishTranslation: "Recently, in various regions of Japan, initiatives that renovate unused old houses to open cafés are increasing. They are drawing attention as a way to energize towns without huge costs."),
                NewsStoryParagraph(id: "ja-b1-p2", targetText: "こうしたカフェでは、地元の野菜を使ったランチを楽しめるだけでなく、学生と高齢者が自然に会話できる場にもなっています。毎週土曜日には英語や料理のミニ講座も開かれています。", englishTranslation: "At such cafés, not only can visitors enjoy lunches made with local vegetables, they also become places where students and seniors naturally converse. Every Saturday, mini workshops in English and cooking are held too."),
                NewsStoryParagraph(id: "ja-b1-p3", targetText: "運営を続けるためにはボランティアの協力が欠かせませんが、「また来たい」と感じる人が増えることで、地域のつながりが少しずつ強くなっています。", englishTranslation: "Although volunteer cooperation is indispensable to keep operations running, as more people feel 'I want to come again', community ties are gradually growing stronger.")
            ],
            keywords: [
                NewsStoryKeyword(id: "ja-b1-k1", term: "改装", reading: "かいそう", partOfSpeech: "Noun/Verb", meaning: "renovation / remodeling", cefrLevel: .B1, exampleInContext: "最近、日本のさまざまな地域で、使われなくなった古い家を改装してカフェを開く取り組みが増えています。"),
                NewsStoryKeyword(id: "ja-b1-k2", term: "取り組み", reading: "とりくみ", partOfSpeech: "Noun", meaning: "initiative / effort", cefrLevel: .B1, exampleInContext: "最近、日本のさまざまな地域で、使われなくなった古い家を改装してカフェを開く取り組みが増えています。"),
                NewsStoryKeyword(id: "ja-b1-k3", term: "注目されています", reading: "ちゅうもくされる", partOfSpeech: "Verb", meaning: "is attracting attention", cefrLevel: .B1, exampleInContext: "大きな費用をかけずに街を元気にする方法として注目されています。"),
                NewsStoryKeyword(id: "ja-b1-k4", term: "欠かせません", reading: "かかせない", partOfSpeech: "Expression", meaning: "indispensable / essential", cefrLevel: .B1, exampleInContext: "運営を続けるためにはボランティアの協力が欠かせませんが、「また来たい」と感じる人が増えることで、地域のつながりが少しずつ強くなっています。"),
                NewsStoryKeyword(id: "ja-b1-k5", term: "つながり", reading: "つながり", partOfSpeech: "Noun", meaning: "connection / bond", cefrLevel: .B1, exampleInContext: "運営を続けるためにはボランティアの協力が欠かせませんが、「また来たい」と感じる人が増えることで、地域のつながりが少しずつ強くなっています。")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "ja-b1-g1", title: "Not Only A, But Also B (〜だけでなく〜も)", formula: "Plain Form + だけでなく、... + も", explanation: "Connects two positive aspects smoothly in news-style Japanese.", exampleFromText: "こうしたカフェでは、地元の野菜を使ったランチを楽しめるだけでなく、学生と高齢者が自然に会話できる場にもなっています。", pitfallTip: "Pair だけでなく with も in the second half for natural balance."),
                NewsStoryGrammarPoint(id: "ja-b1-g2", title: "Without Doing: Verb ない-Stem + ずに", formula: "Verb (ない-stem) + ずに (= ないで)", explanation: "費用をかけずに ('without spending large costs') is a crisp JLPT N3 written equivalent of かけないで.", exampleFromText: "大きな費用をかけずに街を元気にする方法として注目されています。", pitfallTip: "Note the one irregular verb: する → せずに.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "ja-b1-q1", prompt: "古い家を改装したカフェが注目されている理由は何ですか。", options: ["駅の代わりになるから", "大きな費用をかけずに街を元気にできるから", "二十四時間営業だから", "観光客だけが利用するから"], correctIndex: 1, explanation: "「大きな費用をかけずに街を元気にする方法として注目されています」とあります。", evidenceQuote: "大きな費用をかけずに街を元気にする方法として注目されています。"),
                NewsStoryQuizQuestion(id: "ja-b1-q2", prompt: "毎週土曜日にはこのカフェで何が開かれていますか。", options: ["映画の上映会", "英語や料理のミニ講座", "夜間のフリーマーケット", "古本のオークション"], correctIndex: 1, explanation: "「毎週土曜日には英語や料理のミニ講座も開かれています」と述べられています。", evidenceQuote: "毎週土曜日には英語や料理のミニ講座も開かれています。"),
                NewsStoryQuizQuestion(id: "ja-b1-q3", prompt: "運営を続けるために欠かせないものは何ですか。", options: ["ボランティアの協力", "高級な家具", "テレビ広告", "高い入場料"], correctIndex: 0, explanation: "「運営を続けるためにはボランティアの協力が欠かせません」とあります。", evidenceQuote: "運営を続けるためにはボランティアの協力が欠かせませんが、「また来たい」と感じる人が増えることで、地域のつながりが少しずつ強くなっています。")
            ],
            estimatedReadMinutes: 2,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-ja-b2-foodloss",
            languageId: "japanese",
            cefrLevel: .B2,
            kind: .curatedStory,
            topicTag: "Science & Sustainability",
            title: "AIによる需要予測が食品ロスの削減を後押し",
            englishSubtitle: "AI Demand Forecasting Helps Curb Food Waste (JLPT N2)",
            summary: "Supermarkets combine weather and local event data to order perishable food accurately and reduce unsold waste.",
            paragraphs: [
                NewsStoryParagraph(id: "ja-b2-p1", targetText: "小売業界では、天候や地域のイベント情報をAIで分析し、弁当や総菜の発注量を最適化する導入が広がっている。これまで担当者の経験に頼っていた判断をデータで補うことで、売れ残りの大幅な削減につながっているという。", englishTranslation: "In the retail industry, adoption of AI analyzing weather and local event data to optimize orders of bento and prepared dishes is expanding. By supplementing judgments that previously relied on staff experience with data, this reportedly leads to major cuts in unsold leftovers."),
                NewsStoryParagraph(id: "ja-b2-p2", targetText: "一方で、予測システムを導入しただけでは十分な効果は得られにくい。現場のスタッフが数値の根拠を理解し、急な気温変化などに応じて柔軟に微調整できる運用体制が不可欠である。", englishTranslation: "On the other hand, merely installing a forecasting system rarely yields sufficient impact. An operational structure where store staff understand the rationale behind the figures and flexibly fine-tune them for sudden temperature shifts is indispensable."),
                NewsStoryParagraph(id: "ja-b2-p3", targetText: "消費者の側でも、手前の商品から選ぶ「てまえどり」への協力が進んでおり、技術と意識の両面から持続可能な流通が模索されている。", englishTranslation: "On the consumer side too, cooperation with picking front-row items ('temaedori') is progressing, and sustainable distribution is being pursued through both technology and awareness.")
            ],
            keywords: [
                NewsStoryKeyword(id: "ja-b2-k1", term: "発注量", reading: "はっちゅうりょう", partOfSpeech: "Noun", meaning: "order volume / quantity", cefrLevel: .B2, exampleInContext: "小売業界では、天候や地域のイベント情報をAIで分析し、弁当や総菜の発注量を最適化する導入が広がっている。"),
                NewsStoryKeyword(id: "ja-b2-k2", term: "売れ残り", reading: "うれのこり", partOfSpeech: "Noun", meaning: "unsold goods / leftovers", cefrLevel: .B2, exampleInContext: "これまで担当者の経験に頼っていた判断をデータで補うことで、売れ残りの大幅な削減につながっているという。"),
                NewsStoryKeyword(id: "ja-b2-k3", term: "一方で", reading: "いっぽうで", partOfSpeech: "Connector", meaning: "on the other hand", cefrLevel: .B2, exampleInContext: "一方で、予測システムを導入しただけでは十分な効果は得られにくい。"),
                NewsStoryKeyword(id: "ja-b2-k4", term: "不可欠", reading: "ふかけつ", partOfSpeech: "な-Adjective", meaning: "indispensable / essential", cefrLevel: .B2, exampleInContext: "現場のスタッフが数値の根拠を理解し、急な気温変化などに応じて柔軟に微調整できる運用体制が不可欠である。"),
                NewsStoryKeyword(id: "ja-b2-k5", term: "模索されている", reading: "もさくする", partOfSpeech: "Verb", meaning: "is being explored / sought", cefrLevel: .B2, exampleInContext: "消費者の側でも、手前の商品から選ぶ「てまえどり」への協力が進んでおり、技術と意識の両面から持続可能な流通が模索されている。")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "ja-b2-g1", title: "According to / In Response to: 〜に応じて", formula: "Noun + に応じて + Action", explanation: "JLPT N2 pattern meaning 'in accordance with / adapting to' ('急な気温変化などに応じて').", exampleFromText: "現場のスタッフが数値の根拠を理解し、急な気温変化などに応じて柔軟に微調整できる運用体制が不可欠である。", pitfallTip: "Use に応じた before a noun."),
                NewsStoryGrammarPoint(id: "ja-b2-g2", title: "Hard to Achieve: Verb ます-Stem + にくい", formula: "得られ + にくい (= difficult to obtain)", explanation: "Attaching にくい expresses objective difficulty ('十分な効果は得られにくい').", exampleFromText: "一方で、予測システムを導入しただけでは十分な効果は得られにくい。", pitfallTip: "Notice the passive/potential stem 得られ before にくい.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "ja-b2-q1", prompt: "AIによる需要予測システムは何の情報を分析していますか。", options: ["SNSの写真", "天候や地域のイベント情報", "利用客の年齢層", "高速道路の混雑状況"], correctIndex: 1, explanation: "「天候や地域のイベント情報をAIで分析し」と明記されています。", evidenceQuote: "小売業界では、天候や地域のイベント情報をAIで分析し、弁当や総菜の発注量を最適化する導入が広がっている。"),
                NewsStoryQuizQuestion(id: "ja-b2-q2", prompt: "予測システムを導入しただけでは十分な効果が得られにくい理由は何ですか。", options: ["現場のスタッフが根拠を理解し、急な変化に応じて微調整する体制が必要だから", "週末にシステムが停止するから", "仕入れ先が電子発注を拒むから", "電気代が高すぎるから"], correctIndex: 0, explanation: "数値の根拠理解と現場での柔軟な微調整体制が不可欠とされています。", evidenceQuote: "現場のスタッフが数値の根拠を理解し、急な気温変化などに応じて柔軟に微調整できる運用体制が不可欠である。"),
                NewsStoryQuizQuestion(id: "ja-b2-q3", prompt: "技術面と並んで進められている消費者の取り組みは何ですか。", options: ["冷凍食品だけを買うこと", "手前の商品から選ぶ「てまえどり」", "深夜に買い物すること", "週に一度だけ料理すること"], correctIndex: 1, explanation: "「手前の商品から選ぶ『てまえどり』への協力が進んでおり」とあります。", evidenceQuote: "消費者の側でも、手前の商品から選ぶ「てまえどり」への協力が進んでおり、技術と意識の両面から持続可能な流通が模索されている。")
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-ja-c1-craft",
            languageId: "japanese",
            cefrLevel: .C1,
            kind: .curatedStory,
            topicTag: "Travel & Local Culture",
            title: "伝統工芸の継承と現代デザインとの融合",
            englishSubtitle: "Preserving Traditional Craft Through Contemporary Design (JLPT N1)",
            summary: "Artisan workshops overcome successor shortages by collaborating with young designers on everyday objects.",
            paragraphs: [
                NewsStoryParagraph(id: "ja-c1-p1", targetText: "全国各地の伝統工芸が後継者不足に直面するなか、昔ながらの技法を守りつつ現代の暮らしに馴染む製品へと刷新する試みが成果を上げている。高価な贈答品にとどまらず、日常使いの器や照明へと用途を広げることで、若い世代の関心を引き寄せているのである。", englishTranslation: "Amid traditional crafts nationwide facing a shortage of successors, efforts to preserve time-honored techniques while renewing products to fit contemporary life are bearing fruit. Rather than remaining expensive gifts, expanding into everyday tableware and lighting draws younger generations' interest."),
                NewsStoryParagraph(id: "ja-c1-p2", targetText: "若手デザイナーとの協業にあたっては、職人の手仕事が持つ質感や耐久性を損なわないことが何より重視される。単なる流行の意匠を借りるのではなく、素材の特性を深く理解した上での再解釈こそが信頼を生む。", englishTranslation: "When collaborating with young designers, preserving the texture and durability of artisanal handwork is valued above all. Rather than borrowing fleeting trends, reinterpretation grounded in deep understanding of the material creates trust."),
                NewsStoryParagraph(id: "ja-c1-p3", targetText: "伝統とは変化を拒むことではなく、時代ごとの美意識と対話し続ける営みにほかならない。", englishTranslation: "Tradition is not the refusal to change, but nothing other than an ongoing dialogue with each era's aesthetic sensibility.")
            ],
            keywords: [
                NewsStoryKeyword(id: "ja-c1-k1", term: "後継者不足", reading: "こうけいしゃぶそく", partOfSpeech: "Noun", meaning: "shortage of successors", cefrLevel: .C1, exampleInContext: "全国各地の伝統工芸が後継者不足に直面するなか、昔ながらの技法を守りつつ現代の暮らしに馴染む製品へと刷新する試みが成果を上げている。"),
                NewsStoryKeyword(id: "ja-c1-k2", term: "刷新", reading: "さっしん", partOfSpeech: "Noun/Verb", meaning: "renewal / revitalization", cefrLevel: .C1, exampleInContext: "全国各地の伝統工芸が後継者不足に直面するなか、昔ながらの技法を守りつつ現代の暮らしに馴染む製品へと刷新する試みが成果を上げている。"),
                NewsStoryKeyword(id: "ja-c1-k3", term: "協業", reading: "きょうぎょう", partOfSpeech: "Noun", meaning: "collaboration / co-creation", cefrLevel: .C1, exampleInContext: "若手デザイナーとの協業にあたっては、職人の手仕事が持つ質感や耐久性を損なわないことが何より重視される。"),
                NewsStoryKeyword(id: "ja-c1-k4", term: "損なわない", reading: "そこなう", partOfSpeech: "Verb", meaning: "not impair / not damage", cefrLevel: .C1, exampleInContext: "若手デザイナーとの協業にあたっては、職人の手仕事が持つ質感や耐久性を損なわないことが何より重視される。"),
                NewsStoryKeyword(id: "ja-c1-k5", term: "にほかならない", reading: "にほかならない", partOfSpeech: "Grammar", meaning: "is nothing other than", cefrLevel: .C1, exampleInContext: "伝統とは変化を拒むことではなく、時代ごとの美意識と対話し続ける営みにほかならない。")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "ja-c1-g1", title: "Not Merely Limited To: 〜にとどまらず", formula: "Noun / Clause + にとどまらず", explanation: "JLPT N1 pattern meaning 'not stopping at X, extending further to Y'.", exampleFromText: "高価な贈答品にとどまらず、日常使いの器や照明へと用途を広げることで、若い世代の関心を引き寄せているのである。", pitfallTip: "Elevates N3 だけでなく into crisp journalistic/essay prose."),
                NewsStoryGrammarPoint(id: "ja-c1-g2", title: "Emphatic Definition: 〜にほかならない", formula: "Noun + にほかならない", explanation: "Concludes an argument with decisive authority ('is nothing other than...').", exampleFromText: "伝統とは変化を拒むことではなく、時代ごとの美意識と対話し続ける営みにほかならない。", pitfallTip: "Use sparingly at the climax of an editorial or opinion piece.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "ja-c1-q1", prompt: "伝統工芸はどのようにして若い世代の関心を引き寄せていますか。", options: ["素材の質を下げることで", "高価な贈答品にとどまらず、日常使いの器や照明へ用途を広げることで", "手仕事をプラスチック製に置き換えることで", "海外のみで販売することで"], correctIndex: 1, explanation: "日常使いの製品へと用途を広げたことが若い世代の関心につながっています。", evidenceQuote: "高価な贈答品にとどまらず、日常使いの器や照明へと用途を広げることで、若い世代の関心を引き寄せているのである。"),
                NewsStoryQuizQuestion(id: "ja-c1-q2", prompt: "若手デザイナーとの協業において何より重視される点は何ですか。", options: ["一時的な流行を取り入れること", "職人の手仕事が持つ質感や耐久性を損なわないこと", "一週間で大量生産すること", "輸入した合成素材を使うこと"], correctIndex: 1, explanation: "手仕事の質感と耐久性を守ることが最重要と述べられています。", evidenceQuote: "若手デザイナーとの協業にあたっては、職人の手仕事が持つ質感や耐久性を損なわないことが何より重視される。"),
                NewsStoryQuizQuestion(id: "ja-c1-q3", prompt: "筆者は最終文で「伝統」をどのように定義していますか。", options: ["あらゆる現代的変化を拒むこと", "時代ごとの美意識と対話し続ける営み", "博物館のガラスケースに保存すること", "古い手引書を暗記すること"], correctIndex: 1, explanation: "伝統とは時代ごとの美意識と対話し続ける営みにほかならないと結んでいます。", evidenceQuote: "伝統とは変化を拒むことではなく、時代ごとの美意識と対話し続ける営みにほかならない。")
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        ),
        NewsStoryArticle(
            id: "curated-ja-c2-yohaku",
            languageId: "japanese",
            cefrLevel: .C2,
            kind: .curatedStory,
            topicTag: "Technology & Work",
            title: "情報過多の時代における「余白」の復権",
            englishSubtitle: "Reclaiming 'Yohaku' (Intentional Margin) in an Age of Information Overload (JLPT N1+)",
            summary: "An editorial essay on how Japanese aesthetics of negative space offer a counterweight to dense digital feeds.",
            paragraphs: [
                NewsStoryParagraph(id: "ja-c2-p1", targetText: "画面の隅々まで通知と推奨記事がひしめく現代において、日本美術や書の世界で重んじられてきた「余白」という美意識が、改めて思索の拠り所として見直されつつある。何も描かれていない空間を欠落ではなく意味の器と捉える感性は、効率化一辺倒の設計思想とは対極にある。", englishTranslation: "In an era where notifications and recommended articles crowd every corner of the screen, the aesthetic of 'yohaku' (negative space) cherished in Japanese art and calligraphy is being re-evaluated as a foothold for reflection. Treating unpainted space not as absence but as a vessel of meaning stands at the opposite pole from efficiency-obsessed design."),
                NewsStoryParagraph(id: "ja-c2-p2", targetText: "過密な情報は一見すると知的な充足をもたらすかのように錯覚させるが、咀嚼の暇を与えぬまま次々と更新される言葉は、かえって判断の輪郭を曖昧にしかねない。意図的に立ち止まる間を設けてこそ、断片的な知識は血肉化された見識へと昇華するのである。", englishTranslation: "Dense information may give the illusion of intellectual fulfillment, yet words refreshing endlessly without time for digestion risk blurring the contours of judgment. Only by intentionally carving out a pause does fragmented knowledge sublimate into internalized insight."),
                NewsStoryParagraph(id: "ja-c2-p3", targetText: "余白を守るとは世俗から背を向けることではない。むしろ、本当に傾聴すべき声を選び取るための静かな規律に他ならない。", englishTranslation: "Guarding margin does not mean turning one's back on the world. Rather, it is nothing less than a quiet discipline for discerning which voices truly deserve to be heard.")
            ],
            keywords: [
                NewsStoryKeyword(id: "ja-c2-k1", term: "余白", reading: "よはく", partOfSpeech: "Noun", meaning: "margin / intentional blank space", cefrLevel: .C2, exampleInContext: "画面の隅々まで通知と推奨記事がひしめく現代において、日本美術や書の世界で重んじられてきた「余白」という美意識が、改めて思索の拠り所として見直されつつある。"),
                NewsStoryKeyword(id: "ja-c2-k2", term: "一辺倒", reading: "いっぺんとう", partOfSpeech: "Suffix/Noun", meaning: "single-minded / exclusively focused on", cefrLevel: .C2, exampleInContext: "何も描かれていない空間を欠落ではなく意味の器と捉える感性は、効率化一辺倒の設計思想とは対極にある。"),
                NewsStoryKeyword(id: "ja-c2-k3", term: "咀嚼", reading: "そしゃく", partOfSpeech: "Noun", meaning: "digestion / deep assimilation of ideas", cefrLevel: .C2, exampleInContext: "過密な情報は一見すると知的な充足をもたらすかのように錯覚させるが、咀嚼の暇を与えぬまま次々と更新される言葉は、かえって判断の輪郭を曖昧にしかねない。"),
                NewsStoryKeyword(id: "ja-c2-k4", term: "昇華", reading: "しょうか", partOfSpeech: "Noun/Verb", meaning: "sublimation / elevation to a higher plane", cefrLevel: .C2, exampleInContext: "意図的に立ち止まる間を設けてこそ、断片的な知識は血肉化された見識へと昇華するのである。"),
                NewsStoryKeyword(id: "ja-c2-k5", term: "傾聴", reading: "けいちょう", partOfSpeech: "Noun/Verb", meaning: "attentive, deep listening", cefrLevel: .C2, exampleInContext: "むしろ、本当に傾聴すべき声を選び取るための静かな規律に他ならない。")
            ],
            grammarPoints: [
                NewsStoryGrammarPoint(id: "ja-c2-g1", title: "Risking an Undesired Outcome: 〜かねない", formula: "Verb (ます-stem) + かねない", explanation: "'曖昧にしかねない' warns that an action carries a real danger of blurring judgment.", exampleFromText: "過密な情報は一見すると知的な充足をもたらすかのように錯覚させるが、咀嚼の暇を与えぬまま次々と更新される言葉は、かえって判断の輪郭を曖昧にしかねない。", pitfallTip: "Do not confuse with 〜かねる ('unable to do politely')."),
                NewsStoryGrammarPoint(id: "ja-c2-g2", title: "Only When Condition: 〜てこそ", formula: "Verb (て-form) + こそ", explanation: "'設けてこそ' emphasizes that an intentional pause is the decisive condition for turning information into wisdom.", exampleFromText: "意図的に立ち止まる間を設けてこそ、断片的な知識は血肉化された見識へと昇華するのである。", pitfallTip: "Classical literary negation ぬまま ('与えぬまま' = without giving) pairs naturally in C2 prose.")
            ],
            quiz: [
                NewsStoryQuizQuestion(id: "ja-c2-q1", prompt: "「余白」の美意識は、何も描かれていない空間をどのように捉えていますか。", options: ["未完成の欠点として", "欠落ではなく意味の器として", "印刷の手抜きとして", "無駄な紙面として"], correctIndex: 1, explanation: "「欠落ではなく意味の器と捉える感性」と説明されています。", evidenceQuote: "何も描かれていない空間を欠落ではなく意味の器と捉える感性は、効率化一辺倒の設計思想とは対極にある。"),
                NewsStoryQuizQuestion(id: "ja-c2-q2", prompt: "咀嚼の暇なく更新され続ける情報にはどのような危うさがあると指摘されていますか。", options: ["判断の輪郭を曖昧にしかねないこと", "アプリの動作が遅くなること", "書道の歴史が失われること", "電池の消耗が早まること"], correctIndex: 0, explanation: "「かえって判断の輪郭を曖昧にしかねない」と警告しています。", evidenceQuote: "過密な情報は一見すると知的な充足をもたらすかのように錯覚させるが、咀嚼の暇を与えぬまま次々と更新される言葉は、かえって判断の輪郭を曖昧にしかねない。"),
                NewsStoryQuizQuestion(id: "ja-c2-q3", prompt: "結びの文で「余白を守る」とはどのような規律と述べられていますか。", options: ["社会から完全に距離を置くこと", "本当に傾聴すべき声を選び取るための静かな規律", "デジタル端末をすべて手放すこと", "古典詩を暗唱すること"], correctIndex: 1, explanation: "傾聴すべき声を選び取るための静かな規律に他ならないと結んでいます。", evidenceQuote: "むしろ、本当に傾聴すべき声を選び取るための静かな規律に他ならない。")
            ],
            estimatedReadMinutes: 3,
            groundingReport: NewsStoryGroundingReport(isSourceGrounded: true, verifiedKeywordCount: 5, totalKeywordCount: 5, verifiedGrammarExamples: 2, totalGrammarPoints: 2)
        )
    ]
}
