import SwiftUI
import AXiS

struct UnifiedControl: View {
    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    @AppStorage(CircleTools.mapShortcutKey) private var mapShortcut: CircleTool?

    private var maximumWidth: CGFloat {
        guard mapShortcut != nil, unifier.windowSize.width > 0 else { return 280 }
        return min(280, max(100, unifier.windowSize.width / 2))
    }

    var body: some View {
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
                HStack {
                    DatePicker()
                        .padding([.leading], 12.0)
                    Spacer()
                    HallPicker()
                        .background(
                            selections.isCorporate ? HallMinimap.corporateColor : accentColorForMap(selections.map)
                        )
                        .clipShape(.capsule)
                }
            }
        }
        .frame(minWidth: 100, maxWidth: maximumWidth)
        .padding(5.0)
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

    func accentColorForMap(_ map: ComiketMap?) -> Color? {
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
