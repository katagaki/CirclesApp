import SwiftUI

struct MyMapAppearanceSection: View {

    @Environment(Mapper.self) private var mapper
    @Environment(Navigator.self) private var navigator
    @Environment(UserSelections.self) private var selections
    @Environment(Unifier.self) private var unifier

    @AppStorage(MapGestureGuide.dismissalKey) private var hasDismissedGestureGuide = false
    @AppStorage(wrappedValue: false, "Map.ShowsGenreOverlays") var showGenreOverlay: Bool
    @AppStorage(wrappedValue: true, "Customization.UseDarkModeMaps") var useDarkModeMaps: Bool
    @AppStorage(wrappedValue: true, "Customization.UseHighResolutionMaps") var useHighResolutionMaps: Bool
    @AppStorage(wrappedValue: .popover, "Map.ScrollType") var scrollType: MapAutoScrollType

    var body: some View {
        Section {
            MyMapAppearancePreview(
                showsGenreOverlay: showGenreOverlay,
                usesDarkModeMap: useDarkModeMaps,
                usesHighResolutionMap: useHighResolutionMaps
            )
            .padding(.vertical, 4.0)
            .animation(.smooth, value: showGenreOverlay)
            .animation(.smooth, value: useDarkModeMaps)
            .animation(.smooth, value: useHighResolutionMaps)
            Toggle("More.Customization.Map.ShowsGenreOverlays", isOn: $showGenreOverlay)
            Toggle("More.Customization.Map.UseDarkModeMap", isOn: $useDarkModeMaps)
            Toggle("More.Customization.Map.UseHighDefinitionMap", isOn: $useHighResolutionMaps)
            Toggle("More.Customization.Map.ScrollToSelection", isOn: Binding(
                get: { scrollType == .popover },
                set: { scrollType = $0 ? .popover : .none }
            ))
            if selections.map != nil || selections.isCorporate {
                Button("Map.Guide.Reopen", systemImage: "hand.tap") {
                    mapper.popoverData = nil
                    navigator.cancelHold()
                    unifier.closeOfflineStatus()
                    hasDismissedGestureGuide = false
                    if unifier.isPresenting && unifier.selectedDetent == .large {
                        unifier.selectedDetent = unifier.compactDetent
                    }
                    unifier.isMyComiketPresenting = false
                }
            }
        } header: {
            Text("My.MapAppearance")
        }
    }
}
