import SwiftUI

@main
struct XcodeCleanerApp: App {
    @State private var model = CleanerViewModel()

    var body: some Scene {
        Window("Xcode Cleaner", id: "main") {
            ContentView()
                .environment(model)
                .frame(minWidth: 900, minHeight: 560)
        }
        .defaultSize(width: 1100, height: 720)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(after: .newItem) {
                Button("다시 스캔") {
                    Task { await model.scanAll() }
                }
                .keyboardShortcut("r")
                .disabled(model.isScanningAny)
            }
        }

        Settings {
            SettingsView()
        }
    }
}
