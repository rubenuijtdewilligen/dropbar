import SwiftUI

@main
struct DropBarApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("DropBar", systemImage: "arrow.up.doc.on.clipboard") {
            MenuBarContentView(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}