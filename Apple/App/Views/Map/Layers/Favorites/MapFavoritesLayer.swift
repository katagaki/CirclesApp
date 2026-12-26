import SwiftUI
import RADiUS
import AXiS

struct MapFavoritesLayer: View {

    @Environment(Database.self) var database
    @Environment(Favorites.self) var favorites
    @Environment(Mapper.self) var mapper

    @State var favoritePaths: [WebCatalogColor: Path] = [:]

    let spaceSize: Int

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(WebCatalogColor.allCases, id: \.self) { color in
                if let path = favoritePaths[color] {
                    path.fill(color.backgroundColor())
                }
            }
        }
        .frame(width: mapper.canvasSize.width, height: mapper.canvasSize.height)
        .opacity(0.5)
        .allowsHitTesting(false)
        .onAppear {
            Task {
                await reloadFavorites()
            }
        }
        .onChange(of: mapper.layouts) {
            Task.detached {
                await reloadFavorites()
            }
        }
        .onChange(of: favorites.items) {
            Task.detached {
                await reloadFavorites()
            }
        }
    }

    func reloadFavorites() async {
        let actor = DataFetcher(database: database.getTextDatabase())

        let layoutFavoriteWebCatalogIDMappings = mapFavoriteMappings(mapper.layouts)

        let webCatalogIDs = Array(Set(layoutFavoriteWebCatalogIDMappings.values.flatMap { $0.keys }))

        let spaceNumberSuffixes = await actor.spaceNumberSuffixes(forWebCatalogIDs: webCatalogIDs)

        var colorRects: [WebCatalogColor: Path] = [:]

        let customSpaceSize = await MainActor.run { mapper.customSpaceSize }
        let customSpaceSizes = await MainActor.run { mapper.customSpaceSizes }

        for (layout, mapping) in layoutFavoriteWebCatalogIDMappings {
            let orderedIDs = layout.ordered(mapping.keys, suffixes: spaceNumberSuffixes)

            let count = orderedIDs.count
            guard count > 0 else { continue }

            for (index, id) in orderedIDs.enumerated() {
                guard let color = mapping[id], let safeColor = color else { continue }
                let cellSize = customSpaceSizes["\(layout.blockID)-\(layout.spaceNumber)"]
                    ?? customSpaceSize
                    ?? CGSize(width: CGFloat(spaceSize), height: CGFloat(spaceSize))
                let rect = layout.rect(index: index, total: count, cellSize: cellSize)
                if colorRects[safeColor] == nil {
                    colorRects[safeColor] = Path()
                }
                colorRects[safeColor]?.addRect(rect)
            }
        }

        let finalPaths = colorRects

        withAnimation(.smooth.speed(2.0)) {
            self.favoritePaths = finalPaths
        }
    }

    func mapFavoriteMappings(
        _ mappings: [LayoutCatalogMapping: [Int]]
    ) -> [LayoutCatalogMapping: [Int: WebCatalogColor?]] {
        guard let webCatalogIDMappedItems = favorites.wcIDMappedItems else {
            return [:]
        }

        var webCatalogIDToLayout: [Int: LayoutCatalogMapping] = [:]
        for (layout, webCatalogIDs) in mappings {
            for webCatalogID in webCatalogIDs {
                webCatalogIDToLayout[webCatalogID] = layout
            }
        }

        var layoutFavoriteWebCatalogIDMappings: [LayoutCatalogMapping: [Int: WebCatalogColor?]] = [:]
        for (layout, webCatalogIDs) in mappings {
            layoutFavoriteWebCatalogIDMappings[layout] = Dictionary(
                uniqueKeysWithValues: webCatalogIDs.map { ($0, nil) }
            )
        }

        for (webCatalogID, favoriteItem) in webCatalogIDMappedItems {
            if let matchedLayout = webCatalogIDToLayout[webCatalogID] {
                layoutFavoriteWebCatalogIDMappings[matchedLayout]?[webCatalogID] = favoriteItem.favorite.color
            }
        }

        return layoutFavoriteWebCatalogIDMappings
    }
}
