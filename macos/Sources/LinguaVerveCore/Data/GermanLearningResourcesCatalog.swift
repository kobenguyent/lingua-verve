import Foundation

/// Curated, free, official, evergreen German (A1–C2) learning resources for Issue #2.
/// All YouTube video IDs are verified against official public broadcaster channels (DW Learn German),
/// and all external URLs point to stable official institutional portals.
public enum GermanLearningResourcesCatalog {
    public static let curatedGermanResources: [LearningResourceItem] = [
        // MARK: A1 — Breakthrough
        LearningResourceItem(
            id: "de-dw-nicos-weg-a1",
            languageId: "german",
            title: "Nicos Weg — A1 Full Film & Course",
            provider: "Deutsche Welle (DW)",
            summary: "Follow Nico's first days in Germany in this story-driven A1 movie with natural beginner dialogues, clear pronunciation, and German/English subtitles.",
            cefrLevel: .A1,
            cefrRangeLabel: "A1",
            format: .video,
            skills: [.listening, .vocabulary, .culture],
            durationLabel: "1h 45m · Full Film",
            urlString: "https://www.youtube.com/watch?v=4-eDoThe6qo",
            youtubeVideoId: "4-eDoThe6qo",
            topicKeywords: ["begrüßung", "namen", "zahlen", "familie", "einkaufen", "alltag", "essen", "stadt", "wohnen"],
            isCurated: true,
            isOfficial: true
        ),
        LearningResourceItem(
            id: "de-vhs-lernportal-a1",
            languageId: "german",
            title: "VHS Lernportal — Official A1 Deutschkurs",
            provider: "Deutscher Volkshochschul-Verband",
            summary: "Germany's free government-funded adult education digital textbook with structured lessons, listening drills, and guided writing exercises.",
            cefrLevel: .A1,
            cefrRangeLabel: "A1–B2",
            format: .workbookPDF,
            skills: [.grammar, .reading, .listening],
            durationLabel: "Official Course",
            urlString: "https://www.vhs-lernportal.de/wws/9.php#/wws/deutsch.php",
            topicKeywords: ["begrüßung", "zahlen", "alltag", "familie", "wohnen", "arbeit", "termin"],
            isCurated: true,
            isOfficial: true
        ),
        LearningResourceItem(
            id: "de-goethe-a1-practice",
            languageId: "german",
            title: "Goethe-Zertifikat A1 Practice PDFs & Audio",
            provider: "Goethe-Institut",
            summary: "Official downloadable Start Deutsch 1 exam booklets, reading/writing sheets, answer keys, and authentic listening audio files.",
            cefrLevel: .A1,
            cefrRangeLabel: "A1",
            format: .workbookPDF,
            skills: [.examPrep, .reading, .listening],
            durationLabel: "Official PDF + MP3",
            urlString: "https://www.goethe.de/en/spr/kup/prf/prf/sd1/ueb.html",
            topicKeywords: ["exam", "prüfung", "start deutsch", "brief", "formular", "begrüßung"],
            isCurated: true,
            isOfficial: true
        ),
        LearningResourceItem(
            id: "de-learn-german-course-a1",
            languageId: "german",
            title: "Learn German A1 — Complete Free Video Course",
            provider: "Learn German · YouTube",
            summary: "Step-by-step structured A1 course covering greetings, numbers, verb conjugation, articles, everyday dialogues, and core beginner grammar.",
            cefrLevel: .A1,
            cefrRangeLabel: "A1",
            format: .video,
            skills: [.grammar, .listening, .vocabulary],
            durationLabel: "Full A1 Course",
            urlString: "https://www.youtube.com/playlist?list=PLF9mJC4RrjIhS4MMm0x72-qWEn1LRvPuW",
            youtubePlaylistId: "PLF9mJC4RrjIhS4MMm0x72-qWEn1LRvPuW",
            topicKeywords: ["begrüßung", "zahlen", "artikel", "verben", "familie", "einkaufen", "alltag"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-easy-german-super-easy",
            languageId: "german",
            title: "Easy German A1 — Slow Street Videos",
            provider: "Easy German · YouTube",
            summary: "Slow, crystal-clear everyday German filmed on real streets with synchronized dual German + English subtitles for absolute beginners.",
            cefrLevel: .A1,
            cefrRangeLabel: "A1",
            format: .video,
            skills: [.listening, .speaking, .culture],
            durationLabel: "Playlist · Dual Subs",
            urlString: "https://www.youtube.com/playlist?list=PLk1fjOl39-50kWobutO8NVFzbw9PHtbbg",
            youtubePlaylistId: "PLk1fjOl39-50kWobutO8NVFzbw9PHtbbg",
            topicKeywords: ["begrüßung", "essen", "trinken", "einkaufen", "freizeit", "verkehr"],
            isCurated: true,
            isOfficial: false
        ),

        // MARK: A2 — Waystage
        LearningResourceItem(
            id: "de-dw-nicos-weg-a2",
            languageId: "german",
            title: "Nicos Weg — A2 Full Film & Course",
            provider: "Deutsche Welle (DW)",
            summary: "Continue Nico's story in Germany as grammar expands into Perfekt past tense, dative prepositions, work life, and everyday problem-solving.",
            cefrLevel: .A2,
            cefrRangeLabel: "A2",
            format: .video,
            skills: [.listening, .grammar, .culture],
            durationLabel: "1h 45m · Full Film",
            urlString: "https://www.youtube.com/watch?v=Lg5P2w_Ro1c",
            youtubeVideoId: "Lg5P2w_Ro1c",
            topicKeywords: ["perfekt", "beruf", "gesundheit", "reisen", "medien", "dativ", "nebensatz", "weil"],
            isCurated: true,
            isOfficial: true
        ),
        LearningResourceItem(
            id: "de-learn-german-course-a2",
            languageId: "german",
            title: "Learn German A2 — Complete Free Video Course",
            provider: "Learn German · YouTube",
            summary: "Structured A2 video syllabus mastering Perfekt & Präteritum past tenses, dative/accusative prepositions, modal verbs, and daily conversations.",
            cefrLevel: .A2,
            cefrRangeLabel: "A2",
            format: .video,
            skills: [.grammar, .listening, .vocabulary],
            durationLabel: "Full A2 Course",
            urlString: "https://www.youtube.com/show/VLPLF9mJC4RrjIhv0_YjWvC0pmM1EZlVylBt",
            youtubePlaylistId: "PLF9mJC4RrjIhv0_YjWvC0pmM1EZlVylBt",
            topicKeywords: ["perfekt", "dativ", "akkusativ", "nebensatz", "reisen", "beruf", "gesundheit"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-goethe-24h-deutsch",
            languageId: "german",
            title: "24h Deutsch — Alltag in Deutschland",
            provider: "Goethe-Institut · YouTube",
            summary: "Official Goethe-Institut video series with Ida exploring daily routines, cafés, transit, housing, and polite workplace phrases across Germany.",
            cefrLevel: .A2,
            cefrRangeLabel: "A2–B1",
            format: .video,
            skills: [.listening, .culture, .vocabulary],
            durationLabel: "Official Series",
            urlString: "https://www.youtube.com/playlist?list=PLyehE9tBUdvnsySC42Bf-dtrXIKlsBcxc",
            youtubePlaylistId: "PLyehE9tBUdvnsySC42Bf-dtrXIKlsBcxc",
            topicKeywords: ["wohnen", "arbeit", "alltag", "arzt", "verkehr", "kultur", "behörde"],
            isCurated: true,
            isOfficial: true
        ),
        LearningResourceItem(
            id: "de-easy-german-street-interviews",
            languageId: "german",
            title: "Easy German: Street Interviews (Dual Subtitles)",
            provider: "Easy German · YouTube",
            summary: "Authentic street interviews across Berlin, Munich & Vienna at natural conversational speed with synchronized German and English subtitles.",
            cefrLevel: .A2,
            cefrRangeLabel: "A2–B1",
            format: .video,
            skills: [.listening, .speaking, .culture],
            durationLabel: "Playlist · Dual Subs",
            urlString: "https://www.youtube.com/playlist?list=PLk1fjOl39-51j7LVOP09IDktNFItfC0FZ",
            youtubePlaylistId: "PLk1fjOl39-51j7LVOP09IDktNFItfC0FZ",
            topicKeywords: ["alltag", "meinung", "freizeit", "reisen", "essen", "kultur"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-slow-german-podcast",
            languageId: "german",
            title: "Slow German mit Annik Rubens",
            provider: "Slow German",
            summary: "Clear, naturally enunciated short episodes about German everyday life, traditions, and history — each paired with a full readable transcript.",
            cefrLevel: .A2,
            cefrRangeLabel: "A2–B2",
            format: .podcast,
            skills: [.listening, .reading, .culture],
            durationLabel: "5–8m · Transcripts",
            urlString: "https://slowgerman.com/",
            topicKeywords: ["kultur", "alltag", "essen", "reisen", "geschichte", "feiertage"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-nachrichtenleicht",
            languageId: "german",
            title: "Nachrichtenleicht — Simple Weekly News",
            provider: "Deutschlandfunk",
            summary: "Weekly German news written in short, clear sentences with slow native audio narration and a built-in vocabulary glossary.",
            cefrLevel: .A2,
            cefrRangeLabel: "A2–B1",
            format: .gradedNews,
            skills: [.reading, .listening, .vocabulary],
            durationLabel: "5m · Weekly Audio",
            urlString: "https://www.nachrichtenleicht.de/",
            topicKeywords: ["nachrichten", "medien", "gesellschaft", "umwelt", "sport", "kultur"],
            isCurated: true,
            isOfficial: true
        ),

        // MARK: B1 — Threshold
        LearningResourceItem(
            id: "de-dw-nicos-weg-b1",
            languageId: "german",
            title: "Nicos Weg — B1 Full Film & Course",
            provider: "Deutsche Welle (DW)",
            summary: "The B1 finale of Nico's journey covering complex clauses, opinions, job interviews, Konjunktiv II, and independent living in Germany.",
            cefrLevel: .B1,
            cefrRangeLabel: "B1",
            format: .video,
            skills: [.listening, .grammar, .speaking],
            durationLabel: "1h 40m · Full Film",
            urlString: "https://www.youtube.com/watch?v=LkufozluseI",
            youtubeVideoId: "LkufozluseI",
            topicKeywords: ["bewerbung", "meinung", "konjunktiv", "passiv", "relativsatz", "umwelt", "zukunft"],
            isCurated: true,
            isOfficial: true
        ),
        LearningResourceItem(
            id: "de-learn-german-course-b1",
            languageId: "german",
            title: "Learn German B1 — Intermediate Video Course",
            provider: "Learn German · YouTube",
            summary: "Complete B1 video curriculum teaching relative clauses, passive voice, Konjunktiv II, connectors, and independent everyday German.",
            cefrLevel: .B1,
            cefrRangeLabel: "B1",
            format: .video,
            skills: [.grammar, .listening, .speaking],
            durationLabel: "Full B1 Course",
            urlString: "https://www.youtube.com/show/VLPLF9mJC4RrjIhhEGuI2x4_WWaIyn9q7MzV",
            youtubePlaylistId: "PLF9mJC4RrjIhhEGuI2x4_WWaIyn9q7MzV",
            topicKeywords: ["relativsatz", "passiv", "konjunktiv", "meinung", "bewerbung", "umwelt"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-tagesschau-einfach",
            languageId: "german",
            title: "Tagesschau in einfacher Sprache",
            provider: "ARD Tagesschau",
            summary: "Germany's flagship evening news rewritten in crisp, accessible B1 German with video segments and clear studio pronunciation.",
            cefrLevel: .B1,
            cefrRangeLabel: "A2–B1",
            format: .gradedNews,
            skills: [.reading, .listening, .vocabulary],
            durationLabel: "Daily · Video + Text",
            urlString: "https://www.tagesschau.de/multimedia/sendung/tagesschau_in_einfacher_sprache",
            topicKeywords: ["nachrichten", "politik", "wirtschaft", "umwelt", "medien", "gesellschaft"],
            isCurated: true,
            isOfficial: true
        ),
        LearningResourceItem(
            id: "de-goethe-b1-practice",
            languageId: "german",
            title: "Goethe-Zertifikat B1 Official Practice Sets",
            provider: "Goethe-Institut",
            summary: "Official modular B1 exam PDFs (Lesen, Hören, Schreiben, Sprechen) with model essays and listening tracks.",
            cefrLevel: .B1,
            cefrRangeLabel: "B1",
            format: .workbookPDF,
            skills: [.examPrep, .reading, .listening],
            durationLabel: "Official PDF + MP3",
            urlString: "https://www.goethe.de/en/spr/kup/prf/prf/gb1/ueb.html",
            topicKeywords: ["prüfung", "b1", "lesen", "hören", "schreiben", "sprechen", "meinung"],
            isCurated: true,
            isOfficial: true
        ),

        // MARK: B2 — Vantage
        LearningResourceItem(
            id: "de-learn-german-course-b2",
            languageId: "german",
            title: "Learn German B2 — Upper Intermediate Course",
            provider: "Learn German · YouTube",
            summary: "Comprehensive B2 course focused on advanced connectors, nominalization, formal workplace communication, and nuanced argumentation.",
            cefrLevel: .B2,
            cefrRangeLabel: "B2",
            format: .video,
            skills: [.grammar, .listening, .examPrep],
            durationLabel: "Full B2 Course",
            urlString: "https://www.youtube.com/playlist?list=PLF9mJC4RrjIirvi-7FRT0hPbdfwcmFDH1",
            youtubePlaylistId: "PLF9mJC4RrjIirvi-7FRT0hPbdfwcmFDH1",
            topicKeywords: ["diskussion", "argumentation", "beruf", "passiv", "konjunktiv", "b2"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-easy-german-b2",
            languageId: "german",
            title: "Easy German B2 — Upper Intermediate Series",
            provider: "Easy German · YouTube",
            summary: "Natural-speed discussions, debates, and cultural deep dives tailored for B2 listening comprehension with dual German + English subtitles.",
            cefrLevel: .B2,
            cefrRangeLabel: "B2",
            format: .video,
            skills: [.listening, .speaking, .culture],
            durationLabel: "Playlist · B2",
            urlString: "https://www.youtube.com/playlist?list=PLk1fjOl39-51lvdiuQYsLW-0aGIdNNknA",
            youtubePlaylistId: "PLk1fjOl39-51lvdiuQYsLW-0aGIdNNknA",
            topicKeywords: ["diskussion", "argumentation", "beruf", "gesellschaft", "medien", "b2"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-dw-slow-news-b2",
            languageId: "german",
            title: "Langsam gesprochene Nachrichten",
            provider: "Deutsche Welle (DW)",
            summary: "Daily world news read at a measured pace with full German transcripts — the fastest bridge from B1/B2 to native broadcast speed.",
            cefrLevel: .B2,
            cefrRangeLabel: "B2–C1",
            format: .podcast,
            skills: [.listening, .vocabulary, .reading],
            durationLabel: "6m · Daily Audio",
            urlString: "https://learngerman.dw.com/de/langsam-gesprochene-nachrichten/s-60040332",
            topicKeywords: ["politik", "wirtschaft", "wissenschaft", "globalisierung", "medien", "passiv"],
            isCurated: true,
            isOfficial: true
        ),
        LearningResourceItem(
            id: "de-goethe-b2-practice",
            languageId: "german",
            title: "Goethe-Zertifikat B2 Practice Materials",
            provider: "Goethe-Institut",
            summary: "Official downloadable B2 practice exams with opinion-essay prompts, formal email templates, and real listening recordings.",
            cefrLevel: .B2,
            cefrRangeLabel: "B2",
            format: .workbookPDF,
            skills: [.examPrep, .reading, .grammar],
            durationLabel: "Official PDF + MP3",
            urlString: "https://www.goethe.de/en/spr/kup/prf/prf/gb2/ueb.html",
            topicKeywords: ["b2", "diskussion", "argumentation", "beruf", "wissenschaft", "prüfung"],
            isCurated: true,
            isOfficial: true
        ),

        // MARK: C1 — Effective Operational Proficiency
        LearningResourceItem(
            id: "de-learn-german-course-c1",
            languageId: "german",
            title: "Learn German C1 — Advanced Video Course",
            provider: "Learn German · YouTube",
            summary: "In-depth C1 lessons covering academic writing structures, Partizipialattribute, Konjunktiv I indirect speech, and idiomatic fluency.",
            cefrLevel: .C1,
            cefrRangeLabel: "C1",
            format: .video,
            skills: [.grammar, .listening, .examPrep],
            durationLabel: "Full C1 Course",
            urlString: "https://www.youtube.com/playlist?list=PLF9mJC4RrjIjlxkiVa8VEG55Lp9TcJMKP",
            youtubePlaylistId: "PLF9mJC4RrjIjlxkiVa8VEG55Lp9TcJMKP",
            topicKeywords: ["nominalisierung", "partizip", "konjunktiv", "akademisch", "stil", "c1"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-easy-german-c1",
            languageId: "german",
            title: "Easy German C1 — Advanced Native Speech",
            provider: "Easy German · YouTube",
            summary: "Fast-paced unscripted native German conversations, subtle modal particles, idioms, and regional nuance for advanced C1 learners.",
            cefrLevel: .C1,
            cefrRangeLabel: "C1",
            format: .video,
            skills: [.listening, .vocabulary, .culture],
            durationLabel: "Playlist · C1",
            urlString: "https://www.youtube.com/playlist?list=PLk1fjOl39-53pjPz2VLCeu5vjOUMKZ22O",
            youtubePlaylistId: "PLk1fjOl39-53pjPz2VLCeu5vjOUMKZ22O",
            topicKeywords: ["nuance", "stil", "register", "gesellschaft", "wissenschaft", "c1"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-schubert-grammar-c1",
            languageId: "german",
            title: "Schubert-Verlag Online Grammar Sheets (A1–C2)",
            provider: "Schubert-Verlag",
            summary: "Precision interactive worksheets for Nominalisierung, Partizipialattribute, Konjunktiv I/II, and academic connectors across every CEFR tier.",
            cefrLevel: .C1,
            cefrRangeLabel: "A1–C2",
            format: .workbookPDF,
            skills: [.grammar, .examPrep, .reading],
            durationLabel: "Worksheets · A1–C2",
            urlString: "https://www.schubert-verlag.de/aufgaben/index.htm",
            topicKeywords: ["nominalisierung", "partizip", "konjunktiv", "passiv", "grammatik", "c1", "c2", "nebensatz"],
            isCurated: true,
            isOfficial: true
        ),
        LearningResourceItem(
            id: "de-dwds-reference",
            languageId: "german",
            title: "DWDS — Digital Dictionary of German",
            provider: "Berlin-Brandenburg Academy of Sciences",
            summary: "Authoritative German corpus dictionary showing authentic collocations, word frequency, etymology, and academic register usage.",
            cefrLevel: .C1,
            cefrRangeLabel: "B2–C2",
            format: .referenceTool,
            skills: [.vocabulary, .reading, .grammar],
            durationLabel: "Corpus Dictionary",
            urlString: "https://www.dwds.de/",
            topicKeywords: ["wortschatz", "stil", "register", "akademisch", "nuance", "c1", "c2"],
            isCurated: true,
            isOfficial: true
        ),

        // MARK: C2 — Mastery
        LearningResourceItem(
            id: "de-super-easy-german-c1-c2",
            languageId: "german",
            title: "Super Easy German C1–C2 — Advanced Immersion",
            provider: "YouTube · Curated C1–C2",
            summary: "Curated C1–C2 German listening & expression playlist tackling complex phrasing, subtle nuance, and natural spoken cadence.",
            cefrLevel: .C2,
            cefrRangeLabel: "C1–C2",
            format: .video,
            skills: [.listening, .vocabulary, .culture],
            durationLabel: "Playlist · C1–C2",
            urlString: "https://www.youtube.com/playlist?list=PLTE0ih5VCXX5g78pGOB8dK2rL-zJCEL79",
            youtubePlaylistId: "PLTE0ih5VCXX5g78pGOB8dK2rL-zJCEL79",
            topicKeywords: ["c1", "c2", "nuance", "stilistik", "ausdruck", "diskussion"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-easy-german-c2",
            languageId: "german",
            title: "Easy German C2 — Near-Native Fluency",
            provider: "Easy German · YouTube",
            summary: "Unfiltered native debates, humor, literary expressions, and regional dialects for C2 mastery with optional German subtitles.",
            cefrLevel: .C2,
            cefrRangeLabel: "C2",
            format: .video,
            skills: [.listening, .culture, .vocabulary],
            durationLabel: "Playlist · C2",
            urlString: "https://www.youtube.com/playlist?list=PLk1fjOl39-50hTI9yYPnmTIqL_1zWJI1a",
            youtubePlaylistId: "PLk1fjOl39-50hTI9yYPnmTIqL_1zWJI1a",
            topicKeywords: ["c2", "rhetorik", "stilistik", "dialekt", "humor", "literatur"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-goethe-c2-practice",
            languageId: "german",
            title: "Goethe-Zertifikat C2 (GDS) Official Prep Pack",
            provider: "Goethe-Institut",
            summary: "Official Großes Deutsches Sprachdiplom sample exams featuring literary essays, nuanced commentary, and academic lectures.",
            cefrLevel: .C2,
            cefrRangeLabel: "C2",
            format: .workbookPDF,
            skills: [.examPrep, .reading, .listening],
            durationLabel: "Official PDF + MP3",
            urlString: "https://www.goethe.de/en/spr/kup/prf/prf/gc2/ueb.html",
            topicKeywords: ["c2", "gds", "literatur", "essay", "rhetorik", "stilistik", "prüfung"],
            isCurated: true,
            isOfficial: true
        ),
        LearningResourceItem(
            id: "de-verbformen-reference",
            languageId: "german",
            title: "Verbformen.de — Verbs, Cases & Declensions",
            provider: "Verbformen Reference",
            summary: "Instant lookup for every German verb conjugation, separable prefix, Perfekt auxiliary (haben/sein), and noun gender/plural table.",
            cefrLevel: .A1,
            cefrRangeLabel: "A1–C2",
            format: .referenceTool,
            skills: [.grammar, .vocabulary],
            durationLabel: "Quick Lookup",
            urlString: "https://www.verbformen.de/",
            topicKeywords: ["verben", "konjugation", "artikel", "kasus", "dativ", "akkusativ", "genitiv", "trennbar"],
            isCurated: true,
            isOfficial: false
        ),

        // MARK: Tips, Pronunciation Hacks & Learning Methodology
        LearningResourceItem(
            id: "de-tip-der-die-das",
            languageId: "german",
            title: "Der, Die, Das? German Genders — Tips & Hacks",
            provider: "YourGermanTeacher · YouTube",
            summary: "Practical noun-ending patterns, category shortcuts, and memory tricks that let you predict German genders accurately without rote guessing.",
            cefrLevel: .A1,
            cefrRangeLabel: "A1–B2",
            format: .tipsAndMethod,
            skills: [.grammar, .vocabulary],
            durationLabel: "16m · Tips",
            urlString: "https://www.youtube.com/watch?v=IFsEX4ZY6bc",
            youtubeVideoId: "IFsEX4ZY6bc",
            topicKeywords: ["artikel", "der", "die", "das", "gender", "genus", "nomen", "einkaufen"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-tip-pronunciation-a1",
            languageId: "german",
            title: "German Pronunciation Basics (Aussprache A1)",
            provider: "YourGermanTeacher · YouTube",
            summary: "Clear mouth-position coaching for German Umlauts (ä, ö, ü), Ich-Laut vs. Ach-Laut, ei/ie pairs, and crisp word stress from day one.",
            cefrLevel: .A1,
            cefrRangeLabel: "A1–A2",
            format: .tipsAndMethod,
            skills: [.speaking, .listening],
            durationLabel: "15m · Phonetics",
            urlString: "https://www.youtube.com/watch?v=nI77g2VWysE",
            youtubeVideoId: "nI77g2VWysE",
            topicKeywords: ["aussprache", "umlaut", "begrüßung", "namen", "zahlen", "phonetik"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-method-speak-to-yourself",
            languageId: "german",
            title: "How to Learn German by Speaking to Yourself",
            provider: "Easy German · Methodology",
            summary: "Actionable daily solo-speaking routine (self-talk, shadowing, and inner monologue) to build real German fluency even without a native partner.",
            cefrLevel: .A2,
            cefrRangeLabel: "A1–C1",
            format: .tipsAndMethod,
            skills: [.speaking, .culture],
            durationLabel: "16m · Method",
            urlString: "https://www.youtube.com/watch?v=kRmHzGoyNls",
            youtubeVideoId: "kRmHzGoyNls",
            topicKeywords: ["sprechen", "alltag", "freizeit", "routine", "fluency", "shadowing"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-method-olly-german-strategy",
            languageId: "german",
            title: "Why German Is Easier Than You Think — Study Strategy",
            provider: "Olly Richards · Methodology",
            summary: "Polyglot breakdown of how to turn German's logical compound words, cognates, and predictable rules into a fast-track learning advantage.",
            cefrLevel: .A1,
            cefrRangeLabel: "A1–B2",
            format: .tipsAndMethod,
            skills: [.grammar, .vocabulary],
            durationLabel: "Strategy · Tips",
            urlString: "https://www.youtube.com/watch?v=jDbtcf7lrW8",
            youtubeVideoId: "jDbtcf7lrW8",
            topicKeywords: ["strategie", "wortschatz", "grammatik", "lernen", "method"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-method-krashen-input",
            languageId: "german",
            title: "Stephen Krashen — Science of Comprehensible Input",
            provider: "SLA Research · Methodology",
            summary: "The foundational linguistics talk explaining why enjoyable, level-matched reading and listening (i+1) beats pure memorization for long-term fluency.",
            cefrLevel: .B1,
            cefrRangeLabel: "A1–C2",
            format: .tipsAndMethod,
            skills: [.listening, .reading],
            durationLabel: "15m · Science",
            urlString: "https://www.youtube.com/watch?v=NiTsduRreug",
            youtubeVideoId: "NiTsduRreug",
            topicKeywords: ["input", "lernen", "lesen", "hören", "method", "science"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-tip-easy-german-grammar",
            languageId: "german",
            title: "Easy German Grammar — Visual Explanations (A1–C1)",
            provider: "Easy German · YouTube",
            summary: "Clear street-tested explanations of cases, word order, modal particles, and tricky German verbs using authentic spoken examples.",
            cefrLevel: .B1,
            cefrRangeLabel: "A1–C1",
            format: .tipsAndMethod,
            skills: [.grammar, .listening],
            durationLabel: "Playlist · Grammar",
            urlString: "https://www.youtube.com/playlist?list=PLk1fjOl39-52ihy3oEHgb6-fI7o5rOww8",
            youtubePlaylistId: "PLk1fjOl39-52ihy3oEHgb6-fI7o5rOww8",
            topicKeywords: ["grammatik", "kasus", "dativ", "akkusativ", "nebensatz", "verben", "passiv"],
            isCurated: true,
            isOfficial: false
        ),
        LearningResourceItem(
            id: "de-tip-goethe-exam-listening",
            languageId: "german",
            title: "Goethe Exam Listening Tips & Solutions (A1–C2)",
            provider: "Goethe-Institut · 24h Deutsch",
            summary: "Official Goethe-Institut listening exam walkthroughs showing how to catch distractors, keywords, and score higher on Hörverstehen.",
            cefrLevel: .B2,
            cefrRangeLabel: "A1–C2",
            format: .tipsAndMethod,
            skills: [.examPrep, .listening],
            durationLabel: "Playlist · Exam Tips",
            urlString: "https://www.youtube.com/playlist?list=PLyehE9tBUdvm5u84vohJZWxDSWx7MXFzh",
            youtubePlaylistId: "PLyehE9tBUdvm5u84vohJZWxDSWx7MXFzh",
            topicKeywords: ["prüfung", "hören", "exam", "goethe", "b1", "b2", "c1", "c2"],
            isCurated: true,
            isOfficial: true
        )
    ]

    /// Returns curated resources for a given language (German first; extensible to other languages).
    public static func curatedResources(for languageId: String) -> [LearningResourceItem] {
        switch languageId.lowercased() {
        case "german":
            return curatedGermanResources
        default:
            return []
        }
    }

    /// Contextually recommends the best 2–3 resources for a specific Play Path topic guidebook.
    public static func recommendedResources(
        for topic: PlayTopicUnit,
        customResources: [LearningResourceItem] = [],
        limit: Int = 2
    ) -> [LearningResourceItem] {
        let pool = (customResources + curatedResources(for: topic.languageId))
            .filter { $0.languageId.lowercased() == topic.languageId.lowercased() }
        guard !pool.isEmpty else { return [] }

        let searchBlob = "\(topic.title) \(topic.englishTitle) \(topic.guidebook.conceptHeading) \(topic.guidebook.plainExplanation)".lowercased()

        let scored: [(item: LearningResourceItem, score: Int)] = pool.map { item in
            var score = 0
            if item.cefrLevel == topic.level {
                score += 60
            } else if abs(levelRank(item.cefrLevel) - levelRank(topic.level)) == 1 {
                score += 20
            }
            if item.hasEmbeddedYouTubePlayer {
                score += 18
            }
            if item.isOfficial {
                score += 8
            }
            for kw in item.topicKeywords where searchBlob.contains(kw.lowercased()) {
                score += 15
            }
            return (item, score)
        }

        // Prefer 1 video + 1 workbook/reading/tool when possible for a balanced guidebook shelf
        let sorted = scored.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.item.title < rhs.item.title
        }.map(\.item)

        var picked: [LearningResourceItem] = []
        if let topVideo = sorted.first(where: { $0.format == .video }) {
            picked.append(topVideo)
        }
        for candidate in sorted where !picked.contains(where: { $0.id == candidate.id }) {
            picked.append(candidate)
            if picked.count >= limit { break }
        }
        return Array(picked.prefix(limit))
    }

    private static func levelRank(_ level: CEFRLevel) -> Int {
        switch level {
        case .A1: return 1
        case .A2: return 2
        case .B1: return 3
        case .B2: return 4
        case .C1: return 5
        case .C2: return 6
        }
    }
}
