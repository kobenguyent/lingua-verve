import SwiftUI
#if os(macOS)
import AppKit
#endif
import LinguaVerveCore
import LinguaVerveUI

#if os(macOS)
final class LinguaVerveAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Ensure attached SwiftUI modal sheets (e.g. UpdateSheetView) never block Cmd+Q or updater quit.
        for window in sender.windows {
            if let sheet = window.attachedSheet {
                window.endSheet(sheet)
                sheet.orderOut(nil)
            }
            if window.isSheet {
                window.orderOut(nil)
            }
        }
        if sender.modalWindow != nil {
            sender.abortModal()
        }
        return .terminateNow
    }
}
#endif

@main
struct LinguaVerveApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(LinguaVerveAppDelegate.self) private var appDelegate
    #endif
    @State private var store = CurriculumStore()
    @State private var showDiagnosticSheet = false
    @State private var showFalseFriendsSheet = false
    @State private var showAISettingsSheet = false

    var body: some Scene {
        WindowGroup("LinguaVerve", id: "main") {
            RootNavigationView(
                store: store,
                showDiagnosticSheet: $showDiagnosticSheet,
                showFalseFriendsSheet: $showFalseFriendsSheet,
                showAISettingsSheet: $showAISettingsSheet
            )
            .frame(minWidth: 720, minHeight: 540)
            .sheet(isPresented: $store.isUpdateSheetPresented) {
                UpdateSheetView(store: store)
                    .applyAppFontScale(store)
            }
            .task {
                await store.startPeriodicUpdateChecks()
            }
        }
        #if os(macOS)
        .defaultSize(width: 1260, height: 820)
        .windowToolbarStyle(.unified(showsTitle: true))
        #endif
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    Task { await store.checkForUpdates(manual: true) }
                }
            }

            CommandGroup(after: .toolbar) {
                Button("Increase Text Size") { store.increaseFontScale() }
                    .keyboardShortcut("+", modifiers: [.command])
                    .disabled(store.fontScale >= CurriculumStore.maxFontScale - 0.001)
                Button("Decrease Text Size") { store.decreaseFontScale() }
                    .keyboardShortcut("-", modifiers: [.command])
                    .disabled(store.fontScale <= CurriculumStore.minFontScale + 0.001)
                Button("Reset Text Size (100%)") { store.resetFontScale() }
                    .keyboardShortcut("0", modifiers: [.command])
                    .disabled(abs(store.fontScale - 1.0) < 0.01)
                Divider()
            }

            CommandMenu("Polyglot Academy") {
                Button("Intensive Courses (A1–C2)") { store.activeWorkspace = .courses }
                    .keyboardShortcut("1", modifiers: [.command])
                Button("Scored Level Pre-Test") { store.activeWorkspace = .pretest }
                    .keyboardShortcut("2", modifiers: [.command])
                Button("4-Skill Exam Simulator") { store.activeWorkspace = .simulator }
                    .keyboardShortcut("3", modifiers: [.command])
                Button("AI 4-Skill Coach") { store.activeWorkspace = .aiCoach }
                    .keyboardShortcut("4", modifiers: [.command])
                Button("Progress & Test History") { store.activeWorkspace = .progress }
                    .keyboardShortcut("5", modifiers: [.command])
                Button("Field Manual (Tips)") { store.activeWorkspace = .manual }
                    .keyboardShortcut("6", modifiers: [.command])

                Divider()

                Button("Connect Local / Cloud AI…") { showAISettingsSheet = true }
                    .keyboardShortcut("a", modifiers: [.command, .shift])
                Button("CEFR Quick Check…") { showDiagnosticSheet = true }
                    .keyboardShortcut("d", modifiers: [.command])
                Button("False Friends & Cognates…") { showFalseFriendsSheet = true }
                    .keyboardShortcut("f", modifiers: [.command, .shift])
            }
        }

        #if os(macOS)
        MenuBarExtra("LinguaVerve", systemImage: "globe.europe.africa.fill") {
            MenuBarPopoverView(store: store)
                .applyAppFontScale(store)
        }
        .menuBarExtraStyle(.window)
        #endif
    }
}
