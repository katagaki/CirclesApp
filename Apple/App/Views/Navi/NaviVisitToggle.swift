import SwiftData
import SwiftUI

struct NaviVisitToggle: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var visits: [CirclesVisitEntry]
    @Query private var boothVisits: [CorporateVisitEntry]

    let stop: RouteStop
    let eventNumber: Int

    init(stop: RouteStop, eventNumber: Int) {
        self.stop = stop
        self.eventNumber = eventNumber
        let id = stop.circleID
        _visits = Query(filter: #Predicate { $0.eventNumber == eventNumber && $0.circleID == id })
        _boothVisits = Query(filter: #Predicate { $0.eventNumber == eventNumber && $0.boothID == id })
    }

    private var isVisited: Bool {
        stop.isCorporate ? !boothVisits.isEmpty : !visits.isEmpty
    }

    var body: some View {
        Button {
            setVisited(!isVisited)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isVisited ? "checkmark.circle.fill" : "circle")
                    .font(.body.weight(.medium))
                    .foregroundStyle(isVisited ? Color.accentColor : .secondary)
                    .accessibilityHidden(true)
                Text("Route.MarkVisited")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(isVisited ? Color.accentColor : .primary)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .frame(minHeight: 34)
            .background(Color(uiColor: .secondarySystemFill), in: .capsule)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isVisited ? .isSelected : [])
    }

    private func setVisited(_ visited: Bool) {
        guard visited != isVisited else { return }
        if stop.isCorporate {
            if visited {
                let visit = CorporateVisitEntry(eventNumber: eventNumber, boothID: stop.circleID, visitDate: .now)
                modelContext.insert(visit)
            } else {
                for visit in boothVisits { modelContext.delete(visit) }
            }
        } else if visited {
            modelContext.insert(CirclesVisitEntry(eventNumber: eventNumber, circleID: stop.circleID, visitDate: .now))
        } else {
            for visit in visits { modelContext.delete(visit) }
        }
    }
}
