import SwiftUI
import AXiS

struct HallPicker: View {
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    let color: Color

    var body: some View {
        Button {
            withAnimation(.smooth(duration: 0.25)) {
                unifier.presentedControlMenu = .hall
            }
        } label: {
            Group {
                if selections.isCorporate {
                    Text("Shared.Building.Corporate")
                } else if let selectedMap = selections.map {
                    Text(selectedMap.name)
                } else {
                    Text("Shared.Placeholder.NoBlock")
                }
            }
            .padding(.horizontal, 16.0)
            .frame(height: 34.0)
            .foregroundStyle(.white)
            .background(color, in: .capsule)
            .frame(minHeight: unifier.displayMode == .panel ? 44 : nil)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

struct HallMinimapMenu: View {
    @Environment(UserSelections.self) var selections
    @Environment(Database.self) var database
    @Environment(Unifier.self) var unifier

    var minimapWidth: CGFloat {
        guard unifier.isLandscapeSheet else { return 268 }
        return max(174, min(268, unifier.windowSize.height - 188))
    }

    var maps: [ComiketMap] {
        database.maps()
    }

    var body: some View {
        ControlMenu(contentWidth: minimapWidth) { close in
            HallMinimap(
                maps: maps,
                selection: selections.map,
                isCorporateAvailable: database.hasCorporateData,
                isCorporateSelected: selections.isCorporate,
                width: minimapWidth,
                onSelect: { map in
                    selections.map = map
                    close()
                },
                onSelectCorporate: {
                    selections.isCorporate = true
                    close()
                }
            )
        }
    }
}
