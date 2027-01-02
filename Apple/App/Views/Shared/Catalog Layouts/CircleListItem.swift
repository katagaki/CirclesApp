import SwiftUI
import TipKit
import AXiS

struct CircleListItem: View {

    var circle: ComiketCircle
    var displayMode: ListDisplayMode
    var background: AnyShapeStyle
    var showsTip: Bool
    var namespace: Namespace.ID
    var onSelect: (ComiketCircle) -> Void
    var onDoubleTap: ((ComiketCircle) -> Void)?

    var body: some View {
        VStack(spacing: 0.0) {
            Group {
                if let onDoubleTap {
                    row
                        .contentShape(Rectangle())
                        .onFastDoubleTap(doubleTap: {
                            onDoubleTap(circle)
                        }, singleTap: {
                            onSelect(circle)
                        })
                        .popoverTip(showsTip ? DoubleTapVisitTip() : nil)
                } else {
                    Button {
                        onSelect(circle)
                    } label: {
                        row
                    }
                }
            }
            .padding([.leading, .trailing], 20.0)
            .padding([.top, .bottom], 10.0)
            .contextMenu(circle: circle) {
                onSelect(circle)
            }
            .background(Rectangle().fill(background))
            Divider()
                .padding([.leading], 100.0)
                .background(Rectangle().fill(background))
        }
    }

    @ViewBuilder
    var row: some View {
        switch displayMode {
        case .regular:
            CircleListRegularRow(circle: circle, namespace: namespace)
        case .compact:
            CircleListCompactRow(circle: circle, namespace: namespace)
        }
    }
}
