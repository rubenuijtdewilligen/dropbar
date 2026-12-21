import SwiftUI

struct MenuBarContentView: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: "DropBar")
                .font(.headline)

            Text(model.status.message)
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()

            Button {
                model.pickColor()
            } label: {
                Text("menu.pickColor", bundle: L10n.bundle)
                    .frame(maxWidth: .infinity)
            }

            Divider()

            ConfigSectionView(model: model)

            Divider()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text("menu.quit", bundle: L10n.bundle)
                    .frame(maxWidth: .infinity)
            }
            .keyboardShortcut("q")
        }
        .padding(12)
        .frame(width: 260)
    }
}