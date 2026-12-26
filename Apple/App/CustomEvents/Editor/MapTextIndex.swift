import CoreGraphics
import Foundation

struct MapTextIndex: Sendable {

    struct Line: Sendable {
        var text: String
        var rect: CGRect
    }

    let lines: [Line]
    private let tokens: [Line]
    private(set) var directory: [String: Set<String>] = [:]

    init(texts: [TextObservation], areas: [CGRect]) {
        tokens = texts.map { Line(text: Self.normalize($0.text), rect: $0.rect) }.filter { !$0.text.isEmpty }
        lines = Self.merge(tokens)
        for line in Self.merge(tokens, gap: 1.6).flatMap(Self.entries) {
            let center = CGPoint(x: line.rect.midX, y: line.rect.midY)
            if areas.contains(where: { $0.contains(center) && $0.height < line.rect.height * 6 }) { continue }
            let entry = #/
                ([A-Za-z]{0,3}[-‐]?\d{1,3})
                (?:\s*[〜~ー–\-]\s*(\d{1,3}))?
                (?:\s+|[.．・、:：]\s*(?!\d))
                (\S.+)
            /#
            guard let match = line.text.wholeMatch(of: entry) else { continue }
            let name = String(match.3)
            guard name.contains(where: { $0.isLetter }), name.count >= 2 else { continue }
            var codes = [String(match.1)]
            if let first = Int(match.1), let last = match.2.flatMap({ Int($0) }), last > first, last - first < 20 {
                codes = (first...last).map(String.init)
            }
            for code in codes { directory[Self.key(code), default: []].insert(name) }
        }
        if directory.count < 5 { directory = [:] }
    }

    func listed(_ code: String) -> [String] {
        code.isEmpty ? [] : (directory[Self.key(code)] ?? []).sorted()
    }

    func read(_ rect: CGRect, inner: [CGRect]) -> (code: String, name: String) {
        let inside = tokens.filter { token in
            let center = CGPoint(x: token.rect.midX, y: token.rect.midY)
            return rect.contains(center) && token.rect.width < rect.width * 1.35
                && !inner.contains { $0.contains(center) }
        }
        var parts = Self.merge(inside).map(\.text)
        var code = ""
        if let index = parts.firstIndex(where: Self.isCode) {
            code = parts.remove(at: index)
        } else if let first = parts.first, let match = first.wholeMatch(of: /([A-Za-z]{0,3}-?\d{1,3})\s+(\D.*)/) {
            code = String(match.1)
            parts[0] = String(match.2)
        }
        var seen: Set<String> = [code]
        parts = parts.filter { $0.contains(where: \.isLetter) && seen.insert($0).inserted }
        var name = Self.join(parts)
        if name.isEmpty, let only = listed(code).first, listed(code).count == 1 { name = only }
        return (code, name)
    }

    func suggestions(for rect: CGRect, code: String, current: String) -> [String] {
        let inside = lines.filter { rect.contains(CGPoint(x: $0.rect.midX, y: $0.rect.midY)) }.map(\.text)
        let reach = max(rect.width, rect.height) * 1.5
        let near = lines
            .map { line in
                let gapX = max(line.rect.minX - rect.maxX, rect.minX - line.rect.maxX)
                let gapY = max(line.rect.minY - rect.maxY, rect.minY - line.rect.maxY)
                return (line, max(gapX, gapY))
            }
            .filter { $0.1 < reach && $0.1 > -.infinity }
            .sorted { $0.1 < $1.1 }
            .map(\.0.text)
        var seen: Set<String> = [current, code, ""]
        return (listed(code) + [Self.join(inside)] + inside + near)
            .filter { Self.isLikelyName($0) && seen.insert($0).inserted }
            .prefix(6).map { $0 }
    }

    static func isCode(_ text: String) -> Bool {
        text.wholeMatch(of: /[A-Za-z]{0,3}[-‐]?\d{1,4}[A-Za-z]?/) != nil || text.wholeMatch(of: /[A-Z]/) != nil
    }

    private static func entries(_ line: Line) -> [Line] {
        var parts: [[Substring]] = [[]]
        for word in line.text.split(separator: " ") {
            let isNumber = word.count <= 3 && Int(word) != nil
            if isNumber, parts[parts.count - 1].contains(where: { $0.contains(where: \.isLetter) }) { parts.append([]) }
            parts[parts.count - 1].append(word)
        }
        return parts.map { Line(text: $0.joined(separator: " "), rect: line.rect) }
    }

    static func isLikelyName(_ text: String) -> Bool {
        let letters = text.filter(\.isLetter)
        let needed = letters.contains { !$0.isASCII } ? 2 : 3
        return !isCode(text) && letters.count >= needed && letters.count * 2 > text.count
    }

    static func join(_ parts: [String]) -> String {
        parts.reduce(into: "") { result, part in
            let isLatin = result.last?.isASCII == true || part.first?.isASCII == true
            result += (result.isEmpty || !isLatin ? "" : " ") + part
        }
    }

    private static func normalize(_ text: String) -> String {
        text.precomposedStringWithCompatibilityMapping.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func key(_ code: String) -> String {
        let bare = code.uppercased().filter { $0.isLetter || $0.isNumber }
        let letters = bare.prefix { $0.isLetter }
        let digits = bare.dropFirst(letters.count).drop { $0 == "0" }
        return String(letters) + String(digits)
    }

    private static func merge(_ tokens: [Line], gap: CGFloat = 1.2) -> [Line] {
        var rows: [Line] = []
        for token in tokens.sorted(by: { ($0.rect.minX, $0.rect.minY) < ($1.rect.minX, $1.rect.minY) }) {
            let height = token.rect.height
            if let index = rows.lastIndex(where: { row in
                let space = token.rect.minX - row.rect.maxX
                return abs(row.rect.midY - token.rect.midY) < min(height, row.rect.height) * 0.5
                    && max(height, row.rect.height) < min(height, row.rect.height) * 1.8
                    && space > -height && space < min(height, row.rect.height) * gap
            }) {
                let space = token.rect.minX - rows[index].rect.maxX
                rows[index].text += (space > height * 0.25 ? " " : "") + token.text
                rows[index].rect = rows[index].rect.union(token.rect)
            } else {
                rows.append(token)
            }
        }
        return rows.sorted { ($0.rect.minY, $0.rect.minX) < ($1.rect.minY, $1.rect.minX) }
    }
}
