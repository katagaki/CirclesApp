import AXiS
import SwiftUI

struct CustomMapPickerMenu: View {

    @Environment(CustomEventStore.self) var customEvents
    @Environment(Database.self) var database
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    let menuWidth: CGFloat = 296.0

    @State private var listContentHeight: CGFloat = 0.0

    var maxListHeight: CGFloat {
        let bottomReserve: CGFloat
        if unifier.displayMode == .sheet && unifier.isPresenting {
            bottomReserve = unifier.isMinimized ? (unifier.compactBarHeight + 40.0) : 410.0
        } else {
            bottomReserve = 48.0
        }
        let available = unifier.windowSize.height - unifier.controlFrame.minY - bottomReserve
        let importFooterAndPadding: CGFloat = 128.0
        return min(340.0, max(120.0, available - importFooterAndPadding))
    }

    var isListScrollable: Bool {
        listContentHeight > maxListHeight + 1.0
    }

    var body: some View {
        ControlMenu(
            contentWidth: menuWidth,
            isContentEdgeToEdge: true,
            isVerticallyEdgeToEdge: true
        ) { close in
            VStack(spacing: 0.0) {
                if customEvents.events.isEmpty {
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
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14.0) {
                            ForEach(customEvents.events) { event in
                                eventSection(event, close: close)
                            }
                        }
                        .padding(.horizontal, ControlMenuMetrics.padding)
                        .padding(.top, ControlMenuMetrics.padding)
                        .padding(.bottom, 14.0)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                            listContentHeight = height
                        }
                    }
                    .frame(height: min(max(listContentHeight, 60.0), maxListHeight))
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
                            .frame(height: 12.0)
                        }
                    }
                }

                Divider()
                    .padding(.horizontal, ControlMenuMetrics.padding)

                VStack(spacing: 4.0) {
                    Button {
                        close()
                        Task {
                            try? await Task.sleep(for: .milliseconds(250))
                            unifier.isMapFileImporterPresenting = true
                        }
                    } label: {
                        Label("CustomEvents.Import.File", systemImage: "doc")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12.0)
                            .padding(.vertical, 10.0)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)

                    Button {
                        close()
                        Task {
                            try? await Task.sleep(for: .milliseconds(250))
                            unifier.isMapPhotoPickerPresenting = true
                        }
                    } label: {
                        Label("CustomEvents.Import.Photos", systemImage: "photo.on.rectangle")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12.0)
                            .padding(.vertical, 10.0)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, ControlMenuMetrics.padding - 4.0)
                .padding(.top, 8.0)
                .padding(.bottom, ControlMenuMetrics.padding - 4.0)
            }
        }
    }

    @ViewBuilder
    func eventSection(_ event: CustomEvent, close: @escaping () -> Void) -> some View {
        let maps = sortedMaps(in: event)
        VStack(alignment: .leading, spacing: 6.0) {
            Text(event.name)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4.0)

            VStack(spacing: 0.0) {
                ForEach(Array(maps.enumerated()), id: \.element.id) { index, map in
                    let isSelected = isMapSelected(map, in: event)
                    mapRow(map, in: event, isSelected: isSelected, close: close)
                    if index < maps.count - 1 {
                        let nextSelected = isMapSelected(maps[index + 1], in: event)
                        if !isSelected && !nextSelected {
                            Divider()
                                .padding(.leading, 12.0)
                        }
                    }
                }
            }
            .background(Color.primary.opacity(0.06))
            .clipShape(.rect(cornerRadius: ControlMenuMetrics.contentCornerRadius, style: .continuous))
        }
    }

    func isMapSelected(_ map: CustomMap, in event: CustomEvent) -> Bool {
        customEvents.activeEvent?.id == event.id && selections.map?.id == map.id
    }

    func sortedMaps(in event: CustomEvent) -> [CustomMap] {
        event.maps.sorted { lhs, rhs in
            if lhs.dayID != rhs.dayID { return lhs.dayID < rhs.dayID }
            return lhs.id < rhs.id
        }
    }

    @ViewBuilder
    func mapRow(_ map: CustomMap, in event: CustomEvent, isSelected: Bool, close: @escaping () -> Void) -> some View {
        Button {
            select(map: map, in: event)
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
            Button("Shared.Delete", systemImage: "trash", role: .destructive) {
                Task {
                    await customEvents.deleteMap(in: event.id, mapID: map.id)
                }
            }
        }
    }

    func select(map: CustomMap, in event: CustomEvent) {
        if customEvents.activeEvent?.id != event.id {
            UserDefaults.standard.set(map.id, forKey: selectedMapKey)
            UserDefaults.standard.set(map.dayID, forKey: selectedDateKey)
            customEvents.selectEvent(event.id, mapID: map.id)
        } else {
            if let dbDate = database.dates().first(where: { $0.id == map.dayID }) {
                selections.date = dbDate
            }
            if let dbMap = database.maps().first(where: { $0.id == map.id }) {
                selections.map = dbMap
            }
        }
    }
}
