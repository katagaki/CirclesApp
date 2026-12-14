import UIKit

extension Notification.Name {
    static let circleToolsQuickAction = Notification.Name("CircleTools.QuickAction")
}

class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        DispatchQueue.main.async {
            windowScene.keyWindow?.tintColor = UIColor(named: "AccentColor")
            if let shortcut = connectionOptions.shortcutItem {
                NotificationCenter.default.post(name: .circleToolsQuickAction, object: shortcut.type)
            }
        }
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        NotificationCenter.default.post(name: .circleToolsQuickAction, object: shortcutItem.type)
        completionHandler(true)
    }
}
