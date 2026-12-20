import SwiftUI

@main
struct DropBarApp: App {
    @State private var statusMessage: String = "Ready"

    var body: some Scene {
        MenuBarExtra("DropBar", systemImage: "arrow.up.doc.on.clipboard") {
            MenuBarContentView(statusMessage: $statusMessage)
        }
    }
}
