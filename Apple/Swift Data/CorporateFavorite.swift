import Foundation
import SwiftData
import RADiUS

struct CorporateFavoriteItem: Identifiable, Hashable, Sendable {
    var id: Int { boothID }
    let eventNumber: Int
    let boothID: Int
    let color: WebCatalogColor
    let memo: String
    let updateDate: Date
}

@Model
final class CorporateFavorite {
    var eventNumber: Int
    var boothID: Int
    var colorRawValue: Int
    var memo: String
    var updateDate: Date

    init(
        eventNumber: Int,
        boothID: Int,
        color: WebCatalogColor,
        memo: String = "",
        updateDate: Date = .now
    ) {
        self.eventNumber = eventNumber
        self.boothID = boothID
        self.colorRawValue = color.rawValue
        self.memo = memo
        self.updateDate = updateDate
    }

    var color: WebCatalogColor {
        WebCatalogColor(rawValue: colorRawValue) ?? .uncolored
    }

    func item() -> CorporateFavoriteItem {
        CorporateFavoriteItem(
            eventNumber: eventNumber,
            boothID: boothID,
            color: color,
            memo: memo,
            updateDate: updateDate
        )
    }
}
