import SwiftUI

struct MapGestureGuide: View {

    static let dismissalKey = "Map.HasDismissedGestureGuide"

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(Mapper.self) private var mapper
    @Environment(Navigator.self) private var navigator
    @Environment(UserSelections.self) private var selections
    @Environment(Unifier.self) private var unifier

    @AppStorage(Self.dismissalKey) private var hasDismissed = false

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
                VStack(spacing: 10.0) {
                    header
                    gestures
                }
                .padding(.vertical, 14.0)
                .fixedSize(horizontal: false, vertical: true)
                if dynamicTypeSize.isAccessibilitySize {
                    HStack(alignment: .top, spacing: 8.0) {
                        scrollingGestures
                        closeButton
                    }
                    .padding(.vertical, 14.0)
                } else {
                    compactGestures(.small)
                    compactGestures(.mini)
                    VStack(spacing: 10.0) {
                        header
                        scrollingGestures
                    }
                    .padding(.vertical, 14.0)
                }
            }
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

    private var header: some View {
        HStack {
            Text("Map.Guide.Title")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8.0)
            closeButton
        }
    }

    private var closeButton: some View {
        Button(role: .close) {
            dismiss()
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .tint(.primary)
        .accessibilityLabel("Map.Guide.Dismiss")
        .accessibilityHint("Map.Guide.DismissHint")
    }

    private var scrollingGestures: some View {
        ScrollView {
            gestures.padding(.vertical, 4.0)
        }
        .scrollIndicatorsFlash(onAppear: true)
    }

    private func compactGestures(_ size: ControlSize) -> some View {
        gestures
            .controlSize(size)
            .padding(.vertical, size == .mini ? 6.0 : 8.0)
            .fixedSize(horizontal: false, vertical: true)
            .overlay(alignment: .topTrailing) { closeButton.padding(.top, 8.0) }
    }

    private var gestures: some View {
        let row = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 16.0))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 4.0))
        return VStack(spacing: 7.0) {
            row {
                MapGestureGuideItem(
                    symbol: "hand.tap",
                    caption: selections.isCorporate ? "Map.Guide.Booth" : "Map.Guide.Space",
                    explanation: selections.isCorporate ? "Map.Guide.Booth.VoiceOver" : "Map.Guide.Space.VoiceOver"
                )
                MapGestureGuideItem(
                    symbol: "hand.point.up", badge: "clock.fill",
                    caption: canShowRouteOptions ? "Map.Guide.Route" : "Map.Guide.RouteRequiresFavorites",
                    explanation: canShowRouteOptions
                        ? "Map.Guide.Route.VoiceOver" : "Map.Guide.RouteRequiresFavorites.VoiceOver"
                )
            }
            Divider()
            row {
                MapGestureGuideItem(
                    symbol: "hand.draw",
                    caption: "Map.Guide.Pan", explanation: "Map.Guide.Pan.VoiceOver"
                )
                if !selections.isCorporate {
                    MapGestureGuideItem(
                        symbol: "hand.tap", badge: "2.circle.fill",
                        caption: "Map.Guide.Zoom", explanation: "Map.Guide.Zoom.VoiceOver"
                    )
                }
                MapGestureGuideItem(
                    symbol: "hand.pinch",
                    caption: "Map.Guide.Pinch", explanation: "Map.Guide.Pinch.VoiceOver"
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
