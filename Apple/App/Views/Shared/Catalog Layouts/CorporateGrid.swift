import SwiftUI
import AXiS

struct CorporateGrid: View {

    let gridSpacing: CGFloat = 1.0

    var booths: [CorporateBooth]
    var columns: Int
    var onSelect: (CorporateBooth) -> Void

    var gridItems: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: gridSpacing), count: max(1, columns - 1))
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                ForEach(booths) { booth in
                    Button {
                        onSelect(booth)
                    } label: {
                        CorporateCutImage(boothID: booth.id)
                            .aspectRatio(4.0 / 3.0, contentMode: .fit)
                            .overlay(alignment: .bottomTrailing) {
                                CircleBlockPill(LocalizedStringKey(String(booth.boothNumber)), size: .small)
                                    .padding(2.0)
                            }
                            .accessibilityLabel(booth.name)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .overlay {
            if booths.isEmpty {
                ContentUnavailableView.search
            }
        }
    }
}
