import Foundation
import SwiftData

let boothRegisterModelContainer: ModelContainer = {
    let schema = Schema([
        BoothEvent.self,
        BoothEventDay.self,
        InventoryItem.self,
        DailyStock.self,
        SaleTransaction.self,
        TransactionLine.self,
        Reservation.self,
        ReservationLine.self
    ])
    let modelConfiguration = ModelConfiguration(
        "BoothRegister",
        schema: schema,
        isStoredInMemoryOnly: false,
        cloudKitDatabase: .none
    )
    do {
        return try ModelContainer(for: schema, configurations: [modelConfiguration])
    } catch {
        fatalError("Could not create ModelContainer: \(error)")
    }
}()
