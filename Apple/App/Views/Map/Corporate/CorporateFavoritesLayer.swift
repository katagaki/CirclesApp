import SwiftUI
import AXiS
import RADiUS

struct CorporateFavoritesLayer: View {

    @Environment(Favorites.self) var favorites
    @Environment(Mapper.self) var mapper

    let layouts: [CorporateLayout]

    var colorPaths: [(WebCatalogColor, Path)] {
        var rectsByColor: [WebCatalogColor: Path] = [:]
        for layout in layouts {
            guard let item = favorites.corporateItems[layout.boothID] else { continue }
            var path = rectsByColor[item.color] ?? Path()
            path.addRect(layout.rect)
            rectsByColor[item.color] = path
        }
        return WebCatalogColor.allCases.compactMap { color in
            guard let path = rectsByColor[color] else { return nil }
            return (color, path)
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(colorPaths, id: \.0) { color, path in
                path.fill(color.backgroundColor())
            }
        }
        .frame(width: mapper.canvasSize.width, height: mapper.canvasSize.height)
        .opacity(0.45)
        .allowsHitTesting(false)
    }
}
