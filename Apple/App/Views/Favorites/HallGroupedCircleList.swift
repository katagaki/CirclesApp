import SwiftUI
import AXiS
import RADiUS

struct HallGroupedCircleList: View {

    @EnvironmentObject var filters: FavoritesFilters

    var sections: [FavoritesHallSection]
    @Binding var displayMode: ListDisplayMode
    var namespace: Namespace.ID
    var onSelect: (ComiketCircle) -> Void
    var onDoubleTap: ((ComiketCircle) -> Void)?

    @Environment(\.displayScale) var displayScale
    @State var noticeHeight: CGFloat = 0.0
    @State var scrollPosition = ScrollPosition()
    @State var scrollOffset = FavoritesScrollOffset()

    @Namespace var pinchNamespace

    let modes: [ListDisplayMode] = [.compact, .regular]

    var showsNotice: Bool {
        sections.contains { $0.entries.contains { $0.color == .uncolored } }
    }

    var pinchSections: [PinchZoomSection] {
        sections.enumerated().map { index, section in
            PinchZoomSection(
                count: filters.collapsedHalls.contains(section.id) ? 0 : section.entries.count,
                leading: FavoritesHallHeader.height + (index == 0 && showsNotice ? noticeHeight : 0.0)
            )
        }
    }

    var body: some View {
        ScrollView {
            PinchZoomList(
                level: modes.firstIndex(of: displayMode) ?? 0,
                rowHeights: modes.map { rowHeight(of: $0) },
                sections: pinchSections,
                onLevelChange: { displayMode = modes[$0] },
                header: { index in
                    VStack(spacing: 0.0) {
                        if index == 0 && showsNotice {
                            WebCatalogFavoriteNotice()
                        }
                        header(of: sections[index]) { }
                    }
                },
                row: { section, index, session, progress in
                    let entry = sections[section].entries[index]
                    PinchZoomListRow(
                        circle: entry.circle,
                        namespace: pinchNamespace,
                        regularWeight: session.weight(of: 1, progress: progress),
                        dividerLeading: 100.0,
                        background: background(of: entry)
                    )
                },
                content: {
                    LazyVStack(spacing: 0.0, pinnedViews: [.sectionHeaders]) {
                        if showsNotice {
                            WebCatalogFavoriteNotice()
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                                    noticeHeight = $0
                                }
                        }
                        ForEach(sections) { section in
                            Section {
                                if !filters.collapsedHalls.contains(section.id) {
                                    ForEach(section.entries) { entry in
                                        CircleListItem(
                                            circle: entry.circle,
                                            displayMode: displayMode,
                                            background: background(of: entry),
                                            showsTip: entry.id == sections.first?.entries.first?.id,
                                            namespace: namespace,
                                            onSelect: onSelect,
                                            onDoubleTap: onDoubleTap
                                        )
                                    }
                                }
                            } header: {
                                header(of: section) { toggle(section) }
                            }
                        }
                    }
                    // HACK: A fresh stack measures every row anew instead of keeping the previous size's cached heights
                    .id(displayMode)
                }
            )
        }
        .scrollPosition($scrollPosition)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: {
            scrollOffset.value = $1
        }
    }

    func header(of section: FavoritesHallSection, onToggle: @escaping () -> Void) -> some View {
        FavoritesHallHeader(
            section: section,
            isCollapsed: filters.collapsedHalls.contains(section.id),
            onToggle: onToggle
        )
    }

    func toggle(_ section: FavoritesHallSection) {
        let top = headerTop(of: section)
        withAnimation(.smooth.speed(2.0)) {
            filters.toggleCollapsedHall(section.id)
            if scrollOffset.value > top {
                scrollPosition.scrollTo(y: top)
            }
        }
    }

    func headerTop(of section: FavoritesHallSection) -> CGFloat {
        let index = sections.firstIndex { $0.id == section.id } ?? 0
        return pinchSections.prefix(index).reduce(showsNotice && index == 0 ? noticeHeight : 0.0) {
            $0 + $1.leading + CGFloat($1.count) * rowHeight(of: displayMode)
        }
    }

    func rowHeight(of mode: ListDisplayMode) -> CGFloat {
        mode.rowHeight + 1.0 / displayScale
    }

    func background(of entry: FavoritesHallSection.Entry) -> AnyShapeStyle {
        entry.color.map { AnyShapeStyle($0.backgroundColor().tertiary) } ?? AnyShapeStyle(.clear)
    }
}
