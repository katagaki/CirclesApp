import Foundation
import UIKit

extension CircleEntity {

    static let customCirclePrefix = "custom-"
    private static let customCircleDefaultsKey = "VisualSearch.CustomCircleTexts"
    private static let appGroupSuiteName = "group.com.tsubuzaki.CiRCLES"

    init(customCircleWithText text: String) {
        let token = UUID().uuidString
        let identifier = Self.customCirclePrefix + token
        Self.storeCustomCircleText(text, for: identifier)

        let previewLine = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
            ?? String(localized: "Intents.AddCustomCircle.Subtitle")

        self.id = identifier
        self.name = String(localized: "Intents.AddCustomCircle.Title")
        self.penName = ""
        self.spaceName = previewLine
        self.cut = Self.customCircleCardImage()
        self.nothingFound = nil
        self.customCircleText = text
    }

    init?(customCircleIdentifier identifier: String) {
        guard identifier.hasPrefix(Self.customCirclePrefix) else { return nil }
        let storedText = Self.storedCustomCircleText(for: identifier) ?? ""
        let previewLine = storedText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
            ?? String(localized: "Intents.AddCustomCircle.Subtitle")

        self.id = identifier
        self.name = String(localized: "Intents.AddCustomCircle.Title")
        self.penName = ""
        self.spaceName = previewLine
        self.cut = Self.customCircleCardImage()
        self.nothingFound = nil
        self.customCircleText = storedText
    }

    static func storeCustomCircleText(_ text: String, for identifier: String) {
        let defaults = UserDefaults(suiteName: appGroupSuiteName) ?? .standard
        var stored = defaults.dictionary(forKey: customCircleDefaultsKey) as? [String: String] ?? [:]
        if stored.count >= 12 {
            stored.removeAll()
        }
        stored[identifier] = text
        defaults.set(stored, forKey: customCircleDefaultsKey)
    }

    static func storedCustomCircleText(for identifier: String) -> String? {
        let defaults = UserDefaults(suiteName: appGroupSuiteName) ?? .standard
        let stored = defaults.dictionary(forKey: customCircleDefaultsKey) as? [String: String]
        return stored?[identifier]
    }

    private static func customCircleCardImage() -> Data? {
        let size = CGSize(width: 280.0, height: 280.0)
        return UIGraphicsImageRenderer(size: size).pngData { context in
            UIColor.secondarySystemBackground.setFill()
            context.fill(CGRect(origin: .zero, size: size))

            let symbolConfiguration = UIImage.SymbolConfiguration(pointSize: 56.0, weight: .medium)
                .applying(UIImage.SymbolConfiguration(hierarchicalColor: .tintColor))
            if let symbol = UIImage(systemName: "plus.circle.fill", withConfiguration: symbolConfiguration) {
                symbol.draw(in: CGRect(
                    x: (size.width - symbol.size.width) / 2,
                    y: 84.0 - symbol.size.height / 2,
                    width: symbol.size.width,
                    height: symbol.size.height
                ))
            }

            let title = String(localized: "Intents.AddCustomCircle.Title")
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.alignment = .center
            paragraphStyle.lineBreakMode = .byWordWrapping
            (title as NSString).draw(
                in: CGRect(x: 20.0, y: 146.0, width: size.width - 40.0, height: 110.0),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 17.0, weight: .semibold),
                    .foregroundColor: UIColor.label,
                    .paragraphStyle: paragraphStyle
                ]
            )
        }
    }
}
