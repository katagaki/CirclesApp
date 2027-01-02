import SwiftUI
import AXiS
import RADiUS

struct HallGroupedCircleGrid: View {

    let gridSpacing: CGFloat = 1.0
    let heightRatio: CGFloat = 256.0 / 180.0

    @EnvironmentObject var filters: FavoritesFilters

    @Binding var columns: Int
    var sections: [FavoritesHallSection]
    var namespace: Namespace.ID
    var onSelect: (ComiketCircle) -> Void
    var onDoubleTap: ((ComiketCircle) -> Void)?

    @AppStorage(wrappedValue: false, "Customization.ShowWebCut") var showWebCut: Bool

    @State var width: CGFloat = 0.0
    @State var noticeHeight: CGFloat = 0.0
    @State var scrollPosition = ScrollPosition()
    @State var scrollOffset = FavoritesScrollOffset()

    @Namespace var pinchNamespace

    var displayedColumns: Int {
        GridDisplayMode.displayedColumns(columns, width: width)
    }

    var columnCounts: [Int] {
        GridDisplayMode.columnRange.map { GridDisplayMode.displayedColumns($0, width: width) }
    }

    var gridItems: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: gridSpacing), count: displayedColumns)
    }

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
            PinchZoomGrid(
                columnCount: displayedColumns,
                columnCounts: columnCounts,
                sections: pinchSections,
                spacing: gridSpacing,
                heightRatio: heightRatio,
                onColumnCountChange: setDisplayedColumns,
                header: { index in
                    VStack(spacing: 0.0) {
                        if index == 0 && showsNotice {
                            WebCatalogFavoriteNotice()
                        }
                        header(of: sections[index]) { }
                    }
                },
                cell: { section, index in
                    CircleCutImage(
                        sections[section].entries[index].circle, in: pinchNamespace,
                        cutType: showWebCut ? .web : .catalog,
                        displayMode: GridDisplayMode(nearestTo: columns),
                        showSpaceName: .constant(false), showDay: .constant(false)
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
                                    LazyVGrid(columns: gridItems, spacing: gridSpacing) {
                                        ForEach(section.entries) { entry in
                                            CircleGridItem(
                                                circle: entry.circle,
                                                columns: columns,
                                                showsTip: entry.id == sections.first?.entries.first?.id,
                                                namespace: namespace,
                                                onSelect: onSelect,
                                                onDoubleTap: onDoubleTap
                                            )
                                        }
                                    }
                                }
                            } header: {
                                header(of: section) { toggle(section) }
                            }
                        }
                    }
                }
            )
        }
        .scrollPosition($scrollPosition)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: {
            scrollOffset.value = $1
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .frame(maxHeight: .infinity)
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
        let count = displayedColumns
        let cellWidth = (width - gridSpacing * CGFloat(count - 1)) / CGFloat(count)
        return pinchSections.prefix(index).reduce(showsNotice && index == 0 ? noticeHeight : 0.0) {
            let rows = CGFloat(($1.count + count - 1) / count)
            return $0 + $1.leading + rows * cellWidth * heightRatio + max(rows - 1.0, 0.0) * gridSpacing
        }
    }

    func setDisplayedColumns(_ displayedColumns: Int) {
        if let match = GridDisplayMode.columnRange.first(where: {
            GridDisplayMode.displayedColumns($0, width: width) == displayedColumns
        }) {
            columns = match
        }
    }
}
