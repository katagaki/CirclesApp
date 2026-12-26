import CoreGraphics

enum MapAreaNumberer {

    static func complete(_ areas: [MapArea]) -> [MapArea] {
        var areas = areas
        for isRow in [true, false] {
            for run in runs(in: areas, isRow: isRow) { number(run, in: &areas) }
        }
        return areas
    }

    private static func runs(in areas: [MapArea], isRow: Bool) -> [[Int]] {
        let rects = areas.map { area in
            isRow ? area.rect : CGRect(
                x: area.rect.minY, y: area.rect.minX, width: area.rect.height, height: area.rect.width
            )
        }
        var next: [Int: Int] = [:]
        for (index, rect) in rects.enumerated() {
            next[index] = rects.indices.filter { follows(rects[$0], rect) }.min { rects[$0].midX < rects[$1].midX }
        }
        let followers = Set(next.values)
        return rects.indices.filter { !followers.contains($0) }.map { start in
            var run = [start]
            while let following = next[run[run.count - 1]] { run.append(following) }
            return run
        }.filter { $0.count >= 3 }
    }

    private static func follows(_ candidate: CGRect, _ rect: CGRect) -> Bool {
        let step = candidate.midX - rect.midX
        return step > rect.width * 0.6 && step < rect.width * 1.4
            && abs(candidate.midY - rect.midY) < rect.height * 0.25
            && isSimilar(candidate.width, rect.width) && isSimilar(candidate.height, rect.height)
    }

    private static func isSimilar(_ lhs: CGFloat, _ rhs: CGFloat) -> Bool {
        max(lhs, rhs) < min(lhs, rhs) * 1.35
    }

    private struct Sequence: Hashable {
        let prefix: String
        let direction: Int
        let base: Int
    }

    private static func number(_ run: [Int], in areas: inout [MapArea]) {
        let read = run.enumerated().compactMap { offset, index in
            split(areas[index].code).map { (offset: offset, prefix: $0.prefix, number: $0.number) }
        }
        var votes: [Sequence: Int] = [:]
        for direction in [1, -1] {
            for item in read {
                let base = item.number - direction * item.offset
                votes[Sequence(prefix: item.prefix, direction: direction, base: base), default: 0] += 1
            }
        }
        guard let (sequence, count) = votes.max(by: { $0.value < $1.value }),
              count >= 2, count * 2 >= read.count,
              votes.values.count(where: { $0 == count }) == 1,
              min(sequence.base, sequence.base + sequence.direction * (run.count - 1)) > 0 else { return }
        for (offset, index) in run.enumerated() {
            let number = sequence.base + sequence.direction * offset
            if let current = split(areas[index].code), current == (sequence.prefix, number) { continue }
            areas[index].code = MapArea.code(block: sequence.prefix, number: number)
            areas[index].name = ""
            areas[index].isUncertain = count < 3
        }
    }

    private static func split(_ code: String) -> (prefix: String, number: Int)? {
        let prefix = code.prefix { !$0.isNumber }
        return Int(code.dropFirst(prefix.count)).map { (String(prefix), $0) }
    }
}
