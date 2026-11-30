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
        .overlay(alignment: .topLeading) {
            if showStatus {
                let favorite = favorites.corporateItems[boothID]
                let isVisited = visits.contains { $0.eventNumber == planner.activeEventNumber }
                if favorite != nil || isVisited {
                    GeometryReader { proxy in
                        let base = min(proxy.size.width, proxy.size.height)
                        CorporateStatusSquare(
                            color: favorite?.color,
                            isVisited: isVisited,
                            size: min(max(base * 0.2, 14.0), 32.0)
                        )
                        .padding(base * 0.05)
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
