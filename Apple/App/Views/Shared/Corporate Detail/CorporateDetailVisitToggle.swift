import SwiftData
import SwiftUI
import AXiS

struct CorporateDetailVisitToggle: View {

    @Environment(\.modelContext) var modelContext
    @Environment(Events.self) var planner

    @Query var visits: [CorporateVisitEntry]

    let booth: CorporateBooth
    var size: CGFloat = 44.0

    var currentVisit: CorporateVisitEntry? {
        visits.first(where: { $0.boothID == booth.id && $0.eventNumber == planner.activeEventNumber })
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if currentVisit != nil {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.white, Color.accentColor)
                    .padding(6.0)
            }
            Color.clear
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .onTapGesture {
            toggleVisited()
        }
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(currentVisit != nil ? "Shared.MarkNotVisited" : "Shared.MarkVisited")
        .sensoryFeedback(.impact(weight: .light), trigger: currentVisit != nil)
    }

    func toggleVisited() {
        if let currentVisit {
            modelContext.delete(currentVisit)
        } else {
            modelContext.insert(
                CorporateVisitEntry(
                    eventNumber: planner.activeEventNumber,
                    boothID: booth.id,
                    visitDate: .now
                )
            )
        }
    }
}
