import AXiS
import SwiftUI

struct UnifiedCollapsedBar: View {
    @Environment(Navigator.self) private var navigator
    @Environment(Unifier.self) private var unifier

    let circle: ComiketCircle?

    private var screen: UnifiedPath? { unifier.sheetPath.last ?? unifier.current }
    private var guiding: Bool { navigator.isActive && screen == .navi }

    var body: some View {
        HStack(spacing: 12) {
            if let circle {
                UnifiedCompactCircleBar(circle: circle)
            } else if guiding {
                UnifiedRouteStepBar()
                if unifier.isLandscapeSheet {
                    MapPanelStepButtons()
                }
            } else if unifier.isLandscapeSheet {
                Button(action: unifier.expand) {
                    summary
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.leading, 22)
            } else {
                UnifiedQuickAccessBar()
            }
            if unifier.isLandscapeSheet {
                MapSheetToggle()
                    .padding(.trailing, 22)
            }
        }
        .frame(height: unifier.compactBarHeight)
        .animation(.easeInOut(duration: 0.2), value: circle?.id)
        .animation(.easeInOut(duration: 0.2), value: guiding)
    }

    @ViewBuilder
    private var summary: some View {
        switch screen {
        case .corporateDetail(let booth):
            Label {
                Text(verbatim: "\(booth.boothNumber)  \(booth.name)")
            } icon: {
                Image(systemName: "building.2")
            }
        case .routePriority:
            Label("Route.Priority.Title", systemImage: "list.number")
        default:
            Text("Shared.OpenPanel")
        }
    }
}
