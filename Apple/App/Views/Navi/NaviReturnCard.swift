import AXiS
import SwiftUI

struct NaviReturnCard: View {
    @Environment(Database.self) var database
    @Environment(Navigator.self) var navigator

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    heading
                    Spacer(minLength: 0)
                    action
                }
                VStack(alignment: .leading, spacing: 8) {
                    heading
                    action
                }
            }
            if navigator.returnUnavailable {
                Text("Route.Return.Unavailable")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(navigator.returnQueue.pending) { stop in
                let hall = stop.hallName(in: navigator.halls)
                let location = [hall, stop.spaceName].compactMap { $0 }.joined(separator: " ")
                let pill = CircleBlockPill(LocalizedStringKey(location)).lineLimit(1).minimumScaleFactor(0.8)
                let name = Text(stop.name).font(.subheadline.weight(.medium))
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        pill
                        name
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        pill
                        name
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var heading: some View {
        Label("Route.Return.Title", systemImage: "arrow.counterclockwise")
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
    }

    private var action: some View {
        Button("Route.Return.Start") {
            navigator.circleBack(database: database)
        }
        .buttonStyle(.glassProminent)
    }
}
