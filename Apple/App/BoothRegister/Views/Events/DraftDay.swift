import Foundation

struct DraftDay: Identifiable {
    let id = UUID()
    var date: Date
    var label: String
    var existing: BoothEventDay?
}
