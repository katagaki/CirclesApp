import SwiftUI

struct MapGestureGuide: View {

    static let dismissalKey = "Map.HasDismissedGestureGuide"

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Mapper.self) private var mapper
    @Environment(Navigator.self) private var navigator
    @Environment(UserSelections.self) private var selections
    @Environment(Unifier.self) private var unifier

    @AppStorage(Self.dismissalKey) private var hasDismissed = false
    @ScaledMetric(relativeTo: .footnote) private var minimumScrollHeight: CGFloat = 64.0

    let canShowRouteOptions: Bool

    private var isVisible: Bool {
        !hasDismissed && !CommandLine.arguments.contains("-HidesAllTips")
            && !(unifier.isPresenting && unifier.selectedDetent == .large)
            && !unifier.isOfflineStatusExpanded && unifier.presentedControlMenu == nil
            && mapper.popoverData == nil && navigator.pendingPoint == nil && navigator.selectedClosureID == nil
    }

    var body: some View {
        if isVisible {
            ViewThatFits(in: .vertical) {
                VStack(spacing: 12.0) {
                    Text("Map.Guide.Title")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    gestures()
                    dismissalCaption
                }
                .padding(.vertical, 14.0)
                .fixedSize(horizontal: false, vertical: true)
                if !dynamicTypeSize.isAccessibilitySize {
                    compactGuide(.small)
                    compactGuide(.mini)
                }
                VStack(spacing: 6.0) {
                    ScrollView {
                        gestures().padding(.vertical, 4.0)
                    }
                    .frame(idealHeight: minimumScrollHeight)
                    Divider()
                    dismissalCaption
                }
                .padding(.vertical, 10.0)
                ScrollView {
                    VStack(spacing: 12.0) {
                        gestures()
                        dismissalCaption
                    }
                    .padding(.vertical, 4.0)
                }
            }
            .scrollIndicatorsFlash(onAppear: true)
            .padding(.horizontal, 18.0)
            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? 480.0 : 360.0)
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 28.0))
            .contentShape(.rect(cornerRadius: 28.0))
            .onTapGesture { dismiss() }
            .accessibilityAction(.escape) { dismiss() }
            .padding(.horizontal, 12.0)
            .padding(.vertical, 4.0)
            .padding(.top, unifier.topStatusInset)
        }
    }

    private var dismissalCaption: some View {
        Text("Map.Guide.DismissHint")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.tint)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("Map.Guide.Dismiss")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { dismiss() }
    }

    private func compactGuide(_ size: ControlSize) -> some View {
        let spacing: CGFloat = size == .mini ? 4.0 : 7.0
        return VStack(spacing: spacing) {
            gestures(spacing: spacing)
            dismissalCaption
        }
        .controlSize(size)
        .padding(.vertical, size == .mini ? 6.0 : 8.0)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func gestures(spacing: CGFloat = 7.0) -> some View {
        let row = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 16.0))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 4.0))
        return VStack(spacing: spacing) {
            row {
                MapGestureGuideItem(
                    symbol: "hand.tap",
                    title: "Map.Guide.Gesture.Tap",
                    subtitle: selections.isCorporate ? "Map.Guide.Booth" : "Map.Guide.Space",
                    explanation: selections.isCorporate ? "Map.Guide.Booth.VoiceOver" : "Map.Guide.Space.VoiceOver"
                )
                MapGestureGuideItem(
                    symbol: "hand.point.up", badge: "clock.fill",
                    title: "Map.Guide.Gesture.LongPress",
                    subtitle: canShowRouteOptions ? "Map.Guide.Route" : "Map.Guide.RouteRequiresFavorites",
                    explanation: canShowRouteOptions
                        ? "Map.Guide.Route.VoiceOver" : "Map.Guide.RouteRequiresFavorites.VoiceOver"
                )
            }
            Divider()
            row {
                MapGestureGuideItem(
                    symbol: "hand.draw",
                    title: "Map.Guide.Gesture.Drag",
                    subtitle: "Map.Guide.Pan", explanation: "Map.Guide.Pan.VoiceOver"
                )
                if !selections.isCorporate {
                    MapGestureGuideItem(
                        symbol: "hand.tap", badge: "2.circle.fill",
                        title: "Map.Guide.Gesture.DoubleTap",
                        subtitle: "Map.Guide.Zoom", explanation: "Map.Guide.Zoom.VoiceOver"
                    )
                }
                MapGestureGuideItem(
                    symbol: "hand.pinch",
                    title: "Map.Guide.Gesture.Pinch",
                    subtitle: "Map.Guide.Pinch", explanation: "Map.Guide.Pinch.VoiceOver"
                )
            }
        }
    }

    private func dismiss() {
        withAnimation(.smooth(duration: 0.2)) {
            hasDismissed = true
        }
    }
}
