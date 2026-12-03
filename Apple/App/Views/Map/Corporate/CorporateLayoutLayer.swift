import SwiftUI
import AXiS

struct CorporateLayoutLayer: View {

    @Environment(Database.self) var database
    @Environment(Mapper.self) var mapper
    @Environment(Navigator.self) var navigator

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
                    if navigator.pendingPoint != nil || navigator.selectedClosureID != nil {
                        navigator.cancelHold()
                        return
                    }
                    if navigator.selectClosure(near: location, spaceSize: Navigator.planningSpaceSize) {
                        return
                    }
                    if let layout = layouts.first(where: { $0.rect.contains(location) }) {
                        onSelect(layout.boothID)
                    }
                }
        }
        .frame(width: mapper.canvasSize.width, height: mapper.canvasSize.height)
    }
}
