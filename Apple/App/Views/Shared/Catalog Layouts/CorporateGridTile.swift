import AXiS
import SwiftUI

struct CorporateGridTile: View {
    let booth: CorporateBooth
    let onSelect: (CorporateBooth) -> Void
    let onDoubleTap: ((CorporateBooth) -> Void)?

    var body: some View {
        let number = LocalizedStringKey(String(booth.boothNumber))
        let tile = CorporateCutImage(boothID: booth.id, showStatus: true)
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .overlay(alignment: .bottomTrailing) {
                ViewThatFits(in: .horizontal) {
                    CircleBlockPill(number)
                    CircleBlockPill(number, size: .tiny)
                        .minimumScaleFactor(0.75)
                }
                .monospacedDigit()
                .lineLimit(1)
                .padding(2)
            }
            .accessibilityLabel(booth.name)

        if let onDoubleTap {
            tile.onFastDoubleTap(doubleTap: {
                onDoubleTap(booth)
            }, singleTap: {
                onSelect(booth)
            })
        } else {
            Button {
                onSelect(booth)
            } label: {
                tile
            }
            .buttonStyle(.plain)
        }
    }
}
