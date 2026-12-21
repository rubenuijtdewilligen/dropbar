import SwiftUI

@main
struct DropBarApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView(model: model)
        } label: {
            Image(nsImage: Logo.menuBarImage(recording: model.isRecording))
                .accessibilityLabel("DropBar")
        }
        .menuBarExtraStyle(.window)

        Window(Text("settings.title", bundle: L10n.bundle), id: "settings") {
            SettingsView(model: model)
        }
        .windowResizability(.contentSize)
    }
}