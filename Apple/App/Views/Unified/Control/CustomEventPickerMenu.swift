import SwiftUI

struct CustomEventPickerMenu: View {

    @Environment(CustomEventStore.self) var customEvents
    @Environment(Unifier.self) var unifier

    var menuWidth: CGFloat {
        let column: CGFloat = 268
        guard unifier.isLandscapeSheet else { return column }
        let padding = 2 * ControlMenuMetrics.padding
        return min(2 * column + padding, max(column, unifier.availableMenuWidth - padding))
    }

    @State private var listContentHeight: CGFloat = 0.0
    @State private var eventPendingDeletion: CustomEvent?

    var maxListHeight: CGFloat {
        let footer: CGFloat = unifier.isLandscapeSheet ? 0 : 212
        return min(320, max(120, unifier.availableMenuHeight - footer))
    }

    var isListScrollable: Bool {
        listContentHeight > maxListHeight + 1.0
    }

    var selectedEventAnchor: UnitPoint {
        guard customEvents.events.count > 1,
              let index = customEvents.events.firstIndex(where: { $0.id == customEvents.activeEvent?.id })
        else { return .top }
        return UnitPoint(x: 0.5, y: Double(index) / Double(customEvents.events.count - 1))
    }

    var body: some View {
        let landscape = unifier.isLandscapeSheet
        let layout = landscape ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        ControlMenu(
            contentWidth: menuWidth,
            isContentEdgeToEdge: true,
            isVerticallyEdgeToEdge: true
        ) { close in
            layout {
                if customEvents.events.isEmpty {
                    VStack(spacing: 6.0) {
                        Text("CustomEvents.NoMaps")
                            .font(.subheadline.weight(.semibold))
                        Text("CustomEvents.Picker.EmptyHint")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, ControlMenuMetrics.padding)
                    .padding(.vertical, 24.0)
                } else {
                    ScrollView {
                        VStack(spacing: 0.0) {
                            ForEach(Array(customEvents.events.enumerated()), id: \.element.id) { index, event in
                                let isSelected = customEvents.activeEvent?.id == event.id
                                eventRow(event, isSelected: isSelected, close: close)
                                if index < customEvents.events.count - 1 {
                                    let nextSelected = customEvents.activeEvent?.id == customEvents.events[index + 1].id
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
                        .padding(.top, ControlMenuMetrics.padding)
                        .padding(.bottom, 14.0)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                            listContentHeight = height
                        }
                    }
                    .frame(height: min(max(listContentHeight, 60.0), maxListHeight))
                    .defaultScrollAnchor(selectedEventAnchor)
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
                    .padding(landscape ? .vertical : .horizontal, ControlMenuMetrics.padding)

                if landscape {
                    ScrollView {
                        CustomMapImportActions(close: close)
                    }
                    .defaultScrollAnchor(.center, for: .alignment)
                    .scrollBounceBehavior(.basedOnSize)
                } else {
                    CustomMapImportActions(close: close)
                }
            }
            .frame(height: landscape ? maxListHeight : nil)
        }
        .customEventDeletion($eventPendingDeletion)
    }

    @ViewBuilder
    func eventRow(_ event: CustomEvent, isSelected: Bool, close: @escaping () -> Void) -> some View {
        Button {
            if customEvents.activeEvent?.id != event.id {
                customEvents.selectEvent(event.id)
            }
            close()
        } label: {
            HStack(spacing: 10.0) {
                Text(event.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? .white : .primary)
                    .lineLimit(1)
                Spacer(minLength: 8.0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 12.0)
            .padding(.vertical, 11.0)
            .background(isSelected ? Color.accentColor : Color.clear)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("CustomEvents.Share.Title", systemImage: "square.and.arrow.up") {
                close()
                unifier.share(event)
            }
            Button("Shared.Delete", systemImage: "trash", role: .destructive) {
                eventPendingDeletion = event
            }
        }
    }
}
