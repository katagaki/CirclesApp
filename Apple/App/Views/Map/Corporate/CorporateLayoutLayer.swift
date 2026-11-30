import SwiftUI
import AXiS

struct CorporateLayoutLayer: View {

    @Environment(Database.self) var database
    @Environment(Mapper.self) var mapper

    let layouts: [CorporateLayout]
    let onSelect: (Int) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(layouts.filter { $0.isCut }) { layout in
                CorporateCutImage(boothID: layout.boothID)
                    .frame(width: layout.rect.width, height: layout.rect.height)
                    .position(x: layout.rect.midX, y: layout.rect.midY)
            }
            Color.clear
                .contentShape(.rect)
                .onTapGesture { location in
                    if let layout = layouts.first(where: { $0.rect.contains(location) }) {
                        onSelect(layout.boothID)
                    }
                }
        }
        .frame(width: mapper.canvasSize.width, height: mapper.canvasSize.height)
    }
}
