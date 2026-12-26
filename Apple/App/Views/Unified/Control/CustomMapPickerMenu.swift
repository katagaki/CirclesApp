import AXiS
import SwiftUI

struct CustomMapPickerMenu: View {

    @Environment(CustomEventStore.self) var customEvents
    @Environment(Database.self) var database
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    let menuWidth: CGFloat = 268.0

    @State private var listContentHeight: CGFloat = 0.0
    @State private var mapPendingDeletion: (eventID: UUID, map: CustomMap)?
    @State private var eventPendingDeletion: CustomEvent?

    var maxListHeight: CGFloat {
        let bottomReserve: CGFloat
        if unifier.displayMode == .sheet && unifier.isPresenting {
            bottomReserve = unifier.isMinimized ? (unifier.compactBarHeight + 40.0) : 410.0
        } else {
            bottomReserve = 48.0
        }
        let available = unifier.windowSize.height - unifier.controlFrame.minY - bottomReserve
        return min(360.0, max(80.0, available - 16.0))
    }

    let editRowHeight: CGFloat = 52.0

    var isListScrollable: Bool {
        listContentHeight > maxListHeight - editRowHeight + 1.0
    }

    var selectedMap: CustomMap? {
        activeMaps.first { $0.id == selections.map?.id }
    }

    var activeEvent: CustomEvent? {
        customEvents.activeEvent
    }

    var activeMaps: [CustomMap] {
        guard let activeEvent else { return [] }
        return activeEvent.maps.sorted { lhs, rhs in
            if lhs.dayID != rhs.dayID { return lhs.dayID < rhs.dayID }
            return lhs.id < rhs.id
        }
    }

    var selectedMapAnchor: UnitPoint {
        guard activeMaps.count > 1,
              let index = activeMaps.firstIndex(where: { $0.id == selections.map?.id })
        else { return .top }
        return UnitPoint(x: 0.5, y: Double(index) / Double(activeMaps.count - 1))
    }

    var body: some View {
        ControlMenu(
            contentWidth: menuWidth,
            isContentEdgeToEdge: true,
            isVerticallyEdgeToEdge: true
        ) { close in
            VStack(spacing: 0.0) {
                if let event = activeEvent, !activeMaps.isEmpty {
                    ScrollView {
                        VStack(spacing: 0.0) {
                            ForEach(Array(activeMaps.enumerated()), id: \.element.id) { index, map in
                                let isSelected = selections.map?.id == map.id
                                mapRow(map, in: event, isSelected: isSelected, close: close)
                                if index < activeMaps.count - 1 {
                                    let nextSelected = selections.map?.id == activeMaps[index + 1].id
                                    if !isSelected && !nextSelected {
                                        Divider()
                                            .padding(.leading, 12.0)
                                    }
                                }
                            }
                        }
                        .background(Color.primary.opacity(0.06))
                        .clipShape(.rect(cornerRadius: ControlMenuMetrics.contentCornerRadius, style: .continuous))
                        .padding(.horizontal, ControlMenuMetrics.padding)
                        .padding(.vertical, ControlMenuMetrics.padding)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                            listContentHeight = height
                        }
                    }
                    .frame(height: min(max(listContentHeight, 60.0), maxListHeight - editRowHeight))
                    .defaultScrollAnchor(selectedMapAnchor)
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollIndicators(.hidden)
                    .mask {
                        VStack(spacing: 0.0) {
                            LinearGradient(
                                colors: [isListScrollable ? .clear : .black, .black],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 16.0)
                            Rectangle()
                            LinearGradient(
                                colors: [.black, isListScrollable ? .clear : .black],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 16.0)
                        }
                    }

                    if let selectedMap {
                        Divider()
                            .padding(.horizontal, ControlMenuMetrics.padding)
                        CustomMapEditAction { edit(selectedMap, in: event, close: close) }
                    }
                } else {
                    VStack(spacing: 6.0) {
                        Text("CustomEvents.NoMaps")
                            .font(.subheadline.weight(.semibold))
                        Text("CustomEvents.Picker.EmptyHint")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, ControlMenuMetrics.padding)
                    .padding(.vertical, 24.0)
                }
            }
        }
        .alert(
            "CustomEvents.DeleteMap.Title",
            isPresented: Binding(
                get: { mapPendingDeletion != nil },
                set: { if !$0 { mapPendingDeletion = nil } }
            ),
            presenting: mapPendingDeletion
        ) { target in
            Button("Shared.Cancel", role: .cancel) {
                mapPendingDeletion = nil
            }
            Button("Shared.Delete", role: .destructive) {
                let eventID = target.eventID
                let mapID = target.map.id
                mapPendingDeletion = nil
                Task {
                    await customEvents.deleteMap(in: eventID, mapID: mapID)
                }
            }
        } message: { _ in
            Text("CustomEvents.DeleteMap.Message")
        }
        .customEventDeletion($eventPendingDeletion)
    }

    @ViewBuilder
    func mapRow(_ map: CustomMap, in event: CustomEvent, isSelected: Bool, close: @escaping () -> Void) -> some View {
        Button {
            select(map: map)
            close()
        } label: {
            HStack(spacing: 10.0) {
                VStack(alignment: .leading, spacing: 2.0) {
                    Text(map.hallName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : .primary)
                        .lineLimit(1)
                    Text(customEvents.dayLabel(for: map.dayID, in: event))
                        .font(.caption)
                        .foregroundStyle(isSelected ? .white.opacity(0.85) : .secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8.0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 12.0)
            .padding(.vertical, 9.0)
            .background(isSelected ? Color.accentColor : Color.clear)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("CustomEvents.Editor.Title", systemImage: "square.and.pencil") {
                edit(map, in: event, close: close)
            }
            Button("Shared.Delete", systemImage: "trash", role: .destructive) {
                if event.maps.count == 1 {
                    eventPendingDeletion = event
                } else {
                    mapPendingDeletion = (eventID: event.id, map: map)
                }
            }
        }
    }

    func edit(_ map: CustomMap, in event: CustomEvent, close: () -> Void) {
        close()
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            unifier.mapEditRequest = MapEditRequest(eventID: event.id, mapID: map.id)
        }
    }

    func select(map: CustomMap) {
        if let dbDate = database.dates().first(where: { $0.id == map.dayID }) {
            selections.date = dbDate
        }
        if let dbMap = database.maps().first(where: { $0.id == map.id }) {
            selections.map = dbMap
        }
    }
}
