import SwiftUI

struct ConfigSectionView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !model.uploaders.isEmpty {
                picker("config.uploader", selection: $model.selectedUploaderID, options: model.uploaders)
            }
            if !model.shorteners.isEmpty {
                picker("config.shortener", selection: $model.selectedShortenerID, options: model.shorteners)
            }

            Button {
                model.importConfigs()
            } label: {
                Text("config.import", bundle: L10n.bundle)
                    .frame(maxWidth: .infinity)
            }

            if !model.configs.isEmpty {
                Menu {
                    ForEach(model.configs) { stored in
                        Button(stored.config.displayName) {
                            model.removeConfig(stored)
                        }
                    }
                } label: {
                    Text("config.remove", bundle: L10n.bundle)
                }
            }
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