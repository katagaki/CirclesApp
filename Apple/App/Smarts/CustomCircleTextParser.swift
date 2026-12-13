import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

enum CustomCircleTextParser {

    struct Result: Sendable {
        var circleName: String?
        var penName: String?
        var descriptionText: String?
        var matchedMap: CustomMap?
        var matchedSpace: CustomMapSpace?
        var spaceSuffix: Int?
    }

    static func parse(text: String, event: CustomEvent) async -> Result {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Result() }

        #if canImport(FoundationModels)
        if let aiResult = await parseWithAppleIntelligence(text: trimmed, event: event),
           aiResult.matchedSpace != nil {
            return aiResult
        }
        #endif

        return parseWithRegex(text: trimmed, event: event)
    }

    #if canImport(FoundationModels)
    @Generable
    struct GeneratedCircleInfo {
        @Guide(description: "The doujin circle name if present in the text, otherwise empty string.")
        var circleName: String

        @Guide(description: "The artist or author pen name if present, otherwise empty string.")
        var penName: String

        @Guide(description: "The single block letter or kana character for the booth space (e.g. A, B, あ, サ), otherwise empty string.")
        var blockName: String

        @Guide(description: "The integer space number (e.g. 12 for A-12b), or 0 if not found.")
        var spaceNumber: Int

        @Guide(description: "The sub-space letter 'a' or 'b' if specified, otherwise empty string.")
        var spaceSuffix: String

        @Guide(description: "A concise summary or remaining details about books, goods, or notes from the text.")
        var descriptionText: String
    }

    private static func parseWithAppleIntelligence(text: String, event: CustomEvent) async -> Result? {
        guard SystemLanguageModel.default.isAvailable else { return nil }

        let blockNames = Array(
            Set(event.maps.flatMap { $0.spaces.map(\.blockName) }).filter { $0 != "?" }
        ).sorted()
        let blocksList = blockNames.prefix(80).joined(separator: ", ")

        let instructions = """
        You extract doujin event circle booth placement information from Japanese or English text \
        captured from social media posts, flyers, or catalog screenshots.
        Known block labels on the user's imported venue map: \(blocksList.isEmpty ? "any single letter or kana" : blocksList).
        Extract the circle name, author pen name, block label, numeric space number, optional a/b suffix, \
        and a short description. If a field is not present, leave it empty or 0.
        """

        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(
                to: text,
                generating: GeneratedCircleInfo.self
            )
            let info = response.content
            let normalizedBlock = normalizeHalfwidth(info.blockName)
            let match = matchSpace(blockName: normalizedBlock, spaceNumber: info.spaceNumber, in: event)
            let suffix = parseSuffix(info.spaceSuffix)

            return Result(
                circleName: emptyToNil(info.circleName),
                penName: emptyToNil(info.penName),
                descriptionText: emptyToNil(info.descriptionText),
                matchedMap: match?.map,
                matchedSpace: match?.space,
                spaceSuffix: suffix
            )
        } catch {
            return nil
        }
    }
    #endif

    private static func parseWithRegex(text: String, event: CustomEvent) -> Result {
        let normalized = normalizeHalfwidth(text)
        let blockSet = Set(event.maps.flatMap { $0.spaces.map(\.blockName) }.filter { $0 != "?" })
        let sortedBlocks = blockSet.sorted { $0.count > $1.count }

        // Pattern 1: Explicit known block name followed by optional separator and 1-3 digits + optional a/b
        for block in sortedBlocks {
            let escaped = NSRegularExpression.escapedPattern(for: block)
            let pattern = "(?:^|[^A-Za-z0-9\\p{Hiragana}\\p{Katakana}])"
                + escaped
                + "(?:ブロック|ﾌﾞﾛｯｸ)?[\\s\\-−ー―‐・]*([0-9]{1,3})([abAB])?(?:$|[^0-9A-Za-z])"
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
               let match = regex.firstMatch(in: normalized, range: NSRange(normalized.startIndex..., in: normalized)),
               let numRange = Range(match.range(at: 1), in: normalized),
               let number = Int(normalized[numRange]) {
                let suffixStr: String
                if match.range(at: 2).location != NSNotFound,
                   let suffixRange = Range(match.range(at: 2), in: normalized) {
                    suffixStr = String(normalized[suffixRange])
                } else {
                    suffixStr = ""
                }
                if let found = matchSpace(blockName: block, spaceNumber: number, in: event) {
                    return Result(
                        circleName: guessCircleName(from: text),
                        penName: nil,
                        descriptionText: text,
                        matchedMap: found.map,
                        matchedSpace: found.space,
                        spaceSuffix: parseSuffix(suffixStr)
                    )
                }
            }
        }

        // Pattern 2: Generic single Latin/Kana block + digits (e.g. A-05a, あ12b, こ-69)
        let genericPattern = "([A-Za-z\\p{Hiragana}\\p{Katakana}])[\\s\\-−ー―‐]*([0-9]{1,3})([abAB])?"
        if let regex = try? NSRegularExpression(pattern: genericPattern) {
            let matches = regex.matches(in: normalized, range: NSRange(normalized.startIndex..., in: normalized))
            for match in matches {
                guard let blkRange = Range(match.range(at: 1), in: normalized),
                      let numRange = Range(match.range(at: 2), in: normalized),
                      let number = Int(normalized[numRange]) else { continue }
                let blk = String(normalized[blkRange])
                let suffixStr: String
                if match.range(at: 3).location != NSNotFound,
                   let suffixRange = Range(match.range(at: 3), in: normalized) {
                    suffixStr = String(normalized[suffixRange])
                } else {
                    suffixStr = ""
                }
                if let found = matchSpace(blockName: blk, spaceNumber: number, in: event) {
                    return Result(
                        circleName: guessCircleName(from: text),
                        penName: nil,
                        descriptionText: text,
                        matchedMap: found.map,
                        matchedSpace: found.space,
                        spaceSuffix: parseSuffix(suffixStr)
                    )
                }
            }
        }

        return Result(
            circleName: nil,
            penName: nil,
            descriptionText: text,
            matchedMap: nil,
            matchedSpace: nil,
            spaceSuffix: nil
        )
    }

    private static func matchSpace(
        blockName: String,
        spaceNumber: Int,
        in event: CustomEvent
    ) -> (map: CustomMap, space: CustomMapSpace)? {
        let cleanedBlock = blockName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedBlock.isEmpty, spaceNumber > 0 else { return nil }

        for map in event.maps {
            if let exact = map.spaces.first(where: {
                $0.blockName.caseInsensitiveCompare(cleanedBlock) == .orderedSame && $0.spaceNumber == spaceNumber
            }) {
                return (map, exact)
            }
        }
        return nil
    }

    private static func normalizeHalfwidth(_ string: String) -> String {
        string.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? string
    }

    private static func parseSuffix(_ raw: String) -> Int? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "a": 0
        case "b": 1
        default: nil
        }
    }

    private static func emptyToNil(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func guessCircleName(from text: String) -> String? {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard let first = lines.first, first.count <= 40 else { return nil }
        return first
    }
}
