import CoreGraphics
import Foundation

/// Moves an event onto a newer copy of its maps without losing the circles the user added.
struct SharedMapMerger {

    let package: SharedMapPackage

    /// Pairs each incoming circle ID with the ID it has in the merged event.
    private(set) var incomingCircleIDs: [Int: Int] = [:]
    private(set) var event: CustomEvent

    init(package: SharedMapPackage, into original: CustomEvent) {
        self.package = package
        let isOwnEvent = original.importedRevision == nil
        event = original
        event.name = package.name
        event.days = package.days
        event.maps = package.maps
        event.revision = package.revision
        event.importedRevision = package.revision
        event.advanceNextIDs()

        event.circles = original.circles.map { circle in
            var circle = relocated(circle, from: original)
            if isOwnEvent { circle.sourceID = circle.sourceID ?? circle.id }
            return circle
        }
        event.advanceNextIDs()

        let matches = SharedCircleMatcher(existing: event.circles, incoming: package.circles).matches
        for (index, circle) in package.circles.enumerated() {
            merge(circle, into: matches[index])
        }
    }

    private mutating func merge(_ incoming: CustomCircle, into match: Int?) {
        var circle = incoming
        circle.sourceID = incoming.id
        if let match {
            let existing = event.circles[match]
            circle.id = existing.id
            circle.memo = existing.memo
            circle.colorRawValue = existing.colorRawValue
            circle.cutImageFilename = existing.cutImageFilename
            event.circles[match] = circle
        } else {
            circle.id = event.nextCircleID
            event.nextCircleID += 1
            event.circles.append(circle)
        }
        incomingCircleIDs[incoming.id] = circle.id
    }

    private mutating func relocated(_ circle: CustomCircle, from original: CustomEvent) -> CustomCircle {
        var circle = circle
        if let (map, space) = destination(of: circle, in: original) {
            circle.mapID = map.id
            circle.dayID = map.dayID
            circle.blockID = space.blockID
            circle.blockName = space.blockName
            circle.spaceNumber = space.spaceNumber
            if space.spaceNumber == 0 { circle.spaceNumberSuffix = -1 }
        } else {
            if !event.maps.contains(where: { $0.id == circle.mapID }), let map = event.maps.first {
                circle.mapID = map.id
                circle.dayID = map.dayID
            }
            circle.blockID = event.nextBlockID
            event.nextBlockID += 1
        }
        return circle
    }

    private func destination(of circle: CustomCircle, in original: CustomEvent) -> (CustomMap, CustomMapSpace)? {
        let sameLabel = { (space: CustomMapSpace) in
            space.blockName == circle.blockName && space.spaceNumber == circle.spaceNumber
        }
        if let map = event.maps.first(where: { $0.id == circle.mapID }) {
            if let space = map.spaces.first(where: { $0.blockID == circle.blockID && sameLabel($0) }) {
                return (map, space)
            }
            if circle.blockName != "?", let space = map.spaces.first(where: sameLabel) { return (map, space) }
            if let space = spaceAtSamePosition(as: circle, in: map, original: original) { return (map, space) }
        }
        guard circle.blockName != "?" else { return nil }
        for map in event.maps {
            if let space = map.spaces.first(where: sameLabel) { return (map, space) }
        }
        return nil
    }

    private func spaceAtSamePosition(
        as circle: CustomCircle, in map: CustomMap, original: CustomEvent
    ) -> CustomMapSpace? {
        guard let oldMap = original.maps.first(where: { $0.id == circle.mapID }),
              let oldSpace = oldMap.spaces.first(where: {
                  $0.blockID == circle.blockID && $0.spaceNumber == circle.spaceNumber
              }) else { return nil }
        let rect = oldSpace.rect(defaultSize: oldMap.spaceSize)
        let point = CGPoint(
            x: rect.midX * CGFloat(map.imageWidth) / CGFloat(oldMap.imageWidth),
            y: rect.midY * CGFloat(map.imageHeight) / CGFloat(oldMap.imageHeight)
        )
        return map.spaces
            .filter { $0.rect(defaultSize: map.spaceSize).contains(point) }
            .min { lhs, rhs in
                let (lhs, rhs) = (lhs.rect(defaultSize: map.spaceSize), rhs.rect(defaultSize: map.spaceSize))
                return lhs.width * lhs.height < rhs.width * rhs.height
            }
    }
}
