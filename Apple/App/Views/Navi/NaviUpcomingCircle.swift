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
    let isCompact: Bool
    let buys: GuideBuys

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var nameSize = 18.0
    @ScaledMetric(relativeTo: .subheadline) private var spaceSize = 14.0

    @State var circle: ComiketCircle?
    @State var booth: CorporateBooth?

    var favoriteMemo: String {
        if stop.isCorporate {
            let memo = favorites.corporateItems[stop.circleID]?.memo ?? ""
            return memo.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let memo = favorites.wcIDMappedItems?[stop.id]?.favorite.memo ?? ""
        return memo.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        let memo = favoriteMemo
        HStack(alignment: .top, spacing: 11) {
            if stop.isCorporate {
                UnifiedRouteCorporateCut(booth: booth)
            } else {
                UnifiedRouteCircleCut(circle: circle)
            }
            VStack(alignment: .leading, spacing: 10) {
                destination
                if !memo.isEmpty {
                    Divider()
                    Text(memo)
                        .font(.subheadline)
                        .lineSpacing(1.5)
                        .lineLimit(isCompact ? 3 : nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .accessibilityLabel(Text("Shared.Memo.Favorites"))
                        .accessibilityValue(Text(memo))
                } else if isCompact && !buys.previewItems.isEmpty {
                    Divider()
                    NaviBuysPreview(buys: buys)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(13)
        .background(Color(uiColor: .quaternarySystemFill), in: .rect(cornerRadius: 20))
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

    private var destination: some View {
        let layout = typeSize >= .xxxLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 7))
        return layout {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    if stop.isCorporate {
                        CircleBlockPill("Shared.Building.Corporate")
                    }
                    Text(stop.spaceName)
                        .font(.system(size: spaceSize, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                Text(stop.name)
                    .font(.system(size: nameSize, weight: .bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.9)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isArrival, let eventNumber = navigator.activeEventNumber {
                NaviVisitToggle(stop: stop, eventNumber: eventNumber)
                    .layoutPriority(1)
            }
        }
    }
}
