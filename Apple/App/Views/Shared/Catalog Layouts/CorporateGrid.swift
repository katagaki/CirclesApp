import SwiftUI
import AXiS

struct CorporateGrid: View {

    let gridSpacing: CGFloat = 1.0

    var booths: [CorporateBooth]
    var columns: Int
    var showsOverlayWhenEmpty: Bool = true
    var onSelect: (CorporateBooth) -> Void
    var onDoubleTap: ((CorporateBooth) -> Void)?

    var gridItems: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: gridSpacing), count: max(1, columns - 1))
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                ForEach(booths) { booth in
                    if let onDoubleTap {
                        boothTile(booth)
                            .onFastDoubleTap(doubleTap: {
                                onDoubleTap(booth)
                            }, singleTap: {
                                onSelect(booth)
                            })
                    } else {
                        Button {
                            onSelect(booth)
                        } label: {
                            boothTile(booth)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .overlay {
            if booths.isEmpty && showsOverlayWhenEmpty {
                ContentUnavailableView.search
            }
        }
    }

    @ViewBuilder
    func boothTile(_ booth: CorporateBooth) -> some View {
        CorporateCutImage(boothID: booth.id, showStatus: true)
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .overlay(alignment: .bottomTrailing) {
                CircleBlockPill(LocalizedStringKey(String(booth.boothNumber)), size: .small)
                    .padding(2.0)
            }
            .accessibilityLabel(booth.name)
    }
}
