import SwiftUI

struct DisplaySettingsMenu: View {

    @Environment(Unifier.self) private var unifier

    @Binding var displayMode: CircleDisplayMode
    @Binding var listDisplayMode: ListDisplayMode
    @Binding var gridColumns: Int

    var gridSizeTemplate: Binding<GridDisplayMode?> {
        Binding(
            get: { GridDisplayMode(columns: gridColumns) },
            set: { if let mode = $0 { gridColumns = mode.columns } }
        )
    }

    var body: some View {
        Menu {
            Picker("DisplaySettings.ViewMode", selection: $displayMode.animation(.smooth.speed(2.0))) {
                Label("DisplaySettings.ViewMode.Grid", systemImage: "rectangle.grid.3x2")
                    .tag(CircleDisplayMode.grid)
                Label("DisplaySettings.ViewMode.List", systemImage: "rectangle.grid.1x2")
                    .tag(CircleDisplayMode.list)
            }
            if displayMode == .grid {
                Picker("DisplaySettings.GridSize", selection: gridSizeTemplate.animation(.smooth.speed(2.0))) {
                    Label("DisplaySettings.GridSize.Big", systemImage: "square.grid.2x2")
                        .tag(GridDisplayMode?.some(.big))
                    Label("DisplaySettings.GridSize.Medium", systemImage: "square.grid.3x3")
                        .tag(GridDisplayMode?.some(.medium))
                    Label("DisplaySettings.GridSize.Small", systemImage: "square.grid.4x3.fill")
                        .tag(GridDisplayMode?.some(.small))
                }
            }
            if displayMode == .list {
                Picker("DisplaySettings.ListSize", selection: $listDisplayMode.animation(.smooth.speed(2.0))) {
                    Label("DisplaySettings.ListSize.Regular", systemImage: "rectangle.expand.vertical")
                        .tag(ListDisplayMode.regular)
                    Label("DisplaySettings.ListSize.Compact", systemImage: "rectangle.compress.vertical")
                        .tag(ListDisplayMode.compact)
                }
            }
        } label: {
            if unifier.displayMode == .panel {
                Label("DisplaySettings", systemImage: displayMode == .grid ? "square.grid.2x2" : "list.bullet")
                    .panelIcon()
            } else {
                Label("DisplaySettings", systemImage: "gearshape")
            }
        }
        .menuActionDismissBehavior(.disabled)
    }
}
