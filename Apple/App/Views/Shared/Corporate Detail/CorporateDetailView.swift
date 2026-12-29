import SwiftUI
import AXiS
import ORBiT

struct CorporateDetailView: View {

    @Environment(Database.self) var database
    @Environment(Mapper.self) var mapper
    @Environment(Unifier.self) var unifier
    @Environment(UserSelections.self) var selections
    @Environment(SharedBuysSession.self) var sharedBuys

    let booth: CorporateBooth

    @State var links: [CorporateLink] = []
    @State var isOnMap: Bool = false
    @State var buysViewerImage: UIImage?
    @State var isEditingBuys: Bool = false
    @State var sharedAssigningItem: SharedBuyItem?
    @State var isFavoriteSyncAlertPresented: Bool = false

    var body: some View {
        List {
            Section {
                CorporateDetailHero(booth: booth)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(.init(top: 0.0, leading: 20.0, bottom: 0.0, trailing: 20.0))
            }
            if isOnMap {
                Section {
                    DirectionsButton(destination: .booth(booth))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(.init(top: 0.0, leading: 20.0, bottom: 0.0, trailing: 20.0))
                }
            }
            if sharedBuys.isFeatureEnabled {
                CircleDetailBuysSection(
                    entryID: BuysDatabase.corporateEntryID(for: booth.id),
                    buysViewerImage: $buysViewerImage,
                    isEditingBuys: $isEditingBuys,
                    sharedAssigningItem: $sharedAssigningItem
                )
            }
            if !booth.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ListSectionWithTranslateButton(title: "Corporate.Description", text: booth.summary)
            }
            if !booth.products.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ListSectionWithTranslateButton(title: "Corporate.Products", text: booth.products)
            }
        }
        .fullScreenCover(item: Binding(
            get: { buysViewerImage.map { ExpandedBuyImage(image: $0) } },
            set: { if $0 == nil { buysViewerImage = nil } }
        )) { item in
            BuyItemImageViewer(image: item.image)
        }
        .modifier(BuysEditPresenter(
            circleID: BuysDatabase.corporateEntryID(for: booth.id),
            circleName: booth.name,
            circleSpace: String(booth.boothNumber),
            isEditing: $isEditingBuys,
            assigningItem: $sharedAssigningItem
        ))
        .opacity(unifier.isMinimized ? 0.0 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: unifier.selectedDetent)
        .contentMargins(.top, 0.0)
        .listSectionSpacing(.compact)
        .navigationTitle(booth.name)
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Circles.ShowOnMap", systemImage: "mappin.and.ellipse") {
                    showOnMap()
                }
            }
        }
        .toolbar {
            CorporateDetailToolbar(
                booth: booth,
                links: links,
                isFavoriteSyncAlertPresented: $isFavoriteSyncAlertPresented
            )
        }
        .alert(
            "Alerts.CorporateFavoriteSync.Title",
            isPresented: $isFavoriteSyncAlertPresented
        ) {
            Button("Shared.OK", role: .cancel) {}
        } message: {
            Text("Alerts.CorporateFavoriteSync.Message")
        }
        .task(id: booth.id) {
            links = database.corporateLinks(forBooth: booth.id)
            isOnMap = !boothRects.isEmpty
        }
    }

    var boothRects: [CGRect] {
        guard let area = database.corporateMaps().first?.area else { return [] }
        return database.corporateLayouts(inArea: area)
            .filter { $0.boothID == booth.id }
            .map(\.rect)
    }

    func showOnMap() {
        if unifier.selectedDetent == .large {
            unifier.selectedDetent = .height(360)
        }
        selections.isCorporate = true
        let rects = boothRects
        guard let first = rects.first else { return }
        let bounds = rects.dropFirst().reduce(first) { $0.union($1) }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            mapper.scrollToPosition = CGPoint(x: bounds.midX, y: bounds.midY)
            mapper.highlightData = HighlightData(sourceRect: bounds, shouldBlink: true)
        }
    }
}
