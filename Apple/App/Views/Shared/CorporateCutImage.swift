import SwiftData
import SwiftUI
import AXiS

struct CorporateCutImage: View {

    @Environment(Database.self) var database
    @Environment(Events.self) var planner
    @Environment(Favorites.self) var favorites

    @Query var visits: [CorporateVisitEntry]

    let boothID: Int
    var contentMode: ContentMode = .fit
    var showStatus: Bool = false

    @State var image: UIImage?

    init(boothID: Int, contentMode: ContentMode = .fit, showStatus: Bool = false) {
        self.boothID = boothID
        self.contentMode = contentMode
        self.showStatus = showStatus
        let id = boothID
        self._visits = Query(
            filter: #Predicate {
                $0.boothID == id
            }
        )
    }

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
        .overlay {
            if showStatus {
                let favorite = favorites.corporateItems[boothID]
                let isVisited = visits.contains { $0.eventNumber == planner.activeEventNumber }
                if favorite != nil || isVisited {
                    Canvas { context, size in
                        let base = min(size.width, size.height)
                        if let favorite {
                            let squareSize = 0.23 * base
                            let offset = 0.03 * base
                            let path = Path(
                                CGRect(x: offset, y: offset, width: squareSize, height: squareSize)
                            )
                            context.fill(path, with: .color(favorite.color.backgroundColor()))
                        }
                        if isVisited, let checkmark = context.resolveSymbol(id: "checkmark") {
                            let checkmarkSize = 0.20 * base
                            let offset = 0.045 * base
                            context.draw(
                                checkmark,
                                in: CGRect(x: offset, y: offset, width: checkmarkSize, height: checkmarkSize)
                            )
                        }
                    } symbols: {
                        Image(systemName: "checkmark")
                            .fontWeight(.black)
                            .foregroundStyle(favorite?.color.foregroundColor() ?? .black.opacity(0.9))
                            .tag("checkmark")
                    }
                    .allowsHitTesting(false)
                }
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
