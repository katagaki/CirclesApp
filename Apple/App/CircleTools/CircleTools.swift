import Observation
import SwiftUI
import UIKit

@Observable
@MainActor
final class CircleTools {

    static let showsMapShortcutKey = "CircleTools.ShowMapShortcut"

    var activeTool: CircleTool? {
        didSet { DoubleTapVisitTip.isLocationMakerOpen = activeTool == .location }
    }
    var pendingTool: CircleTool?

    func open(_ tool: CircleTool, closing unifier: Unifier) {
        if unifier.isMyComiketPresenting {
            pendingTool = tool
            unifier.isMyComiketPresenting = false
        } else {
            activeTool = tool
        }
    }

    func handleMyComiketDismissed() {
        guard let pendingTool else { return }
        self.pendingTool = nil
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            activeTool = pendingTool
        }
    }

    func registerQuickActions() {
        UIApplication.shared.shortcutItems = [
            UIApplicationShortcutItem(
                type: CircleTool.register.shortcutType,
                localizedTitle: String(localized: "CircleTools.Register"),
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(templateImageName: "BoothRegister")
            ),
            UIApplicationShortcutItem(
                type: CircleTool.cuts.shortcutType,
                localizedTitle: String(localized: "CircleTools.Cuts"),
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(templateImageName: "CircleCut")
            ),
            UIApplicationShortcutItem(
                type: CircleTool.location.shortcutType,
                localizedTitle: String(localized: "CircleTools.Location"),
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(systemImageName: "mappin.and.ellipse")
            )
        ]
    }
}
