import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { sender.windows.first { $0.canBecomeMain }?.makeKeyAndOrderFront(nil) }; return true
    }
}

@main struct PaperaseApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var model = AppModel()
    var body: some Scene {
        WindowGroup("Paperase", id: "library") {
            ContentView().environmentObject(model)
                .preferredColorScheme(model.appearance == "Dark" ? .dark : model.appearance == "Light" ? .light : nil)
                .frame(minWidth: 1080, minHeight: 700)
        }
        .defaultSize(width: 1440, height: 920)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Generate Today’s Digest") { Task { await model.generate() } }.keyboardShortcut("g", modifiers: [.command, .shift]).disabled(model.busy)
                Button("Import Digest…") { model.importIssue() }.keyboardShortcut("i", modifiers: .command)
                Button("Export Issue as Markdown…") { model.exportIssue() }.keyboardShortcut("e", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .appSettings) { Button("Settings…") { model.showSettings = true }.keyboardShortcut(",", modifiers: .command) }
        }
        MenuBarExtra("Paperase", systemImage: "leaf") {
            MenuContent().environmentObject(model)
        }
    }
}

struct MenuContent: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) var openWindow
    var body: some View {
        Button("Open Paperase") { openWindow(id: "library"); NSApp.activate(ignoringOtherApps: true) }
        Text(model.automatic ? model.digestSchedule.label() : "Automatic generation is off")
        Button("Generate Today’s Digest") { Task { await model.generate() } }.disabled(model.busy)
        if model.busy { Button("Cancel Request") { model.runner.cancel() } }
        Divider()
        Button("Quit Paperase") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}
