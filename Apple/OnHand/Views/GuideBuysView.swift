import SwiftUI

struct GuideBuysView: View {

    @Environment(OnHandStore.self) var store

    var guide: OnHandGuide? {
        store.payload.guide
    }

    var body: some View {
        List {
            if let guide {
                ForEach(guide.items) { item in
                    BuyRow(circleID: guide.buysEntryID, item: item)
                }
            }
        }
        .navigationTitle(guide?.stopSpace ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }
}
