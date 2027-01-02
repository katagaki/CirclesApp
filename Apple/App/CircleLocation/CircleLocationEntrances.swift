import AXiS
import Foundation

actor CircleLocationEntrances {
    private let database: Database
    private var cache: [String: [CGPoint]] = [:]

    init(database: Database) {
        self.database = database
    }

    func nearest(to map: CircleLocationMap, in area: RouteHall?, hall: ComiketHall, day: Int) async throws -> CGPoint? {
        let starts = try await points(for: hall, on: day, spaces: map.spaces)
        let center = map.center
        return starts.filter { point in
            guard let area else { return true }
            return (area.rect.minX..<area.rect.maxX).contains(point.x)
        }.min { hypot($0.x - center.x, $0.y - center.y) < hypot($1.x - center.x, $1.y - center.y) }
    }

    private func points(
        for hall: ComiketHall, on day: Int, spaces: [CircleLocationMap.Space]
    ) async throws -> [CGPoint] {
        let key = "\(day)-\(hall.rawValue)"
        if let cached = cache[key] { return cached }
        let entrances = hall.entrances
        if case .signs = entrances { return [] }
        try Task.checkCancellation()
        let band = EntranceFinder.scale * EntranceFinder.edgeBand
        guard let image = await database.mapImageAsync(for: hall, on: day, usingHighDefinition: true)?.cgImage,
              image.width >= band, image.height >= band else { return [] }
        try Task.checkCancellation()
        let points: [CGPoint]
        if case .fixed(let horizontal, let vertical) = entrances {
            points = [CGPoint(x: horizontal * CGFloat(image.width), y: vertical * CGFloat(image.height))]
        } else {
            guard let raster = MapRaster(image: image), raster.dark.contains(255) else { return [] }
            let tables = spaces.map { space in
                let direction = space.layout.layoutType
                return RouteTable(
                    rect: space.rect, blockName: space.block,
                    opensSideways: direction != .aOnTop && direction != .aOnBottom
                )
            }
            let finder = EntranceFinder(raster: raster, width: image.width, height: image.height, tables: tables)
            points = finder.starts(for: entrances)
        }
        cache[key] = points
        return points
    }
}
