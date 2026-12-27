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
        Toggle("Route.MarkVisited", isOn: Binding(get: { isVisited }, set: setVisited))
            .toggleStyle(.switch)
            .tint(Color("AccentColor"))
            .font(.subheadline.weight(.semibold))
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
