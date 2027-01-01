import AXiS
import SwiftUI

/// Detour, back and forward keep the same place on every step, so they can be tapped
/// without looking; they only grey out when a step has nothing for them to do.
struct NaviStepToolbar: ToolbarContent {

    @Environment(Database.self) var database
    @Environment(Navigator.self) var navigator

    var isOnStep: Bool {
        navigator.currentStep != nil && !navigator.isFinished && !navigator.isTrapped && !navigator.isPlanning
    }

    var body: some ToolbarContent {
        ToolbarItem(placement: .bottomBar) {
            Button("Route.Blocked") {
                navigator.reportBlocked(database: database)
            }
            .disabled(!isOnStep || !navigator.canReportBlocked)
        }
        ToolbarSpacer(.fixed, placement: .bottomBar)
        ToolbarItemGroup(placement: .bottomBar) {
            Button("Route.Previous", systemImage: "chevron.backward") {
                navigator.previous(database: database)
            }
            .disabled(!navigator.canGoBack)
            Button(
                "Route.Next",
                systemImage: "chevron.forward"
            ) {
                navigator.next(database: database)
            }
            .disabled(!isOnStep)
            .alert(
                Text("Route.Skip.Title.\(navigator.currentStop?.spaceName ?? "")"),
                isPresented: Bindable(navigator).isSkipAlertPresented,
                presenting: navigator.currentStop
            ) { stop in
                Button("Route.Skip") {
                    navigator.next(database: database, confirmingSkip: stop.circleID)
                }
                Button(role: .cancel) {}
            } message: { _ in
                Text("Route.Skip.Message")
            }
        }
    }
}
