import SwiftUI

struct ExportMenu: View {
    let event: BoothEvent
    var currentDay: BoothEventDay?

    var body: some View {
        Menu {
            if let url = xlsxURL {
                ShareLink(item: url) {
                    Label("Register.Export.Excel", systemImage: "tablecells")
                }
            }
            if let day = currentDay ?? event.sortedDays.first,
               let url = try? EventExporter.csvFile(for: day, in: event) {
                ShareLink(item: url) {
                    Label("Register.Export.CSV", systemImage: "doc.text")
                }
            }
        } label: {
            Label("Register.Event.Detail.Export", systemImage: "square.and.arrow.up")
        }
    }

    private var xlsxURL: URL? {
        guard !event.sortedDays.isEmpty else { return nil }
        return try? EventExporter.xlsxFile(for: event)
    }
}
