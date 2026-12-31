import AXiS
import SwiftUI

/// The circle the route is heading to, shown on every step so the visitor always knows
/// where the directions lead.
struct NaviUpcomingCircle: View {

    @Environment(Database.self) var database
    @Environment(Navigator.self) var navigator
    @Environment(Favorites.self) var favorites

    let stop: RouteStop
    let isArrival: Bool
    let totalNeeded: Decimal?

    @State var circle: ComiketCircle?
    @State var booth: CorporateBooth?

    var favoriteMemo: String {
        if stop.isCorporate {
            let memo = favorites.corporateItems[stop.circleID]?.memo ?? ""
            return memo.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let webCatalogID = circle?.extendedInformation?.webCatalogID else { return "" }
        let memo = favorites.wcIDMappedItems?[webCatalogID]?.favorite.memo ?? ""
        return memo.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12.0) {
            if stop.isCorporate {
                UnifiedRouteCorporateCut(booth: booth)
            } else {
                UnifiedRouteCircleCut(circle: circle)
            }
            VStack(alignment: .leading, spacing: 8.0) {
                VStack(alignment: .leading, spacing: 6.0) {
                    HStack(spacing: 5.0) {
                        if stop.isCorporate {
                            CircleBlockPill("Shared.Building.Corporate")
                        }
                        CircleBlockPill(LocalizedStringKey(stop.spaceName))
                    }
                    Text(stop.name)
                        .font(.headline)
                        .lineLimit(2)
                    if let totalNeeded {
                        LabeledContent("Navi.Buys.TotalNeeded") {
                            Text(verbatim: "¥\(totalNeeded.formatted(.number))")
                                .fontWeight(.bold)
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                        }
                        .font(.subheadline)
                    }
                }
                if !favoriteMemo.isEmpty {
                    InfoStackSection(
                        title: "Shared.Memo.Favorites",
                        contents: favoriteMemo,
                        canTranslate: false,
                        showContextMenu: false
                    )
                    .lineLimit(3)
                }
                Spacer(minLength: 0.0)
                if isArrival, let eventNumber = navigator.activeEventNumber {
                    NaviVisitToggle(stop: stop, eventNumber: eventNumber)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 80.0, alignment: .topLeading)
        }
        .padding(12.0)
        .background(.fill.quaternary, in: .rect(cornerRadius: 26.0))
        .padding(.horizontal, -3.5)
        .task(id: "\(stop.isCorporate)-\(stop.circleID)") {
            if stop.isCorporate {
                circle = nil
                booth = database.corporateBooth(stop.circleID)
            } else {
                booth = nil
                circle = database.circles([stop.circleID]).first
            }
        }
    }
}
