import SwiftUI

struct LandscapeSheetSize: UIViewControllerRepresentable {
    let window: CGSize

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.window = window
        controller.updateSize()
    }

    final class Controller: UIViewController {
        var window: CGSize = .zero

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            updateSize()
        }

        func updateSize() {
            guard window.width > window.height, window.height > 0 else { return }
            var owner = parent
            while let controller = owner {
                if controller.sheetPresentationController != nil {
                    // A width alone leaves a sheet launched in landscape at the system default.
                    let size = CGSize(width: MapSheetLayout.preferredWidth(in: window.width), height: window.height)
                    if controller.preferredContentSize != size {
                        controller.preferredContentSize = size
                    }
                    return
                }
                owner = controller.parent
            }
        }
    }
}
