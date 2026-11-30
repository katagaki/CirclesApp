import CoreGraphics
import Foundation

extension WalkableMap {

    /// Builds a walkable map for the corporate booth floor plan, keeping each floor
    /// (such as South 4F and West 4F) walkable and joining them with a portal so routes
    /// can cross between floors.
    static func buildCorporate(
        image: CGImage,
        tables: [RouteTable]
    ) -> (map: WalkableMap, halls: [RouteHall])? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0, !tables.isEmpty, let raster = MapRaster(image: image) else { return nil }

        let thick = Morphology.open(raster.dark, width: width, height: height, size: 7)
        let walls = Morphology.dilate(thick, width: width, height: height, kernel: (5, 5))
        let zones = Morphology.open(raster.fillOrDark, width: width, height: height, size: 31)

        var tableMask = [Bool](repeating: false, count: width * height)
        for table in tables {
            fill(&tableMask, rect: table.rect, width: width, height: height)
        }

        let edges = EdgeDetector.edges(gray: raster.neutralGray, width: width, height: height)
        let enclosed = enclosedRegions(edges: edges, walls: walls, width: width, height: height)

        var blocked = [UInt8](repeating: 0, count: width * height)
        for index in 0..<(width * height)
        where walls[index] > 0 || raster.dark[index] > 0 || zones[index] > 0 || tableMask[index] || enclosed[index] > 0 {
            blocked[index] = 255
        }

        let size = cellSize
        let rows = height / size
        let columns = width / size
        var blockedFraction = [Float](repeating: 0.0, count: rows * columns)
        let cellArea = Float(size * size)
        for row in 0..<rows {
            for column in 0..<columns {
                var blockedCount = 0
                for y in (row * size)..<(row * size + size) {
                    let base = y * width
                    for x in (column * size)..<(column * size + size) {
                        if blocked[base + x] > 0 { blockedCount += 1 }
                    }
                }
                blockedFraction[row * columns + column] = Float(blockedCount) / cellArea
            }
        }

        let clusters = floorClusters(of: tables)
        let pad = 12
        var walkable = [Bool](repeating: false, count: rows * columns)
        var floorHalls: [RouteHall] = []
        var floorCells: [[GridPoint]] = []

        for (clusterIndex, cluster) in clusters.enumerated() {
            guard let firstRect = cluster.first?.rect else { continue }
            let bounds = cluster.dropFirst().reduce(firstRect) { $0.union($1.rect) }
            let minRowLimit: Int
            if clusterIndex > 0, let prevMaxY = clusters[clusterIndex - 1].map(\.rect.maxY).max() {
                minRowLimit = max(0, Int((prevMaxY + bounds.minY) / 2.0) / size + 2)
            } else {
                minRowLimit = max(0, Int(bounds.minY) / size - pad)
            }
            let maxRowLimit: Int
            if clusterIndex + 1 < clusters.count, let nextMinY = clusters[clusterIndex + 1].map(\.rect.minY).min() {
                maxRowLimit = min(rows - 1, Int((bounds.maxY + nextMinY) / 2.0) / size - 2)
            } else {
                maxRowLimit = min(rows - 1, Int(bounds.maxY) / size + pad)
            }
            let minColLimit = max(0, Int(bounds.minX) / size - pad)
            let maxColLimit = min(columns - 1, Int(bounds.maxX) / size + pad)

            var mask = [Bool](repeating: false, count: rows * columns)
            for row in minRowLimit...maxRowLimit {
                for column in minColLimit...maxColLimit {
                    let idx = row * columns + column
                    if blockedFraction[idx] < 0.05 {
                        mask[idx] = true
                    }
                }
            }

            let component = GridLabels.largestComponent(of: mask, rows: rows, columns: columns)
            var cells: [GridPoint] = []
            for row in minRowLimit...maxRowLimit {
                for column in minColLimit...maxColLimit {
                    let idx = row * columns + column
                    if component[idx] {
                        walkable[idx] = true
                        cells.append(GridPoint(row: row, column: column))
                    }
                }
            }
            guard !cells.isEmpty else { continue }

            let hallRect = CGRect(
                x: CGFloat(minColLimit * size),
                y: CGFloat(minRowLimit * size),
                width: CGFloat((maxColLimit - minColLimit + 1) * size),
                height: CGFloat((maxRowLimit - minRowLimit + 1) * size)
            )
            floorHalls.append(RouteHall(name: floorName(for: cluster), rect: hallRect))
            floorCells.append(cells)
        }

        let clearance = distanceToObstacle(walkable, rows: rows, columns: columns)
        let stepCost = clearance.map { 1.0 + 3.0 / max($0, 1.0) }
        let (islandLabels, islands) = islandsOf(tables: tables, rows: rows, columns: columns)

        var map = WalkableMap(
            rows: rows, columns: columns, walkable: walkable, clearance: clearance,
            stepCost: stepCost, islandLabels: islandLabels, islands: islands, doors: []
        )

        var doors: [RouteDoor] = []
        if floorCells.count > 1 {
            for (index, cells) in floorCells.enumerated() {
                let targetRow = index == 0
                    ? (cells.map(\.row).max() ?? 0)
                    : (cells.map(\.row).min() ?? 0)
                let edgeCells = cells.filter { abs($0.row - targetRow) <= 3 }
                let sorted = edgeCells.sorted { $0.column < $1.column }
                if let doorCell = sorted.isEmpty ? cells.first : sorted[sorted.count / 2] {
                    let pt = map.center(of: doorCell)
                    doors.append(RouteDoor(
                        cell: doorCell,
                        sign: CGRect(x: pt.x - 1, y: pt.y - 1, width: 2, height: 2),
                        edge: .bottom
                    ))
                }
            }
        }
        map = map.with(doors: doors)
        return (map, floorHalls)
    }

    /// Splits booths into separate floor plans whenever a wide horizontal gap with no booths
    /// separates them (such as South 4F above West 4F).
    private static func floorClusters(of tables: [RouteTable]) -> [[RouteTable]] {
        let sorted = tables.sorted { $0.rect.minY < $1.rect.minY }
        guard let first = sorted.first else { return [] }
        var clusters: [[RouteTable]] = [[first]]
        var currentMaxY = first.rect.maxY
        for table in sorted.dropFirst() {
            if table.rect.minY - currentMaxY > 150.0 {
                clusters.append([table])
                currentMaxY = table.rect.maxY
            } else {
                clusters[clusters.count - 1].append(table)
                currentMaxY = max(currentMaxY, table.rect.maxY)
            }
        }
        return clusters
    }

    private static func floorName(for tables: [RouteTable]) -> String {
        let numbers = tables.compactMap { Int($0.blockName) }
        let southCount = numbers.filter { (2000...2999).contains($0) }.count
        let westCount = numbers.filter { (1000...1999).contains($0) }.count
        if southCount > westCount && southCount > 0 {
            return "南4F"
        }
        if westCount > southCount && westCount > 0 {
            return "西4F"
        }
        return ""
    }
}
