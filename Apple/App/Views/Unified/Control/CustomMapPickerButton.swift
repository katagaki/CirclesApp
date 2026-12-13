import AXiS
import SwiftUI

struct CustomMapPickerButton: View {

    @Environment(CustomEventStore.self) var customEvents
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    var activeCustomMap: CustomMap? {
        guard let mapID = selections.map?.id else { return nil }
        return customEvents.customMap(id: mapID)
    }

    var body: some View {
        Button {
            withAnimation(.smooth(duration: 0.25)) {
                unifier.presentedControlMenu = .customMap
            }
        } label: {
            if let event = customEvents.activeEvent, let map = activeCustomMap {
                HStack(spacing: 8.0) {
                    Text(event.name)
                        .lineLimit(1)
                        .padding(.leading, 12.0)
                    Spacer(minLength: 4.0)
                    Text(map.hallName)
                        .lineLimit(1)
                        .padding(.horizontal, 14.0)
                        .frame(height: 34.0)
                        .foregroundStyle(.white)
                        .background(Color.accentColor, in: .capsule)
                }
            } else {
                HStack(spacing: 6.0) {
                    Image(systemName: "map")
                    Text("CustomEvents.SelectMap")
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14.0)
                .frame(height: 34.0)
            }
        }
        .buttonStyle(.plain)
    }
}
