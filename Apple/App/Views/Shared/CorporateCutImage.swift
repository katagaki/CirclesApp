import SwiftUI
import AXiS

struct CorporateCutImage: View {

    @Environment(Database.self) var database

    let boothID: Int
    var contentMode: ContentMode = .fit

    @State var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Rectangle()
                    .fill(.primary.opacity(0.05))
            }
        }
        .task(id: "\(boothID)-\(database.corporateLoadCount)") {
            if let cached = database.cachedCorporateCutImage(for: boothID) {
                image = cached
            } else {
                image = await database.corporateCutImageAsync(for: boothID)
            }
        }
    }
}
