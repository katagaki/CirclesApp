import UIKit

extension Notification.Name {
    static let circleToolsQuickAction = Notification.Name("CircleTools.QuickAction")
}

class SceneDelegate: NSObject, UIWindowSceneDelegate {
    static var pendingQuickAction: String?

    private func queueQuickAction(_ type: String) {
        Self.pendingQuickAction = type
        NotificationCenter.default.post(name: .circleToolsQuickAction, object: type)
    }

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        if let shortcut = connectionOptions.shortcutItem {
            queueQuickAction(shortcut.type)
        }
        DispatchQueue.main.async {
            windowScene.keyWindow?.tintColor = UIColor(named: "AccentColor")
        }
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        queueQuickAction(shortcutItem.type)
        completionHandler(true)
    }
}
