import SwiftUI
import AXiS

struct MapLayoutLayer: View {

    @Environment(Database.self) var database
    @Environment(Mapper.self) var mapper
    @Environment(Unifier.self) var unifier
    @Environment(Navigator.self) var navigator

    let spaceSize: Int

    @AppStorage(wrappedValue: true, "Customization.UseDarkModeMaps") var useDarkModeMaps: Bool

    var body: some View {
        let color: Color = !useDarkModeMaps ? .black.opacity(0.3) : .primary.opacity(0.3)
        ZStack(alignment: .topLeading) {
            if let popoverData = mapper.popoverData {
                Rectangle()
                    .fill(color)
                    .frame(width: popoverData.sourceRect.width, height: popoverData.sourceRect.height)
                    .position(x: popoverData.sourceRect.midX, y: popoverData.sourceRect.midY)
            }

            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { location in
                    mapper.zoomToPosition = location
                }
                .onTapGesture { location in
                    openMapPopoverIn(x: Int(location.x), y: Int(location.y))
                }
        }
        .frame(width: mapper.canvasSize.width, height: mapper.canvasSize.height)
        .overlay {
            if let popoverData = mapper.popoverData {
                ZStack {
                    // Empty stack used as a transparent hit-test target for matched transitions.
                }
                    .contentShape(.rect)
                    .frame(width: popoverData.sourceWidth, height: popoverData.sourceHeight)
                    .position(x: popoverData.sourceMidX, y: popoverData.sourceMidY)
            }
        }
    }

    func openMapPopoverIn(x: Int, y: Int) {
        if navigator.selectClosure(near: CGPoint(x: x, y: y), spaceSize: CGFloat(spaceSize)) {
            return
        }
        if navigator.pendingPoint != nil || navigator.selectedClosureID != nil {
            navigator.cancelHold()
            return
        }
        let point = CGPoint(x: x, y: y)
        for (layout, webCatalogIDs) in mapper.layouts {
            let rect = mapper.rect(for: layout, defaultSpaceSize: spaceSize)
            if rect.contains(point) {
                let newPopoverData = PopoverData(
                    layout: layout,
                    idSet: WebCatalogIDSet(ids: webCatalogIDs),
                    reversed: layout.layoutType == .aOnBottom || layout.layoutType == .aOnRight,
                    sourceRect: rect
                )
                if mapper.popoverData == newPopoverData {
                    closeMapPopover()
                } else {
                    mapper.popoverData = newPopoverData
                }
                return
            }
        }
        closeMapPopover()
    }

    func closeMapPopover() {
        mapper.popoverData = nil
    }
}
