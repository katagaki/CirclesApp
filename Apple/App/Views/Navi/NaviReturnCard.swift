import SwiftUI

struct NaviReturnCard: View {

    @Environment(Navigator.self) var navigator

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
                Text("Route.Return.Count.\(navigator.returnQueue.pending.count)")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .padding(.horizontal, -3.5)
    }

    private var savedStops: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(navigator.returnQueue.pending) { stop in
                if stop.id != navigator.returnQueue.pending.first?.id {
                    Divider()
                }
                let hall = stop.hallName(in: navigator.halls)
                let location = [hall, stop.spaceName].compactMap { $0 }.joined(separator: " ")
                let pill = CircleBlockPill(LocalizedStringKey(location))
                let name = Text(stop.name).font(.subheadline.weight(.medium))
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        pill
                        name
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        pill
                        name
                    }
                }
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 14)
        .background(.fill.quaternary, in: .rect(cornerRadius: 20))
    }
}
