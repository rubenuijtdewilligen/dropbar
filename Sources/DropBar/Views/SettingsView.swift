import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker(selection: $model.language) {
                Text("settings.system", bundle: L10n.bundle).tag(AppLanguage.system)
                Text(verbatim: "English").tag(AppLanguage.en)
                Text(verbatim: "Nederlands").tag(AppLanguage.nl)
            } label: {
                Text("settings.language", bundle: L10n.bundle)
            }

            Divider()

            ForEach(model.configs) { stored in
                HStack {
                    Text(verbatim: stored.config.displayName)
                    Spacer()
                    Button(role: .destructive) {
                        model.removeConfig(stored)
                    } label: {
                        Text("config.remove", bundle: L10n.bundle)
                    }
                }
            }

            Button {
                model.importConfigs()
            } label: {
                Text("config.import", bundle: L10n.bundle)
            }

            Text(model.status.message)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 380)
        .navigationTitle(Text("settings.title", bundle: L10n.bundle))
        .id(model.language) // Redraw when the language changes
    }
}