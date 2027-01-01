import SwiftUI

struct GlassViewPicker<Value: Hashable>: View {
    struct Tab: Identifiable {
        let id: Value
        let title: LocalizedStringKey
        var symbol: String?
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction
    @Namespace private var selection
    @GestureState private var preview: Value?

    let tabs: [Tab]
    let selected: Value?
    let select: (Value) -> Void

    private var selectedID: Value? { preview ?? selected }

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                ForEach(tabs) { tab in
                    let active = tab.id == selectedID
                    Button {
                        select(tab.id)
                    } label: {
                        Group {
                            if let symbol = tab.symbol {
                                Image(systemName: symbol)
                                    .font(.body.weight(active ? .semibold : .medium))
                            } else {
                                Text(tab.title)
                                    .font(.footnote.weight(active ? .semibold : .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.78)
                            }
                        }
                        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 44)
                        .contentShape(.rect)
                        .background {
                            if active {
                                Capsule()
                                    .fill(.clear)
                                    .glassEffect(.clear.interactive(), in: .capsule)
                                    .shadow(color: .black.opacity(0.16), radius: 2, y: 1)
                                    .padding(3)
                                    .matchedGeometryEffect(id: "selection", in: selection)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(tab.title))
                    .accessibilityAddTraits(tab.id == selected ? .isSelected : [])
                }
            }
            .animation(reduceMotion ? nil : .snappy(duration: 0.24), value: selectedID)
            .highPriorityGesture(slide(width: proxy.size.width))
        }
        .frame(height: 44)
    }

    private func slide(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($preview) { value, state, _ in
                state = target(value, width: width)?.id
            }
            .onEnded { value in
                if let tab = target(value, width: width) {
                    select(tab.id)
                }
            }
    }

    private func target(_ value: DragGesture.Value, width: CGFloat) -> Tab? {
        guard width > 0, abs(value.translation.width) > abs(value.translation.height),
              (-12...56).contains(value.location.y) else { return nil }
        let index = Int(value.location.x * CGFloat(tabs.count) / width)
        guard value.location.x >= 0, tabs.indices.contains(index) else { return nil }
        return tabs[direction == .rightToLeft ? tabs.count - index - 1 : index]
    }
}
