import SwiftUI

@main
struct DropBarApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("DropBar", systemImage: model.isRecording ? "record.circle.fill" : "arrow.up.doc.on.clipboard") {
            MenuBarContentView(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}