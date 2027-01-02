import SwiftUI

struct MapPanelHeader<Drag: Gesture>: View {
    @Binding var placement: MapPanelPlacement
    let allowsSideDocking: Bool
    let isDragging: Bool
    let drag: Drag
    let minimize: () -> Void
    let reset: () -> Void

    var body: some View {
        ZStack(alignment: .trailing) {
            Capsule()
                .fill(isDragging ? Color.accentColor : Color.primary.opacity(0.28))
                .frame(width: 48, height: 5.5)
                .frame(maxWidth: .infinity, minHeight: MapPanelLayout.targetSize)
                .contentShape(.rect)
                .gesture(drag)
                .onTapGesture(count: 2, perform: minimize)
                .accessibilityElement()
                .accessibilityLabel("MapPanel.Move")
                .accessibilityHint("MapPanel.MoveHint")
                .contextMenu {
                    Picker("MapPanel.Position", selection: $placement) {
                        Label("MapPanel.Float", systemImage: "rectangle.on.rectangle")
                            .tag(MapPanelPlacement.floating)
                        if allowsSideDocking {
                            Label("MapPanel.DockLeft", systemImage: "sidebar.left")
                                .tag(MapPanelPlacement.left)
                            Label("MapPanel.DockRight", systemImage: "sidebar.right")
                                .tag(MapPanelPlacement.right)
                        }
                        Label("MapPanel.DockBottom", systemImage: "rectangle.bottomthird.inset.filled")
                            .tag(MapPanelPlacement.bottom)
                    }
                    .pickerStyle(.inline)
                    Divider()
                    Button(action: reset) {
                        Label("MapPanel.Reset", systemImage: "arrow.counterclockwise")
                    }
                }

            Button(action: minimize) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: MapPanelLayout.minimizeDiameter, height: MapPanelLayout.minimizeDiameter)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .frame(width: MapPanelLayout.targetSize, height: MapPanelLayout.targetSize)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("MapPanel.Minimize")
            .padding(.trailing, MapPanelLayout.targetInset)
        }
        .padding(.top, MapPanelLayout.targetInset)
    }
}
