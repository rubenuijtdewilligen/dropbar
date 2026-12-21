import Observation

@MainActor
@Observable
final class AppModel {
    private(set) var status: AppStatus = .ready

    @ObservationIgnored private let colorPicker = ColorPickerService()

    func pickColor() {
        status = .pickingColor
        colorPicker.pickColor { [weak self] hex in
            if let hex {
                self?.status = .copied(hex)
            } else {
                self?.status = .colorCancelled
            }
        }
    }
}