import SwiftData
import SwiftUI
import TipKit
import AXiS

struct CircleDetailVisitToggle<Swipe: Gesture>: View {

    @Environment(\.modelContext) var modelContext
    @Environment(Events.self) var planner

    @Query var visits: [CirclesVisitEntry]

    var circle: ComiketCircle
    let canSwitchCuts: Bool
    let swipe: Swipe

    var currentVisit: CirclesVisitEntry? {
        visits.first(where: { $0.circleID == circle.id && $0.eventNumber == planner.activeEventNumber })
    }

    var body: some View {
        let tip = CircleCutVisitTip(canSwitchCuts: canSwitchCuts)
        Color.clear
            .contentShape(Rectangle())
            .simultaneousGesture(swipe.exclusively(before: TapGesture().onEnded {
                toggleVisited()
            }))
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { toggleVisited() }
            .popoverTip(tip)
            .accessibilityLabel(currentVisit != nil ? "Shared.MarkNotVisited" : "Shared.MarkVisited")
            .sensoryFeedback(.impact(weight: .light), trigger: currentVisit != nil)
    }

    func toggleVisited() {
        CircleCutVisitTip(canSwitchCuts: canSwitchCuts).invalidate(reason: .actionPerformed)
        if let currentVisit {
            modelContext.delete(currentVisit)
        } else {
            modelContext.insert(
                CirclesVisitEntry(
                    eventNumber: planner.activeEventNumber,
                    circleID: circle.id,
                    visitDate: .now
                )
            )
        }
    }
}
