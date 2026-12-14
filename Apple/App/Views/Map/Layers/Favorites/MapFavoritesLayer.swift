import SwiftUI
import RADiUS
import AXiS

struct MapFavoritesLayer: View {

    @Environment(\.colorScheme) var colorScheme
    @Environment(Database.self) var database
    @Environment(Favorites.self) var favorites
    @Environment(Mapper.self) var mapper

    @State var favoritePaths: [WebCatalogColor: Path] = [:]

    let spaceSize: Int

    @AppStorage(wrappedValue: true, "Customization.UseDarkModeMaps") var useDarkModeMaps: Bool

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

        func getGenericRect(layout: LayoutCatalogMapping, index: Int, total: Int) -> CGRect {
            let size = customSpaceSizes["\(layout.blockID)-\(layout.spaceNumber)"]
                ?? customSpaceSize
                ?? CGSize(width: CGFloat(spaceSize), height: CGFloat(spaceSize))
            let rectWidth: CGFloat
            let rectHeight: CGFloat

            switch layout.layoutType {
            case .aOnLeft, .aOnRight, .unknown:
                rectWidth = size.width / CGFloat(total)
                rectHeight = size.height
            case .aOnTop, .aOnBottom:
                rectWidth = size.width
                rectHeight = size.height / CGFloat(total)
            }

            let baseX = CGFloat(layout.positionX)
            let baseY = CGFloat(layout.positionY)
            let idx = CGFloat(index)

            if layout.layoutType == .aOnLeft || layout.layoutType == .aOnRight || layout.layoutType == .unknown {
                return CGRect(x: baseX + idx * rectWidth, y: baseY, width: rectWidth, height: rectHeight)
            } else {
                return CGRect(x: baseX, y: baseY + idx * rectHeight, width: rectWidth, height: rectHeight)
            }
        }

        for (layout, mapping) in layoutFavoriteWebCatalogIDMappings {
            let sortedIDs = mapping.keys.sorted {
                let lhsSuffix = spaceNumberSuffixes[$0] ?? 0
                let rhsSuffix = spaceNumberSuffixes[$1] ?? 0
                return lhsSuffix < rhsSuffix
            }

            let orderedIDs: [Int]
            switch layout.layoutType {
            case .aOnBottom, .aOnRight:
                orderedIDs = sortedIDs.reversed()
            default:
                orderedIDs = sortedIDs
            }

            let count = orderedIDs.count
            guard count > 0 else { continue }

            for (index, id) in orderedIDs.enumerated() {
                guard let color = mapping[id], let safeColor = color else { continue }
                let rect = getGenericRect(layout: layout, index: index, total: count)
                if colorRects[safeColor] == nil {
                    colorRects[safeColor] = Path()
                }
                colorRects[safeColor]?.addRect(rect)
            }
        }

        let finalPaths = colorRects

        await MainActor.run {
            withAnimation(.smooth.speed(2.0)) {
                self.favoritePaths = finalPaths
            }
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
