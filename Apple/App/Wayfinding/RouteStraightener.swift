import CoreGraphics

/// Turns a walk over grid cells into the line drawn on the map. Long runs stay straight
/// along the aisle, and the short steps between them become one angled stroke, so a
/// sidestep of a cell reads as a slight bend rather than a lean across the whole aisle.
nonisolated enum RouteStraightener {

    /// Runs this long or shorter are sidesteps, not stretches of aisle.
    static let jogLength = CGFloat(WalkableMap.cellSize) * 2.0

    /// `arrivalAxis` is the way the aisle runs in front of the stop the walk ends at. When
    /// the walk comes down that aisle and only steps aside to reach the stop, the end moves
    /// onto the line instead, so the line runs through the stop's badge rather than past it.
    static func straighten(_ points: [CGPoint], arrivalAxis: CGPoint? = nil) -> [CGPoint] {
        let walk = corners(of: points)
        guard walk.count > 2 else { return walk }
        let isLong = zip(walk, walk.dropFirst()).map { distance($0, $1) > jogLength }
        guard isLong.contains(true) else { return [walk[0], walk[walk.count - 1]] }
        var result: [CGPoint] = [walk[0]]
        var index = 0
        while index < isLong.count {
            if isLong[index] {
                result.append(walk[index + 1])
                index += 1
                continue
            }
            var end = index
            while end < isLong.count && !isLong[end] { end += 1 }
            result.removeLast()
            result += bend(walk, from: index, to: end, arrivalAxis: arrivalAxis)
            index = end
        }
        return corners(of: result)
    }

    /// Replaces the short runs between corners `start` and `end` with one stroke, pulled
    /// back into the long runs on either side so it leaves them at 45 degrees.
    private static func bend(
        _ corners: [CGPoint], from start: Int, to end: Int, arrivalAxis: CGPoint?
    ) -> [CGPoint] {
        let from = corners[start]
        let to = corners[end]
        let before = start > 0 ? unit(corners[start - 1], from) : nil
        let after = end < corners.count - 1 ? unit(to, corners[end + 1]) : nil
        if let before, let after, abs(dot(before, after)) < 0.1 {
            return [from, to]
        }
        if let before, let after, dot(before, after) < 0.9 {
            return Array(corners[start...end])
        }
        guard let direction = before ?? after else { return [from, to] }
        let offset = CGPoint(x: to.x - from.x, y: to.y - from.y)
        let along = dot(offset, direction)
        let across = hypot(offset.x - along * direction.x, offset.y - along * direction.y)
        if after == nil, let before, let arrivalAxis, abs(dot(before, arrivalAxis)) > 0.9, across <= jogLength {
            return [CGPoint(x: from.x + direction.x * along, y: from.y + direction.y * along)]
        }
        let extra = max(across - along, 0)
        let backLength = start > 0 ? distance(corners[start - 1], from) / 2.0 : 0
        let aheadLength = end < corners.count - 1 ? distance(to, corners[end + 1]) / 2.0 : 0
        let share = before != nil && after != nil ? extra / 2.0 : extra
        let back = before == nil ? 0 : min(share, backLength)
        let ahead = after == nil ? 0 : min(share, aheadLength)
        return [
            CGPoint(x: from.x - direction.x * back, y: from.y - direction.y * back),
            CGPoint(x: to.x + direction.x * ahead, y: to.y + direction.y * ahead)
        ]
    }

    /// The points where the walk changes direction, plus its two ends.
    static func corners(of points: [CGPoint]) -> [CGPoint] {
        var result: [CGPoint] = []
        for point in points {
            if let last = result.last, distance(last, point) < 0.01 { continue }
            if result.count >= 2 {
                let first = unit(result[result.count - 2], result[result.count - 1])
                let second = unit(result[result.count - 1], point)
                if abs(first.x * second.y - first.y * second.x) < 0.01 && dot(first, second) > 0 {
                    result[result.count - 1] = point
                    continue
                }
            }
            result.append(point)
        }
        return result
    }

    static func chevrons(
        on leg: [CGPoint], for step: [CGPoint], lineWidth: CGFloat, avoiding badges: [CGPoint] = []
    ) -> [[CGPoint]] {
        guard lineWidth > 0, let first = step.first, let last = step.last, first != last else { return [] }
        let points = corners(of: leg)
        var start = position(of: first, on: points)
        var end = position(of: last, on: points)
        let spacing = lineWidth * 2.2
        var marks: [[CGPoint]] = []
        for (from, destination) in zip(points, points.dropFirst()) {
            let length = distance(from, destination)
            let lower = max(0, start)
            let upper = min(length, end)
            start -= length
            end -= length
            guard upper - lower >= spacing * 2 else { continue }
            let direction = unit(from, destination)
            let cuts = badges.compactMap { badge -> CGFloat? in
                let delta = CGPoint(x: badge.x - from.x, y: badge.y - from.y)
                let along = dot(delta, direction)
                let across = abs(delta.x * direction.y - delta.y * direction.x)
                return along > lower && along < upper && across < spacing ? along : nil
            }
            let edges = [lower] + cuts.sorted() + [upper]
            for (left, right) in zip(edges, edges.dropFirst()) {
                let count = Int((right - left) / spacing) - 1
                guard count > 0 else { continue }
                let offset = (left + right - CGFloat(count - 1) * spacing) / 2
                for index in 0..<count {
                    let along = offset + CGFloat(index) * spacing
                    let center = CGPoint(x: from.x + direction.x * along, y: from.y + direction.y * along)
                    marks.append(chevron(at: center, direction: direction, width: lineWidth))
                }
            }
        }
        return marks
    }

    private static func position(of point: CGPoint, on path: [CGPoint]) -> CGFloat {
        var offset: CGFloat = 0
        var closest: CGFloat = 0
        var best = CGFloat.infinity
        for (from, destination) in zip(path, path.dropFirst()) {
            let length = distance(from, destination)
            let direction = unit(from, destination)
            let delta = CGPoint(x: point.x - from.x, y: point.y - from.y)
            let along = min(length, max(0, dot(delta, direction)))
            let gap = hypot(delta.x - along * direction.x, delta.y - along * direction.y)
            if gap < best {
                closest = offset + along
                best = gap
            }
            offset += length
        }
        return closest
    }

    private static func chevron(at center: CGPoint, direction: CGPoint, width: CGFloat) -> [CGPoint] {
        let axis = CGPoint(x: direction.x * width, y: direction.y * width)
        let base = CGPoint(x: center.x - axis.x * 0.17, y: center.y - axis.y * 0.17)
        return [
            CGPoint(x: base.x + axis.y * 0.28, y: base.y - axis.x * 0.28),
            CGPoint(x: center.x + axis.x * 0.17, y: center.y + axis.y * 0.17),
            CGPoint(x: base.x - axis.y * 0.28, y: base.y + axis.x * 0.28)
        ]
    }

    private static func distance(_ first: CGPoint, _ second: CGPoint) -> CGFloat {
        hypot(second.x - first.x, second.y - first.y)
    }

    private static func unit(_ from: CGPoint, _ to: CGPoint) -> CGPoint {
        let length = max(distance(from, to), 0.0001)
        return CGPoint(x: (to.x - from.x) / length, y: (to.y - from.y) / length)
    }

    private static func dot(_ first: CGPoint, _ second: CGPoint) -> CGFloat {
        first.x * second.x + first.y * second.y
    }
}
