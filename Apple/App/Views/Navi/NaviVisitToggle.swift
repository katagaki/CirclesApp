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
        HStack(spacing: 8) {
            Toggle("Route.MarkVisited", isOn: Binding(get: { isVisited }, set: setVisited))
                .toggleStyle(.switch)
                .labelsHidden()
                .tint(Color("AccentColor"))
            Text("Route.MarkVisited")
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .onTapGesture { setVisited(!isVisited) }
                .accessibilityHidden(true)
        }
    }

    private func setVisited(_ visited: Bool) {
        guard visited != isVisited else { return }
        if stop.isCorporate {
            if visited {
                modelContext.insert(CorporateVisitEntry(eventNumber: eventNumber, boothID: stop.circleID, visitDate: .now))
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
