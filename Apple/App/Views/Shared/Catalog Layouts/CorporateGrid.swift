import SwiftUI
import AXiS

struct CorporateGrid: View {

    let gridSpacing: CGFloat = 1.0

    var booths: [CorporateBooth]
    var columns: Int
    var showsOverlayWhenEmpty: Bool = true
    var onSelect: (CorporateBooth) -> Void
    var onDoubleTap: ((CorporateBooth) -> Void)?

    var gridItems: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: gridSpacing), count: max(1, columns - 1))
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                ForEach(booths) { booth in
                    CorporateGridTile(booth: booth, onSelect: onSelect, onDoubleTap: onDoubleTap)
                }
            }
        }
        .overlay {
            if booths.isEmpty && showsOverlayWhenEmpty {
                ContentUnavailableView.search
            }
        }
    }
}
