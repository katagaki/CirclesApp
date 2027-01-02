import AXiS
import SwiftUI

struct NaviReturnCard: View {

    @Environment(Database.self) var database
    @Environment(Navigator.self) var navigator

    @State private var circles: [Int: ComiketCircle] = [:]

    var body: some View {
        if navigator.returnUnavailable {
            Text("Route.Return.Unavailable")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        VStack(alignment: .leading, spacing: 8) {
            Section {
                savedStops
            } header: {
                Text("Route.Return.Title")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .padding(.horizontal, -3.5)
    }

    private var savedStops: some View {
        let stops = navigator.returnQueue.pending
        let circleIDs = stops.compactMap { $0.isCorporate ? nil : $0.circleID }
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(stops) { stop in
                if stop.id != stops.first?.id {
                    Divider()
                }
                NaviReturnRow(stop: stop, hall: stop.hallName(in: navigator.halls), circle: circles[stop.circleID])
            }
        }
        .padding(.horizontal, 14)
        .background(.fill.quaternary, in: .rect(cornerRadius: 20))
        .task(id: circleIDs) {
            circles = Dictionary(uniqueKeysWithValues: database.circles(circleIDs).map { ($0.id, $0) })
        }
    }
}
