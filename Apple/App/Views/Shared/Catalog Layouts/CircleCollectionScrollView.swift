import SwiftUI

struct CircleCollectionScrollView<Content: View>: View {

    let corporateGrid: FavoritesCorporateGrid?
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0.0) {
                if let corporateGrid {
                    CircleBlockPill("Shared.Building.Corporate", size: .large)
                        .padding(.horizontal, 12.0)
                        .padding(.vertical, 8.0)
                    corporateGrid
                    Divider()
                }
                content
            }
        }
    }
}
