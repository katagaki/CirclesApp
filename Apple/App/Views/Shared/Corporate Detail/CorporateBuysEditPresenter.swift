import AXiS
import ORBiT
import SwiftUI

struct CorporateBuysEditPresenter: ViewModifier {

    @Environment(Unifier.self) var unifier
    @Environment(Events.self) var planner

    let booth: CorporateBooth
    @Binding var isEditing: Bool
    @Binding var assigningItem: SharedBuyItem?

    @State private var detentBeforeEditing: PresentationDetent?

    func body(content: Content) -> some View {
        content
            .sheet(item: $assigningItem) { item in
                SharedBuyAssignSheet(item: item)
            }
            .navigationDestination(isPresented: $isEditing) {
                BuysEditView(
                    circle: nil,
                    circleID: BuysDatabase.corporateEntryID(for: booth.id),
                    circleName: booth.name,
                    circleSpace: String(booth.boothNumber),
                    eventNumber: planner.activeEventNumber
                )
                .opacity(unifier.isMinimized ? 0.0 : 1.0)
                .toolbarVisibility(unifier.isMinimized ? .hidden : .visible, for: .navigationBar, .bottomBar)
            }
            .onChange(of: isEditing) { _, isOpen in
                guard unifier.displayMode == .sheet else { return }
                if isOpen {
                    detentBeforeEditing = unifier.selectedDetent
                    unifier.selectedDetent = .large
                } else {
                    if let detentBeforeEditing { unifier.selectedDetent = detentBeforeEditing }
                    detentBeforeEditing = nil
                }
            }
    }
}
