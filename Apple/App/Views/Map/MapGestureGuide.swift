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
            GeometryReader { proxy in
                let frame = proxy.frame(in: .global)
                let bottom = min(frame.maxY, unifier.sheetTop ?? frame.maxY)
                let height = bottom - frame.minY - unifier.topStatusInset
                if height > 0 {
                    guide
                        .frame(width: proxy.size.width, height: height)
                        .padding(.top, unifier.topStatusInset)
                }
            }
        }
    }

    private var guide: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 16.0) {
                Text("Map.Guide.Title")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                gestures()
                dismissalCaption
                    .padding(.top, 8.0)
            }
            .padding(.vertical, 20.0)
            .fixedSize(horizontal: false, vertical: true)
            if !dynamicTypeSize.isAccessibilitySize {
                compactGuide(.small)
                compactGuide(.mini)
            }
            VStack(spacing: 8.0) {
                ScrollView {
                    gestures().padding(.vertical, 4.0)
                }
                .frame(idealHeight: minimumScrollHeight)
                Divider()
                dismissalCaption
            }
            .padding(.vertical, 10.0)
            ScrollView {
                VStack(spacing: 20.0) {
                    gestures()
                    dismissalCaption
                }
                .padding(.vertical, 4.0)
            }
        }
        .scrollIndicatorsFlash(onAppear: true)
        .padding(.horizontal, 14.0)
        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? 480.0 : 416.0)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 28.0))
        .contentShape(.rect(cornerRadius: 28.0))
        .onTapGesture { dismiss() }
        .accessibilityAction(.escape) { dismiss() }
        .padding(.horizontal, 12.0)
        .padding(.vertical, 4.0)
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
        VStack(spacing: size == .mini ? 14.0 : 18.0) {
            gestures(size)
            dismissalCaption
        }
        .padding(.vertical, size == .mini ? 12.0 : 14.0)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func gestures(_ size: ControlSize = .regular) -> some View {
        let pairSize: ControlSize = size == .regular ? .regular : .mini
        let spacing: CGFloat = switch size {
        case .mini: 9.0
        case .small: 11.0
        default: 14.0
        }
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
                    subtitle: "Map.Guide.MarkLocation",
                    explanation: canShowRouteOptions
                        ? "Map.Guide.MarkLocation.VoiceOver" : "Map.Guide.MarkLocation.RequiresFavorites.VoiceOver"
                )
            }
            .controlSize(pairSize)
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
            .controlSize(selections.isCorporate ? pairSize : size)
        }
    }

    private func dismiss() {
        withAnimation(.smooth(duration: 0.2)) {
            hasDismissed = true
        }
    }
}
