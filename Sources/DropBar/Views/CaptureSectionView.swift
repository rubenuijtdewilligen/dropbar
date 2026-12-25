import SwiftUI

struct CaptureSectionView: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            button("capture.area", mode: .area)
            button("capture.window", mode: .window)
            button("capture.fullScreen", mode: .fullScreen)

            if model.isRecording {
                Button {
                    model.stopRecording()
                } label: {
                    Text("record.stop", bundle: L10n.bundle)
                        .frame(maxWidth: .infinity)
                }
                .tint(.red)
                .buttonStyle(.borderedProminent)
                .disabled(model.isBusy)
            } else {
                recordButton("record.area", mode: .area)
                recordButton("record.window", mode: .window)
                recordButton("record.fullScreen", mode: .fullScreen)
            }

            Toggle(isOn: $model.saveRecordingAsGIF) {
                Text("record.saveAsGIF", bundle: L10n.bundle)
            }
            .toggleStyle(.switch)

            Toggle(isOn: $model.includeDropBarInRecordings) {
                Text("record.includeDropBar", bundle: L10n.bundle)
            }
            .toggleStyle(.switch)

            Toggle(isOn: $model.dimOutsideRecordingArea) {
                Text("record.dimOutsideArea", bundle: L10n.bundle)
            }
            .toggleStyle(.switch)

            Toggle(isOn: $model.recordSystemAudio) {
                Text("record.systemAudio", bundle: L10n.bundle)
            }
            .toggleStyle(.switch)

            Toggle(isOn: $model.recordMicrophone) {
                Text("record.microphone", bundle: L10n.bundle)
            }
            .toggleStyle(.switch)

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
        .disabled(model.isBusy || model.isRecording)
    }

    private func recordButton(_ title: LocalizedStringKey, mode: RecordingMode) -> some View {
        Button {
            dismiss()
            model.startRecording(mode)
        } label: {
            Text(title, bundle: L10n.bundle)
                .frame(maxWidth: .infinity)
        }
        .disabled(model.isBusy || model.isRecording)
    }
}