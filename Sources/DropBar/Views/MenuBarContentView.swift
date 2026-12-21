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

            CaptureSectionView(model: model)

            Divider()

            Button {
                model.pickColor()
            } label: {
                Text("menu.pickColor", bundle: L10n.bundle)
                    .frame(maxWidth: .infinity)
            }

            Button {
                model.uploadFile()
            } label: {
                Text("menu.uploadFile", bundle: L10n.bundle)
                    .frame(maxWidth: .infinity)
            }
            .disabled(model.selectedUploaderID == nil || model.isBusy)

            Button {
                model.shortenClipboardURL()
            } label: {
                Text("menu.shortenURL", bundle: L10n.bundle)
                    .frame(maxWidth: .infinity)
            }
            .disabled(model.selectedShortenerID == nil || model.isBusy)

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
            .disabled(model.isRecording || model.status == .savingRecording)
        }
        .padding(12)
        .frame(width: 260)
        .id(model.language)
    }
}