import UIKit

@MainActor
enum CutShareSheet {
    static func present(_ fileURL: URL) {
        let activityController = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        guard let windowScene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive && $0.keyWindow != nil }),
              let root = windowScene.keyWindow?.rootViewController else { return }
        var presenter = root
        while let presented = presenter.presentedViewController {
            presenter = presented
        }
        activityController.popoverPresentationController?.sourceView = presenter.view
        let bounds = presenter.view.bounds
        activityController.popoverPresentationController?.sourceRect = CGRect(
            x: bounds.midX, y: bounds.midY, width: 1, height: 1
        )
        presenter.present(activityController, animated: true)
    }
}
