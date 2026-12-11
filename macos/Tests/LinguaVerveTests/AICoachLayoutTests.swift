import XCTest
import SwiftUI
#if os(macOS)
import AppKit
#endif
@testable import LinguaVerveCore
@testable import LinguaVerveUI

@MainActor
final class AICoachLayoutTests: XCTestCase {
    #if os(macOS)
    func testFlowLayoutDoesNotExplodeVerticallyOnZeroWidthMinimumProbe() {
        _ = NSApplication.shared
        let pills = FlowLayout(spacing: 8, lineSpacing: 8) {
            Button {} label: { Label("Auto-Speak", systemImage: "speaker.wave.2.fill") }
                .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: true, accent: BrandTheme.emeraldMint))
            Button {} label: { Label("Apple Intelligence · On-Device", systemImage: "cpu") }
                .buttonStyle(GoldenGateGlassPillButtonStyle(isSelected: true, accent: BrandTheme.emeraldMint))
        }
        let hc = NSHostingController(rootView: pills)
        hc.sizingOptions = []

        let zeroWidthSize = hc.sizeThatFits(in: CGSize(width: 0, height: 820))
        let wideSize = hc.sizeThatFits(in: CGSize(width: 600, height: 820))

        XCTAssertEqual(zeroWidthSize.width, 0, accuracy: 1.0)
        XCTAssertLessThanOrEqual(
            zeroWidthSize.height,
            wideSize.height + 4.0,
            "FlowLayout zero-width minimum-size probe must not wrap labels into a vertical tower (got \(zeroWidthSize.height)pt vs single-row \(wideSize.height)pt)"
        )
    }

    func testAICoachWorkspaceFitsWithinWindowBoundsWithoutToolbarOverlap() {
        _ = NSApplication.shared

        let testCases: [(name: String, size: CGSize, fontScale: CGFloat)] = [
            ("default-1260x820", CGSize(width: 1260, height: 820), 1.0),
            ("minimum-720x540", CGSize(width: 720, height: 540), 1.0),
            ("large-text-160pct", CGSize(width: 1260, height: 820), 1.6)
        ]

        for testCase in testCases {
            let store = CurriculumStore(
                defaults: UserDefaults(suiteName: "AICoachLayoutTests.\(testCase.name).\(UUID().uuidString)")!,
                currentAppVersion: "1.0.0"
            )
            store.courseLanguageId = "german"
            store.aiCoachLevel = .B1
            store.aiCoachSkill = .speaking
            store.setFontScale(testCase.fontScale)
            store.activeWorkspace = .aiCoach

            let rootView = RootNavigationView(
                store: store,
                showDiagnosticSheet: .constant(false),
                showFalseFriendsSheet: .constant(false),
                showAISettingsSheet: .constant(false)
            )
            let hc = NSHostingController(rootView: rootView)
            hc.sizingOptions = []

            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: testCase.size),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.isReleasedWhenClosed = false
            window.toolbarStyle = .unified
            window.contentViewController = hc
            window.setFrame(NSRect(origin: .zero, size: testCase.size), display: true)

            for _ in 0..<8 {
                window.layoutIfNeeded()
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.03))
            }

            let fitted = hc.sizeThatFits(in: testCase.size)
            XCTAssertLessThanOrEqual(
                fitted.height,
                testCase.size.height + 1.0,
                "[\(testCase.name)] RootNavigationView on AI Coach overflowed window height (\(fitted.height) > \(testCase.size.height)), which shifts headerControls under the unified macOS toolbar"
            )
            XCTAssertLessThanOrEqual(
                fitted.width,
                testCase.size.width + 1.0,
                "[\(testCase.name)] RootNavigationView on AI Coach overflowed window width (\(fitted.width) > \(testCase.size.width))"
            )
            window.close()
        }
    }
    #endif
}
