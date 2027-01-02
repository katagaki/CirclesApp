import SwiftUI

struct MovableMapPanel: View {
    static let coordinateSpace = "map-panel-space"

    @Environment(Unifier.self) private var unifier
    @Environment(Navigator.self) private var navigator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var active = false
    @State private var preview: CGRect?
    @State private var snap: MapPanelPlacement?
    @State private var visibleCircleTitle: String?
    let layout: MapPanelLayout

    private var state: MapPanelState { unifier.panel }
    private var placement: MapPanelPlacement { layout.placement(for: state.placement) }
    private var isFloating: Bool { placement == .floating || unifier.isDraggingPanel }
    private var panelAnimation: Animation { reduceMotion ? .linear(duration: 0) : .smooth(duration: 0.28) }
    private var screen: UnifiedPath? { unifier.isDataReady ? unifier.sheetPath.last ?? unifier.current : nil }
    private var isGuiding: Bool { screen == .navi && navigator.isActive }
    private var barWidth: CGFloat {
        switch screen {
        case .circleDetail, .namespacedCircleDetail, .corporateDetail: 338
        case .navi where isGuiding: 476
        default: 216
        }
    }

    var body: some View {
        let expanded = layout.expandedFrame(state)
        let start = state.isMinimized ? layout.barFrame(width: barWidth, position: state.barPosition) : expanded
        let frame = preview ?? start
        let panel = state.isMinimized ? expanded : frame
        let radius: CGFloat = state.isMinimized ? frame.height / 2 : MapPanelLayout.cornerRadius
        let shape = RoundedRectangle(cornerRadius: radius, style: state.isMinimized ? .continuous : .circular)
        ZStack(alignment: .topLeading) {
            if let snap {
                let dock = layout.expandedFrame(MapPanelState(placement: snap))
                RoundedRectangle(cornerRadius: MapPanelLayout.cornerRadius, style: .circular)
                    .fill(Color.accentColor.opacity(0.13))
                    .strokeBorder(Color.accentColor.opacity(0.85), lineWidth: 3)
                    .frame(width: dock.width, height: dock.height)
                    .position(x: dock.midX, y: dock.midY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    MapPanelHeader(
                        placement: Binding(get: { placement }, set: choose),
                        allowsSideDocking: layout.allowsSideDocking,
                        isDragging: active,
                        drag: movement(start),
                        minimize: minimize,
                        reset: reset
                    )
                    UnifiedPanel()
                        .onPreferenceChange(PanelCircle.self) { visibleCircleTitle = $0.map(PanelCircle.title) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                }
                .padding(.bottom, isFloating ? 22 : 0)
                .frame(width: panel.width, height: panel.height)
                .offset(x: state.isMinimized ? layout.viewport.width : 0)
                .animation(nil, value: state.isMinimized)
                .opacity(state.isMinimized ? 0 : 1)
                .allowsHitTesting(!state.isMinimized)
                .accessibilityElement(children: state.isMinimized ? .ignore : .contain)
                .accessibilityHidden(state.isMinimized)
                if state.isMinimized {
                    MinimizedMapPanel(
                        screen: screen,
                        visibleCircleTitle: visibleCircleTitle,
                        isGuiding: isGuiding,
                        drag: movement(start),
                        restore: restore
                    )
                    .frame(width: frame.width, height: frame.height)
                    .transition(.opacity)
                }
            }
            .frame(width: frame.width, height: frame.height, alignment: .topLeading)
            .clipShape(shape)
            .glassEffect(state.isMinimized ? .regular.interactive() : .regular, in: shape)
            .contentShape(shape)
            .overlay(alignment: .bottomTrailing) {
                if isFloating && !state.isMinimized {
                    MapPanelResizeHandle(drag: resizing(start)) { direction in
                        let sign: CGFloat = direction == .increment ? 1 : -1
                        let newSize = CGSize(width: start.width + 38 * sign, height: start.height + 60 * sign)
                        withAnimation(panelAnimation) { unifier.panel.size = layout.floatingSize(newSize) }
                    }
                }
            }
            .shadow(color: .black.opacity(active ? 0.12 : 0.035), radius: active ? 14 : 6, y: active ? 7 : 2)
            .position(x: frame.midX, y: frame.midY)
        }
        .frame(width: layout.viewport.width, height: layout.viewport.height, alignment: .topLeading)
        .sensoryFeedback(.selection, trigger: snap) { _, value in value != nil }
        .onChange(of: active) { _, moving in
            if !moving && preview != nil { clearMotion() }
        }
        .onChange(of: layout.viewport) { _, _ in clearMotion() }
        .onDisappear { clearMotion() }
    }

    private func moved(_ value: DragGesture.Value, _ start: CGRect) -> (CGRect, MapPanelPlacement?) {
        layout.move(start, state: state, translation: value.translation, grab: value.startLocation)
    }

    private func movement(_ start: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 5, coordinateSpace: .named(Self.coordinateSpace))
            .updating($active) { _, active, _ in active = true }
            .onChanged { value in
                unifier.isDraggingPanel = !state.isMinimized
                (preview, snap) = moved(value, start)
            }
            .onEnded { value in
                let (rect, dock) = moved(value, start)
                withAnimation(panelAnimation) {
                    if state.isMinimized {
                        unifier.panel.barPosition = layout.anchor(for: rect).x
                    } else if let dock {
                        unifier.panel.placement = dock
                    } else {
                        unifier.panel.anchor = layout.anchor(for: rect)
                        unifier.panel.placement = .floating
                    }
                    clearMotion()
                }
            }
    }

    private func resizing(_ start: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named(Self.coordinateSpace))
            .updating($active) { _, active, _ in active = true }
            .onChanged { value in
                preview = layout.resize(start, translation: value.translation)
            }
            .onEnded { value in
                let rect = layout.resize(start, translation: value.translation)
                unifier.panel.size = rect.size
                unifier.panel.anchor = layout.anchor(for: rect)
                clearMotion()
            }
    }

    private func clearMotion() {
        preview = nil
        snap = nil
        unifier.isDraggingPanel = false
    }

    private func choose(_ choice: MapPanelPlacement) {
        withAnimation(panelAnimation) {
            unifier.panel.placement = choice
        }
    }

    private func minimize() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        withAnimation(panelAnimation) {
            unifier.panel.isMinimized = true
        }
    }

    private func restore() {
        withAnimation(panelAnimation) { unifier.expand() }
    }

    private func reset() {
        withAnimation(panelAnimation) { unifier.panel = MapPanelState() }
    }
}
