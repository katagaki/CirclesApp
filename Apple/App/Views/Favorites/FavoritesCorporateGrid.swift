import SwiftUI
import AXiS
import RADiUS

struct FavoritesCorporateGrid: View {

    @Environment(Favorites.self) var favorites

    let gridSpacing: CGFloat = 1.0

    let booths: [CorporateBooth]
    let columns: Int
    let onSelect: (CorporateBooth) -> Void
    let onDoubleTap: ((CorporateBooth) -> Void)?

    var gridItems: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: gridSpacing), count: max(1, columns - 1))
    }

    var groupedBooths: [(WebCatalogColor, [CorporateBooth])] {
        var byColor: [WebCatalogColor: [CorporateBooth]] = [:]
        for booth in booths {
            let color = favorites.corporateItems[booth.id]?.color ?? .uncolored
            byColor[color, default: []].append(booth)
        }
        return WebCatalogColor.allCases.compactMap { color in
            guard let list = byColor[color], !list.isEmpty else { return nil }
            return (color, list.sorted { $0.boothNumber < $1.boothNumber })
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0.0) {
            if favorites.isGroupedByColor {
                ForEach(groupedBooths, id: \.0) { color, colorBooths in
                    LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                        ForEach(colorBooths) { booth in
                            CorporateGridTile(booth: booth, onSelect: onSelect, onDoubleTap: onDoubleTap)
                        }
                    }
                    .background(color.backgroundColor().tertiary)
                }
            } else {
                LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                    ForEach(booths.sorted { $0.boothNumber < $1.boothNumber }) { booth in
                        CorporateGridTile(booth: booth, onSelect: onSelect, onDoubleTap: onDoubleTap)
                    }
                }
            }
        }
    }
}
