import ORBiT
import SwiftUI

/// The Buys at the circle the route is heading to, with the same actions as in the Buys tab.
struct NaviBuysCarousel: View {

    let buys: GuideBuys
    let onReload: () -> Void

    @State var expandedImage: UIImage?
    @State var assignmentTarget: SharedBuyItem?

    @State var width: CGFloat = 0.0

    var tileWidth: CGFloat {
        BuyItemGridMetrics.tileWidth(in: width - BuyItemGridMetrics.spacing * 2)
    }

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: BuyItemGridMetrics.spacing) {
                ForEach(buys.ownItems) { item in
                    MyBuyItemTile(item: item, expandedImage: $expandedImage, onReload: onReload)
                        .frame(width: tileWidth)
                }
                ForEach(buys.sharedItems) { item in
                    SharedBuyItemTile(
                        item: item,
                        onAssign: { assignmentTarget = item },
                        onViewPhoto: { expandedImage = $0 }
                    )
                    .frame(width: tileWidth)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, BuyItemGridMetrics.spacing, for: .scrollContent)
        .contentMargins(.vertical, 14.0, for: .scrollContent)
        .scrollIndicators(.hidden)
        .background(.fill.quaternary, in: .rect(cornerRadius: 26.0))
        .clipShape(.rect(cornerRadius: 26.0))
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .fullScreenCover(item: Binding(
            get: { expandedImage.map { ExpandedBuyImage(image: $0) } },
            set: { if $0 == nil { expandedImage = nil } }
        )) { item in
            BuyItemImageViewer(image: item.image)
        }
        .sheet(item: $assignmentTarget) { item in
            SharedBuyAssignSheet(item: item)
        }
    }
}
