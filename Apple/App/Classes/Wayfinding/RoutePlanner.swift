import CoreGraphics

nonisolated enum RoutePlanner {

    static func plan(
        map baseMap: WalkableMap, stops requests: [RouteStopRequest], origin: CGPoint?,
        closures: [RouteClosure] = [], halls: [RouteHall] = []
    ) -> PlannedRoute? {
        let (blockedCells, closureLines) = seal(closures, in: baseMap)
        let map = baseMap.blocking(blockedCells)
        var pathfinder = Pathfinder(map: map)
        let boundaries = zip(halls, halls.dropFirst()).map { ($0.rect.maxX + $1.rect.minX) / 2.0 }
        let doors = map.doors.filter { door in
            !door.isSign || !boundaries.contains { abs($0 - door.sign.midX) < 160.0 }
        }
        pathfinder.portals = portals(between: doors, in: map)
        let doorsByCell = Dictionary(doors.map { (map.index($0.cell), $0) }, uniquingKeysWith: { first, _ in first })
        let doorName: (GridPoint) -> String = { cell in
            guard let door = doorsByCell[map.index(cell)] else { return "" }
            let point = CGPoint(x: door.sign.midX, y: door.sign.midY)
            if let containing = halls.first(where: { $0.rect.contains(point) }) {
                return containing.name
            }
            return halls.first { $0.rect.minX <= door.sign.midX && door.sign.midX < $0.rect.maxX }?.name ?? ""
        }
        let outside: (GridPoint, GridPoint) -> [CGPoint] = { from, to in
            guard let exit = doorsByCell[map.index(from)], let entry = doorsByCell[map.index(to)] else {
                return [map.center(of: from), map.center(of: to)]
            }
            return [map.center(of: from), CGPoint(x: exit.sign.midX, y: exit.sign.midY),
                    CGPoint(x: entry.sign.midX, y: entry.sign.midY), map.center(of: to)]
        }
        var candidates: [(request: RouteStopRequest, cell: GridPoint, point: CGPoint, axis: CGPoint?)] = []
        for request in requests {
            if let access = access(for: request, in: map) {
                candidates.append((request, access.cell, access.point, access.axis))
            }
        }
        guard !candidates.isEmpty else { return nil }

        let originCell = origin.flatMap { map.nearestWalkable(to: map.cell(at: $0)) }
        let candidateFields = candidates.map { pathfinder.costs(from: $0.cell) }

        // A closure can cut a stop off entirely. Only the stops reachable from where the
        // walk starts are kept; the rest are reported so the visitor knows why they vanished.
        let reachCounts = candidates.indices.map { from in
            candidates.indices.filter { candidateFields[from][map.index(candidates[$0].cell)].isFinite }.count
        }
        let hub = candidates.indices.max { reachCounts[$0] < reachCounts[$1] } ?? 0
        let reachable: [Int] = candidates.indices.filter { index in
            if let originCell { return candidateFields[index][map.index(originCell)].isFinite }
            return candidateFields[hub][map.index(candidates[index].cell)].isFinite
        }
        let skippedSpaces = candidates.indices.filter { !reachable.contains($0) }.map { candidates[$0].request.spaceName }
        let stops = reachable.map { candidates[$0] }
        let fields = reachable.map { candidateFields[$0] }
        guard !stops.isEmpty else {
            return PlannedRoute(stops: [], legs: [], steps: [], origin: nil, closures: closureLines,
                                outsidePaths: [], skippedSpaces: skippedSpaces)
        }

        let costs = stops.indices.map { from in
            stops.indices.map { to in fields[from][map.index(stops[to].cell)] }
        }
        let (order, entrance) = order(
            from: originCell, through: doors, in: map, fields: fields, costs: costs, ranks: stops.map(\.request.rank)
        )

        let narrator = RouteNarrator(map: map, doorName: doorName, outside: outside)
        var outsidePaths: [[CGPoint]] = []
        var plannedStops: [RouteStop] = []
        var legs: [[CGPoint]] = []
        var steps: [RouteStep] = []
        var current = originCell ?? entrance?.cell
        var currentPoint = originCell.map { map.center(of: $0) }
            ?? entrance.map { CGPoint(x: $0.sign.midX, y: $0.sign.midY) }
        if let entrance, let signPoint = currentPoint {
            steps.append(RouteStep(id: 0, stopIndex: 0, blocks: 0, action: .entrance(hall: doorName(entrance.cell)),
                                   path: [signPoint, map.center(of: entrance.cell)]))
        }
        pathfinder.wear = [Float](repeating: 0, count: map.walkable.count)
        for (position, index) in order.enumerated() {
            let stop = stops[index]
            let center = CGPoint(x: stop.request.spaceRect.midX, y: stop.request.spaceRect.midY)
            let addStop: (CGPoint) -> Void = { point in
                plannedStops.append(RouteStop(
                    id: stop.request.webCatalogID, circleID: stop.request.circleID, name: stop.request.name,
                    spaceName: stop.request.spaceName, accessPoint: point, spaceCenter: center,
                    colorRawValue: stop.request.colorRawValue, isCorporate: stop.request.isCorporate
                ))
            }
            guard let from = current, let fromPoint = currentPoint else {
                addStop(stop.point)
                legs.append([stop.point])
                steps.append(RouteStep(id: steps.count, stopIndex: position, blocks: 0, action: .begin,
                                       path: [stop.point]))
                current = stop.cell
                currentPoint = stop.point
                continue
            }
            let cells = pathfinder.path(from: from, to: stop.cell)
            let path = cells.isEmpty ? [stop.cell] : cells
            wear(path, in: map, into: &pathfinder.wear)
            let segments = RouteNarrator.segments(of: path)
            var leg: [CGPoint] = []
            for (segmentIndex, segment) in segments.enumerated() {
                if let lastCell = leg.isEmpty ? nil : segments[segmentIndex - 1].last, let first = segment.first {
                    let walk = outside(lastCell, first)
                    outsidePaths.append(walk)
                    leg += walk.dropFirst().dropLast()
                }
                var points = segment.map { map.center(of: $0) }
                if segmentIndex == 0 { points.insert(fromPoint, at: 0) }
                let isLast = segmentIndex == segments.count - 1
                if isLast { points.append(stop.point) }
                leg += RouteStraightener.straighten(points, arrivalAxis: isLast ? stop.axis : nil)
            }
            let arrival = leg.last ?? stop.point
            addStop(arrival)
            legs.append(leg)
            steps += narrator.steps(for: path, stopIndex: position, spaceCenter: center, firstID: steps.count)
            current = stop.cell
            currentPoint = arrival
        }
        return PlannedRoute(stops: plannedStops, legs: legs, steps: steps, origin: originCell.map { map.center(of: $0) },
                            closures: closureLines, outsidePaths: outsidePaths, skippedSpaces: skippedSpaces)
    }

    private static func order(
        from originCell: GridPoint?, through doors: [RouteDoor], in map: WalkableMap,
        fields: [[Float]], costs: [[Float]], ranks: [Int]
    ) -> (order: [Int], entrance: RouteDoor?) {
        if let originCell {
            let startCosts = fields.map { $0[map.index(originCell)] }
            return (StopOrderer.order(costs: costs, startCosts: startCosts, ranks: ranks), nil)
        }
        if let best = bestEntrance(through: doors, in: map, fields: fields, costs: costs, ranks: ranks) {
            return (best.order, best.door)
        }
        return (StopOrderer.order(costs: costs, startCosts: fields.map { _ in 0 }, ranks: ranks), nil)
    }

    /// Without knowing where the visitor stands, they are taken to be outside the hall, so
    /// the walk starts at whichever entrance makes the whole route shortest.
    private static func bestEntrance(
        through doors: [RouteDoor], in map: WalkableMap, fields: [[Float]], costs: [[Float]], ranks: [Int]
    ) -> (door: RouteDoor, order: [Int])? {
        var best: (door: RouteDoor, order: [Int], length: Float)?
        for door in doors where map.isWalkable(door.cell) {
            let startCosts = fields.map { $0[map.index(door.cell)] }
            guard startCosts.allSatisfy(\.isFinite) else { continue }
            let order = StopOrderer.order(costs: costs, startCosts: startCosts, ranks: ranks)
            let length = StopOrderer.length(of: order, costs: costs, startCosts: startCosts)
            if best == nil || length < best!.length {
                best = (door, order, length)
            }
        }
        return best.map { ($0.door, $0.order) }
    }

    /// The cells each active closure blocks, and the line drawn across each on the map.
    static func seal(_ closures: [RouteClosure], in map: WalkableMap) -> (cells: [GridPoint], lines: [RouteClosureLine]) {
        var lines: [RouteClosureLine] = []
        var blocked: [GridPoint] = []
        for closure in closures where closure.isActive {
            if let boundaryX = closure.hallBoundaryX {
                let cells = map.boundaryCells(atX: boundaryX)
                blocked += cells
                let rows = cells.map(\.row)
                if let top = rows.min(), let bottom = rows.max() {
                    let size = CGFloat(WalkableMap.cellSize)
                    lines.append(RouteClosureLine(
                        id: closure.id,
                        from: CGPoint(x: boundaryX, y: CGFloat(top) * size),
                        to: CGPoint(x: boundaryX, y: CGFloat(bottom + 1) * size)
                    ))
                }
                continue
            }
            let cells = map.closureCells(at: closure.point, across: closure.across)
            blocked += cells
            if let line = line(through: cells, in: map) {
                lines.append(RouteClosureLine(id: closure.id, from: line.0, to: line.1))
            }
        }
        return (blocked, lines)
    }

    /// Doors on the same wall open onto the same concourse, so a visitor can leave by one
    /// and come back in by another. The walk outside costs its length plus a fixed charge
    /// for the queue at each door, so routes only go outside when the way inside is shut
    /// or much longer.
    static let outsidePenalty: Float = 120.0

    /// What walking a cell again costs on top of its usual step. A cell in the middle of an
    /// aisle costs about 2, so retracing a stretch costs nearly twice as much as a fresh one.
    static let wearPenalty: Float = 1.5

    /// Marks a leg's cells and the lanes beside them as walked, so a later leg running
    /// alongside it one cell over still counts as the same stretch of aisle.
    private static func wear(_ path: [GridPoint], in map: WalkableMap, into wear: inout [Float]) {
        for cell in path {
            for dy in -1...1 {
                for dx in -1...1 {
                    let neighbour = GridPoint(row: cell.row + dy, column: cell.column + dx)
                    guard map.contains(neighbour) else { continue }
                    wear[map.index(neighbour)] = wearPenalty
                }
            }
        }
    }

    private static func portals(between doors: [RouteDoor], in map: WalkableMap) -> [Int: [(to: Int, cost: Float)]] {
        var portals: [Int: [(to: Int, cost: Float)]] = [:]
        let size = CGFloat(WalkableMap.cellSize)
        for exit in doors where map.isWalkable(exit.cell) {
            for entry in doors where entry != exit && entry.edge == exit.edge && map.isWalkable(entry.cell) {
                let distance = hypot(exit.sign.midX - entry.sign.midX, exit.sign.midY - entry.sign.midY) / size
                portals[map.index(exit.cell), default: []].append(
                    (to: map.index(entry.cell), cost: Float(distance) + outsidePenalty)
                )
            }
        }
        return portals
    }

    static func line(through cells: [GridPoint], in map: WalkableMap) -> (CGPoint, CGPoint)? {
        guard let first = cells.first else { return nil }
        let sameRow = cells.filter { $0.row == first.row }
        let sameColumn = cells.filter { $0.column == first.column }
        let band = sameRow.count >= sameColumn.count
            ? sameRow.sorted { $0.column < $1.column }
            : sameColumn.sorted { $0.row < $1.row }
        guard let start = band.first, let end = band.last else { return nil }
        return (map.center(of: start), map.center(of: end))
    }

    /// The aisle cell in front of a space, and the point in it level with the middle of the
    /// space, since a half space covers two cells and either cell's centre sits off its middle.
    static func access(
        for request: RouteStopRequest, in map: WalkableMap
    ) -> (cell: GridPoint, point: CGPoint, axis: CGPoint?)? {
        guard let cell = accessCell(for: request, in: map) else { return nil }
        let center = map.center(of: cell)
        let rect = request.spaceRect
        if rect.minX <= center.x && center.x <= rect.maxX {
            return (cell, CGPoint(x: rect.midX, y: center.y), CGPoint(x: 1, y: 0))
        }
        if rect.minY <= center.y && center.y <= rect.maxY {
            return (cell, CGPoint(x: center.x, y: rect.midY), CGPoint(x: 0, y: 1))
        }
        return (cell, center, nil)
    }

    /// The aisle cell in front of a space. Every space has one side facing an aisle; the
    /// others touch its neighbours or the island's back row, so the side with the most
    /// room in front of it is the one buyers stand on.
    static func accessCell(for request: RouteStopRequest, in map: WalkableMap) -> GridPoint? {
        let size = WalkableMap.cellSize
        let top = Int(request.spaceRect.minY) / size
        let left = Int(request.spaceRect.minX) / size
        let bottom = (Int(request.spaceRect.maxY) - 1) / size
        let right = (Int(request.spaceRect.maxX) - 1) / size
        let sides: [(cells: [GridPoint], isSideways: Bool)] = [
            ((top...bottom).map { GridPoint(row: $0, column: left - 1) }, true),
            ((top...bottom).map { GridPoint(row: $0, column: right + 1) }, true),
            ((left...right).map { GridPoint(row: top - 1, column: $0) }, false),
            ((left...right).map { GridPoint(row: bottom + 1, column: $0) }, false)
        ]
        var best: (score: Float, cell: GridPoint)?
        for side in sides {
            let open = side.cells.filter { map.isWalkable($0) }
            guard !open.isEmpty else { continue }
            var score = Float(open.count) * 10.0
            score += open.reduce(0) { $0 + min(map.clearance[map.index($1)], 6.0) }
            if side.isSideways == request.opensSideways { score += 5.0 }
            if best == nil || score > best!.score {
                best = (score, open[open.count / 2])
            }
        }
        if let best { return best.cell }
        return map.nearestWalkable(to: GridPoint(row: (top + bottom) / 2, column: (left + right) / 2))
    }
}
