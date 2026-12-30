import SwiftUI
import AXiS

struct UnifiedControl: View {
    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    var body: some View {
        let inPanel = unifier.displayMode == .panel && !authenticator.isUsingWithoutAccount
        Group {
            if authenticator.isUsingWithoutAccount {
                if customEvents.activeEvent != nil && selections.map != nil {
                    HStack {
                        CustomEventPickerButton()
                            .padding([.leading], 12.0)
                        Spacer()
                        CustomMapPickerButton()
                            .background(Color.accentColor)
                            .clipShape(.capsule)
                    }
                } else {
                    CustomEventPickerButton()
                }
            } else if selections.date != nil && selections.map != nil {
                HStack(spacing: inPanel ? 0 : nil) {
                    DatePicker()
                        .padding(.leading, inPanel ? 0 : 12)
                    if !inPanel {
                        Spacer()
                    }
                    HallPicker(
                        color: selections.isCorporate ? HallMinimap.corporateColor : accentColorForMap(selections.map)
                    )
                }
            }
        }
        .frame(minWidth: 100.0, maxWidth: 280.0)
        .padding(.horizontal, 5)
        .padding(.vertical, inPanel ? 0 : 5)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { updateControlFrame(proxy.frame(in: .global)) }
                    .onChange(of: proxy.frame(in: .global)) { _, newValue in
                        updateControlFrame(newValue)
                    }
            }
        }
    }

    // The control is hidden while a menu is open, so keep the anchor from drifting.
    func updateControlFrame(_ frame: CGRect) {
        guard unifier.presentedControlMenu == nil else { return }
        unifier.controlFrame = frame
    }

    func accentColorForMap(_ map: ComiketMap?) -> Color {
        if let map {
            if map.name.starts(with: "東") {
                return Color.red
            } else if map.name.starts(with: "西") {
                return Color.blue
            } else if map.name.starts(with: "南") {
                return Color.green
            } else if map.name.starts(with: "会議") || map.name.starts(with: "会") {
                return Color.gray
            }
        }
        return Color.accentColor
    }
}
