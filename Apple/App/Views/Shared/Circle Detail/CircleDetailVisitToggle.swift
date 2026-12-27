import SwiftData
import SwiftUI
import TipKit
import AXiS

struct CircleDetailVisitToggle: View {

    @Environment(\.modelContext) var modelContext
    @Environment(Events.self) var planner

    @Query var visits: [CirclesVisitEntry]

    var circle: ComiketCircle
    let canSwitchCuts: Bool

    var currentVisit: CirclesVisitEntry? {
        visits.first(where: { $0.circleID == circle.id && $0.eventNumber == planner.activeEventNumber })
    }

    var body: some View {
        let tip = CircleCutVisitTip(canSwitchCuts: canSwitchCuts)
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture {
                toggleVisited()
                tip.invalidate(reason: .actionPerformed)
            }
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .popoverTip(tip)
            .accessibilityLabel(currentVisit != nil ? "Shared.MarkNotVisited" : "Shared.MarkVisited")
            .sensoryFeedback(.impact(weight: .light), trigger: currentVisit != nil)
    }

    func toggleVisited() {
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
