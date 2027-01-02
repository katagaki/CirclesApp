import SwiftUI
import TipKit
import AXiS

struct CircleGridItem: View {

    var circle: ComiketCircle
    var columns: Int
    var showsTip: Bool
    var namespace: Namespace.ID
    var onSelect: (ComiketCircle) -> Void
    var onDoubleTap: ((ComiketCircle) -> Void)?

    @AppStorage(wrappedValue: true, "Customization.ShowSpaceName") var showSpaceName: Bool
    @AppStorage(wrappedValue: false, "Customization.ShowDay") var showDay: Bool
    @AppStorage(wrappedValue: false, "Customization.ShowWebCut") var showWebCut: Bool

    var body: some View {
        if let onDoubleTap {
            cut
                .onFastDoubleTap(doubleTap: {
                    onDoubleTap(circle)
                }, singleTap: {
                    onSelect(circle)
                })
                .contextMenu(circle: circle) {
                    onSelect(circle)
                }
                .matchedTransitionSource(id: circle.id, in: namespace)
                .popoverTip(showsTip ? DoubleTapVisitTip() : nil)
        } else {
            Button {
                onSelect(circle)
            } label: {
                cut
            }
            .contextMenu(circle: circle) {
                onSelect(circle)
            }
            .matchedTransitionSource(id: circle.id, in: namespace)
        }
    }

    var cut: some View {
        CircleCutImage(
            circle, in: namespace, cutType: showWebCut ? .web : .catalog,
            displayMode: GridDisplayMode(nearestTo: columns),
            showSpaceName: $showSpaceName, showDay: $showDay
        )
        .matchedGeometryEffect(id: "\(circle.id).Cut", in: namespace)
    }
}
