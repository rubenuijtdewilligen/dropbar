import SwiftUI

struct MenuBarContentView: View {
    @Binding var statusMessage: String
    @State private var colorPickerService = ColorPickerService()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("DropBar")
                .font(.headline)

            Text("Status: \(statusMessage)")
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()

            Button("Pick Color") {
                statusMessage = "Picking color..."
                colorPickerService.pickColor { hex in
                    if let hex {
                        statusMessage = "Copied \(hex)"
                    } else {
                        statusMessage = "Color selection cancelled"
                    }
                }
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
