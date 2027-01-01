import AXiS
import SwiftUI

struct PanelCircle: PreferenceKey {
    static var defaultValue: ComiketCircle? { nil }

    static func reduce(value: inout ComiketCircle?, nextValue: () -> ComiketCircle?) {
        value = nextValue() ?? value
    }

    static func title(for circle: ComiketCircle) -> String {
        [circle.spaceName(), circle.circleName].compactMap { $0 }.joined(separator: "  ")
    }
}

struct MinimizedMapPanel<Drag: Gesture>: View {
    @Environment(Unifier.self) var unifier
    @Environment(Navigator.self) var navigator
    @Environment(UserSelections.self) var selections

    let screen: UnifiedPath?
    let visibleCircleTitle: String?
    let isGuiding: Bool
    let drag: Drag
    let restore: () -> Void

    private var icon: String {
        switch screen {
        case .circleDetail, .namespacedCircleDetail: "person.crop.square"
        case .corporateDetail: "building.2"
        case .favorites: "star.fill"
        case .buys: "bag.fill"
        case .routePriority: "list.number"
        case .navi:
            if navigator.isFinished {
                "flag.checkered"
            } else if navigator.isTrapped {
                "exclamationmark.triangle.fill"
            } else {
                navigator.currentStep?.symbolName ?? "location.north.fill"
            }
        default: "square.grid.2x2.fill"
        }
    }

    private var title: Text {
        switch screen {
        case .circleDetail(let circle), .namespacedCircleDetail(let circle, _, _, _):
            return Text(verbatim: visibleCircleTitle ?? PanelCircle.title(for: circle))
        case .corporateDetail(let booth):
            return Text(verbatim: "\(booth.boothNumber)  \(booth.name)")
        case .favorites: return Text("ViewTitle.Favorites")
        case .buys: return Text("ViewTitle.Buys")
        case .routePriority: return Text("Route.Priority.Title")
        case .navi:
            if navigator.isFinished { return Text("Navi.Finished.Title") }
            if navigator.isTrapped { return Text("Route.Trapped.Title") }
            guard isGuiding, let instruction = navigator.currentInstruction else { return Text("ViewTitle.Navi") }
            guard let booth = navigator.currentStop?.spaceName, !booth.isEmpty else { return Text(instruction) }
            let keptTogether = booth.map(String.init).joined(separator: "\u{2060}")
            return Text(verbatim: instruction.replacingOccurrences(of: booth, with: keptTogether))
        case nil: return Text("Circles.Loading")
        default: return Text(selections.isCorporate ? "ViewTitle.Corporate" : "ViewTitle.Circles")
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            Path { path in
                for column in [0, 7] {
                    for row in [0, 7, 14] {
                        path.addEllipse(in: CGRect(x: column, y: row, width: 4, height: 4))
                    }
                }
            }
            .fill(Color.primary.opacity(0.52))
            .frame(width: 11, height: 18)
            .frame(width: 48, height: 52)
            .contentShape(.rect)
            .gesture(drag)
            .accessibilityElement()
            .accessibilityLabel("MapPanel.Slide")
            .accessibilityValue(Text(unifier.panel.barPosition, format: .percent.precision(.fractionLength(0))))
            .accessibilityAdjustableAction { direction in
                let shift: CGFloat = direction == .increment ? 0.25 : -0.25
                unifier.panel.barPosition = min(1, max(0, unifier.panel.barPosition + shift))
            }
            Button(action: restore) {
                HStack(spacing: 8) {
                    Image(systemName: icon)
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(Color.accentColor)
                    title
                        .font(.callout.weight(.semibold))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .minimumScaleFactor(0.84)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color.primary.opacity(0.62))
                }
                .frame(height: 52)
                .contentShape(.rect)
            }
            .highPriorityGesture(drag)
            .accessibilityHint("MapPanel.RestoreHint")
            .buttonStyle(.plain)
            if isGuiding {
                Divider().frame(height: 21).padding(.leading, 10)
                MapPanelStepButtons()
            }
        }
        .buttonStyle(.plain)
        .padding(.leading, 7)
        .padding(.trailing, isGuiding ? 5 : 19)
    }
}
