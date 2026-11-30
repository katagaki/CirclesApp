import Foundation
import SwiftData

@Model
final class CorporateVisitEntry {
    var eventNumber: Int
    var boothID: Int
    var visitDate: Date?

    init(eventNumber: Int, boothID: Int, visitDate: Date? = nil) {
        self.eventNumber = eventNumber
        self.boothID = boothID
        self.visitDate = visitDate
    }
}
