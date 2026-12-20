import SwiftUI

struct MenuBarContentView: View {
    @Binding var statusMessage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("DropBar")
                .font(.headline)

            Text("Status: \(statusMessage)")
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()

            Button("Pick Color (Coming soon)") {
                statusMessage = "Color picker not wired yet"
            }

            Button("Shorten Clipboard URL (Coming soon)") {
                statusMessage = "URL shortener not wired yet"
            }

            Divider()

            Button("Quit DropBar") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .padding(8)
    }
}
