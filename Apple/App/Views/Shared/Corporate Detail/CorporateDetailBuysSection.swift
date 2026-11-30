import AXiS
import ORBiT
import SwiftUI

struct CorporateDetailBuysSection: View {

    @Environment(Events.self) var planner
    @Environment(SharedBuysSession.self) var sharedBuys

    let booth: CorporateBooth

    @State private var buyEntry: BuyEntry?

    @Binding var buysViewerImage: UIImage?
    @Binding var isEditingBuys: Bool
    @Binding var sharedAssigningItem: SharedBuyItem?

    var entryID: Int {
        BuysDatabase.corporateEntryID(for: booth.id)
    }

    var body: some View {
        Section {
            if items.isEmpty && sharedItems.isEmpty {
                Button {
                    isEditingBuys = true
                } label: {
                    Label("Buys.AddItem", systemImage: "plus.circle.fill")
                }
            } else {
                BuyItemGrid {
                    ForEach(items) { item in
                        MyBuyItemTile(item: item, expandedImage: $buysViewerImage, onReload: reloadEntry)
                    }
                    ForEach(sharedItems) { item in
                        SharedBuyItemTile(
                            item: item,
                            onAssign: { sharedAssigningItem = item },
                            onViewPhoto: { buysViewerImage = $0 }
                        )
                    }
                }
            }
        } header: {
            HStack {
                Text("Buys.Section.Title")
                Spacer()
                Button {
                    isEditingBuys = true
                } label: {
                    Text("Shared.Edit")
                        .font(.subheadline)
                        .textCase(nil)
                }
            }
        }
        .onAppear {
            reloadEntry()
        }
        .onChange(of: isEditingBuys) {
            reloadEntry()
        }
        .onChange(of: booth.id) {
            reloadEntry()
        }
    }

    var items: [BuyItem] {
        buyEntry?.items ?? []
    }

    var sharedItems: [SharedBuyItem] {
        sharedBuys.isActive ? sharedBuys.items.filter { $0.circleID == entryID } : []
    }

    func reloadEntry() {
        buyEntry = BuysDatabase.shared.entry(for: entryID, eventNumber: planner.activeEventNumber)
    }
}
