import SwiftUI

enum PasteDestination: String, CaseIterable, Sendable {
    case uploader
    case official
    case custom
}

struct SettingsView: View {
    @Bindable var model: AppModel
    @State private var destination: PasteDestination
    @State private var customURL: String

    init(model: AppModel) {
        self.model = model
        if let config = model.pasteConfig {
            let normalized = config.normalizedBaseURL
            if normalized == "https://api.pastes.dev" || normalized == "https://pastes.dev" {
                _destination = State(initialValue: .official)
                _customURL = State(initialValue: "")
            } else {
                _destination = State(initialValue: .custom)
                _customURL = State(initialValue: config.baseURL)
            }
        } else {
            _destination = State(initialValue: .uploader)
            _customURL = State(initialValue: "")
        }
    }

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

            Divider()

            Picker(selection: $destination) {
                Text("settings.paste.uploader", bundle: L10n.bundle).tag(PasteDestination.uploader)
                Text(verbatim: "pastes.dev").tag(PasteDestination.official)
                Text("settings.paste.custom", bundle: L10n.bundle).tag(PasteDestination.custom)
            } label: {
                Text("settings.paste.title", bundle: L10n.bundle)
            }
            .onChange(of: destination) { _, _ in
                applyDestination()
            }

            if destination == .custom {
                TextField(
                    text: $customURL,
                    prompt: Text(verbatim: "https://p.rbnu.nl")
                ) {
                    Text("settings.paste.url", bundle: L10n.bundle)
                }
                .onChange(of: customURL) { _, _ in
                    applyDestination()
                }
                .onChange(of: model.pasteConfig) { _, newConfig in
                    syncFromModel(newConfig)
                }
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

    private func applyDestination() {
        switch destination {
        case .uploader:
            model.pasteConfig = nil
        case .official:
            model.pasteConfig = PasteConfig(
                baseURL: "https://api.pastes.dev",
                viewBaseURL: "https://pastes.dev"
            )
        case .custom:
            let trimmed = customURL.trimmingCharacters(in: .whitespacesAndNewlines)
            model.pasteConfig = trimmed.isEmpty
                ? nil
                : PasteConfig(baseURL: trimmed, viewBaseURL: nil)
        }
    }

    private func syncFromModel(_ config: PasteConfig?) {
        if let config {
            let normalized = config.normalizedBaseURL
            if normalized == "https://api.pastes.dev" || normalized == "https://pastes.dev" {
                destination = .official
                customURL = ""
            } else {
                destination = .custom
                customURL = config.baseURL
            }
        } else {
            destination = .uploader
            customURL = ""
        }
    }
}