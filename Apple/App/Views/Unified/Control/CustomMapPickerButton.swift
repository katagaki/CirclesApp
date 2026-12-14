import AXiS
import SwiftUI

struct CustomMapPickerButton: View {

    @Environment(CustomEventStore.self) var customEvents
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    var mapTitle: String {
        if let mapID = selections.map?.id, let map = customEvents.customMap(id: mapID) {
            return map.hallName
        }
        return selections.map?.name ?? ""
    }

    var body: some View {
        Button {
            withAnimation(.smooth(duration: 0.25)) {
                unifier.presentedControlMenu = .customMap
            }
        } label: {
            Text(mapTitle)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 16.0)
                .frame(height: 34.0)
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }
}
