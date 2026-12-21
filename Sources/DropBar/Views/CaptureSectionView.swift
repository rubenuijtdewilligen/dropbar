import SwiftUI

struct CaptureSectionView: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            button("capture.area", mode: .area)
            button("capture.window", mode: .window)
            button("capture.fullScreen", mode: .fullScreen)

            Toggle(isOn: $model.autoUploadScreenshots) {
                Text("capture.autoUpload", bundle: L10n.bundle)
            }
            .toggleStyle(.switch)
            .disabled(model.selectedUploaderID == nil)
        }
    }

    private func button(_ title: LocalizedStringKey, mode: ScreenshotMode) -> some View {
        Button {
            dismiss()
            model.takeScreenshot(mode)
        } label: {
            Text(title, bundle: L10n.bundle)
                .frame(maxWidth: .infinity)
        }
        .disabled(model.isBusy)
    }
}