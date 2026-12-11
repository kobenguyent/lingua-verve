import XCTest
import LinguaVerveCore
#if os(macOS)
import AppKit
import SwiftUI
import LinguaVerveUI
#endif

final class MemoryPalaceTests: XCTestCase {

    func testGenderAnchorDetectionForGermanAndFrench() {
        XCTAssertEqual(MemoryPalaceService.detectGenderAnchor(term: "der Chef", languageId: "german"), .masculine)
        XCTAssertEqual(MemoryPalaceService.detectGenderAnchor(term: "die Zeitung", languageId: "german"), .feminine)
        XCTAssertEqual(MemoryPalaceService.detectGenderAnchor(term: "das Gift", languageId: "german"), .neuter)
        XCTAssertEqual(MemoryPalaceService.detectGenderAnchor(term: "bekommen", languageId: "german"), .none)
        XCTAssertEqual(MemoryPalaceService.detectGenderAnchor(term: "le bureau", languageId: "french"), .masculine)
        XCTAssertEqual(MemoryPalaceService.detectGenderAnchor(term: "la nation", languageId: "french"), .feminine)
    }

    @MainActor
    func testFalseFriendsPalaceAndScenePresetsDecodeFromBundledCurriculum() {
        let store = CurriculumStore()
        let deck = MemoryPalaceService.buildFalseFriendsPalace(items: store.bundle.falseFriends)
        XCTAssertEqual(deck.id, "palace-hall-of-traps")
        XCTAssertEqual(deck.stations.count, 6)
        XCTAssertNotNil(deck.stations.first?.trapNote)

        let presets = store.bundle.tips.compactMap { $0.visual?.scenePreset }
        XCTAssertTrue(presets.contains(.germanV2Machine))
        XCTAssertTrue(presets.contains(.tenseWaveFlash))
        XCTAssertTrue(presets.contains(.vocalTractSagittal))
        XCTAssertTrue(presets.contains(.japaneseGivingArrows))
    }

    #if os(macOS)
    @MainActor
    func testWaveABAndMemoryPalaceViewsFitCleanlyAt160PercentScale() {
        let store = CurriculumStore()
        let palace = MemoryPalaceService.buildFalseFriendsPalace(items: store.bundle.falseFriends)

        let view = VStack(alignment: .leading, spacing: 14) {
            InteractiveSyntaxMachineView()
            TwoWayDoorwaySceneView()
            EnglishAtOnIn3DSceneView()
            TenseFilmstripView(languageId: "french")
            VocalTractSceneView(languageId: "german")
            MemoryPalaceRoomView(deck: palace)
        }
        .padding(16)
        .frame(width: 780)
        .environment(\.appFontScale, 1.6)

        let host = NSHostingView(rootView: view)
        let size = host.fittingSize
        XCTAssertGreaterThan(size.height, 400)
        XCTAssertLessThan(size.height, 5200, "Interactive scenes + Memory Palace should not explode vertically")
    }
    #endif
}
