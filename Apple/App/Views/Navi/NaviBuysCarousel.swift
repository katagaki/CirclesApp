import ORBiT
import SwiftUI

/// The Buys at the circle the route is heading to, with the same actions as in the Buys tab.
struct NaviBuysCarousel: View {

    let buys: GuideBuys
    let onReload: () -> Void

    @State var expandedImage: UIImage?
    @State var assignmentTarget: SharedBuyItem?

    @State var width: CGFloat = 0.0

    /// How far a grouped list's row content sits inside its section, so tiles here come out
    /// the same size as in the Buys tab's grid.
    let listRowInset: CGFloat = 15.5

    /// How far a grouped list's sections reach past the content beside them.
    let sectionOutset: CGFloat = 3.5

    var tileWidth: CGFloat {
        BuyItemGridMetrics.tileWidth(in: width + (sectionOutset - listRowInset) * 2.0)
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
        .contentMargins(.horizontal, listRowInset, for: .scrollContent)
        .contentMargins(.vertical, 14.0, for: .scrollContent)
        .scrollIndicators(.hidden)
        .background(.fill.quaternary, in: .rect(cornerRadius: 26.0))
        .clipShape(.rect(cornerRadius: 26.0))
        .padding(.horizontal, -sectionOutset)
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
