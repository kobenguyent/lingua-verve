import XCTest
import LinguaVerveCore
#if os(macOS)
import AppKit
import SwiftUI
import LinguaVerveUI
#endif

final class ExplanationVisualTests: XCTestCase {

    func testFormulaParserHandlesGermanAndJapaneseBranches() {
        let deBranches = ExplanationVisualParser.parseFormulaBranches("Subject + V2 (haben) + Object + Partizip II")
        XCTAssertEqual(deBranches.count, 1)
        XCTAssertEqual(deBranches[0].tokens.map(\.text), ["Subject", "V2 (haben)", "Object", "Partizip II"])
        XCTAssertEqual(deBranches[0].tokens[1].tone, .amber)
        XCTAssertEqual(deBranches[0].tokens[3].tone, .emerald)

        let jaBranches = ExplanationVisualParser.parseFormulaBranches("[Topic] は [Noun] です | じゃありません")
        XCTAssertEqual(jaBranches.count, 2)
        XCTAssertEqual(jaBranches[0].tokens.map(\.text), ["[Topic]", "は", "[Noun]", "です"])
        XCTAssertEqual(jaBranches[0].tokens[1].role, "Particle")
        XCTAssertEqual(jaBranches[1].tokens[0].role, "Negation")
    }

    func testWordDiffHandlesGermanAndJapanese() {
        let deDiff = ExplanationVisualParser.computeWordDiff(original: "Ich gehe in dem Park", corrected: "Ich gehe in den Park")
        XCTAssertTrue(deDiff.contains { $0.kind == .removed && $0.text == "dem" })
        XCTAssertTrue(deDiff.contains { $0.kind == .added && $0.text == "den" })

        let jaDiff = ExplanationVisualParser.computeWordDiff(original: "図書館に本を読みます", corrected: "図書館で本を読みます")
        XCTAssertTrue(jaDiff.contains { $0.kind == .removed && $0.text == "に" })
        XCTAssertTrue(jaDiff.contains { $0.kind == .added && $0.text == "で" })
    }

    func testCoachReplyExtractsVisualAndStripsFromTTS() {
        let raw = """
        Heute gehe ich in den Park. Kommst du mit?

        [COACH NOTE] Use Akkusativ (in den Park) for motion.
        [VISUAL]{"kind":"decision-flow","title":"Wohin vs Wo","items":[{"badge":"Wohin?","label":"Akkusativ","example":"in den Park","tone":"amber"},{"badge":"Wo?","label":"Dativ","example":"im Park","tone":"teal"}]}[/VISUAL]
        """

        let parsed = AIClientService.parseCoachReply(raw, skill: .speaking)
        XCTAssertNotNil(parsed.visual)
        XCTAssertEqual(parsed.visual?.kind, .decisionFlow)
        XCTAssertEqual(parsed.visual?.items.count, 2)
        XCTAssertEqual(parsed.spokenText, "Heute gehe ich in den Park. Kommst du mit?")
        XCTAssertFalse(parsed.spokenText.contains("VISUAL"))
        XCTAssertFalse(parsed.displayBody.contains("VISUAL"))
        XCTAssertTrue(parsed.coachNote?.contains("Akkusativ") == true)
    }

    func testMalformedVisualBlockDegradesSafelyWithoutLeakingToTTS() {
        let raw = """
        Bonjour, comment allez-vous?
        [VISUAL]{malformed json[/VISUAL]
        """
        let parsed = AIClientService.parseCoachReply(raw, skill: .speaking)
        XCTAssertNil(parsed.visual)
        XCTAssertEqual(parsed.spokenText, "Bonjour, comment allez-vous?")
        XCTAssertFalse(parsed.displayBody.contains("malformed"))
    }

    @MainActor
    func testBundledCurriculumDecodesCuratedVisuals() {
        let store = CurriculumStore()
        let tipsWithVisuals = store.bundle.tips.filter { $0.visual != nil || $0.diagramType != nil }
        XCTAssertGreaterThanOrEqual(tipsWithVisuals.count, 30)

        var sectionVisuals = 0
        for course in store.bundle.intensiveCourses {
            for mod in course.modules {
                for sec in mod.lesson?.sections ?? [] {
                    if sec.visual != nil { sectionVisuals += 1 }
                }
            }
        }
        XCTAssertGreaterThanOrEqual(sectionVisuals, 8)
    }

    #if os(macOS)
    @MainActor
    func testVisualComponentsFitWithinWidthAt160PercentFontScale() {
        let sampleVisual = ExplanationVisual(
            kind: .sentenceBracket,
            title: "V2 Verb Bracket",
            items: [
                ExplanationVisualItem(label: "Heute", badge: "Pos 1", tone: .sky),
                ExplanationVisualItem(label: "muss", badge: "V2", tone: .amber),
                ExplanationVisualItem(label: "ich Deutsch", badge: "Mid", tone: .indigo),
                ExplanationVisualItem(label: "lernen.", badge: "End", tone: .emerald),
            ],
            arcs: [ExplanationVisualArc(from: 1, to: 3, label: "Satzklammer", tone: .amber)],
            caption: "Conjugated verb stays in Position 2."
        )

        let stack = VStack(alignment: .leading, spacing: 12) {
            FormulaRailView(formula: "Subject + V2 (haben) + Object + Partizip II")
            CorrectionDiffView(original: "Ich gehe in dem Park", corrected: "Ich gehe in den Park")
            ExplanationVisualView(visual: sampleVisual, languageId: "german")
            SkillBalanceRadarView(reading: 78, listening: 64, writing: 55, speaking: 72)
        }
        .padding(16)
        .frame(width: 720)
        .environment(\.appFontScale, 1.6)

        let host = NSHostingView(rootView: stack)
        let fitted = host.fittingSize
        XCTAssertGreaterThan(fitted.height, 200)
        XCTAssertLessThan(fitted.height, 2600, "Visual stack should not explode vertically at 160% scale")
    }
    #endif
}
