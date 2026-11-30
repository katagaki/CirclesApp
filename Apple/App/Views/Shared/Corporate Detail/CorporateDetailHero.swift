import SwiftUI
import AXiS

struct CorporateDetailHero: View {

    let booth: CorporateBooth

    var body: some View {
        VStack(alignment: .leading, spacing: 8.0) {
            CorporateCutImage(boothID: booth.id)
                .frame(maxWidth: .infinity)
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
            HStack(spacing: 5.0) {
                CircleBlockPill("Shared.Building.Corporate", size: .large)
                CircleBlockPill(LocalizedStringKey(String(booth.boothNumber)), size: .large)
            }
        }
        .padding(.vertical, 8.0)
    }
}
