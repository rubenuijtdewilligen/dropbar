import SwiftUI

struct ConfigSectionView: View {
    @Bindable var model: AppModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !model.uploaders.isEmpty {
                picker("config.uploader", selection: $model.selectedUploaderID, options: model.uploaders)
            }
            if !model.shorteners.isEmpty {
                picker("config.shortener", selection: $model.selectedShortenerID, options: model.shorteners)
            }

            Button {
                dismiss()
                openWindow(id: "settings")
                NSApp.activate()
            } label: {
                Text("menu.settings", bundle: L10n.bundle)
                    .frame(maxWidth: .infinity)
            }
            .keyboardShortcut(",")
        }
    }

    private func picker(
        _ title: LocalizedStringKey,
        selection: Binding<UUID?>,
        options: [StoredConfig]
    ) -> some View {
        Picker(selection: selection) {
            ForEach(options) { stored in
                Text(verbatim: stored.config.displayName)
                    .tag(Optional(stored.id))
            }
        } label: {
            Text(title, bundle: L10n.bundle)
        }
    }
}