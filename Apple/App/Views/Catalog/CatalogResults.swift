import AXiS
import SwiftUI

struct CatalogResults: View {
    @Environment(CatalogCache.self) private var catalogCache
    @Environment(UserSelections.self) private var selections
    @Environment(Unifier.self) private var unifier
    @Environment(Events.self) private var planner

    let corporateBooths: [CorporateBooth]
    let displayMode: CircleDisplayMode
    @Binding var listDisplayMode: ListDisplayMode
    @Binding var gridColumns: Int

    @AppStorage("Customization.DoubleTapToVisit") private var isDoubleTapToVisitEnabled = true
    @Namespace private var namespace

    private var hasFilter: Bool {
        !selections.genres.isEmpty || selections.map != nil || catalogCache.searchedCircles != nil
    }

    var body: some View {
        ZStack {
            if selections.isCorporate {
                boothResults
            } else if catalogCache.isLoading {
                ProgressView("Circles.Loading")
                Color.clear
            } else {
                results
                    .id(catalogCache.searchedCircles != nil)
                if !hasFilter {
                    ContentUnavailableView(
                        "Circles.NoFilterSelected",
                        systemImage: "questionmark.square.dashed",
                        description: Text("Circles.NoFilterSelected.Description")
                    )
                }
            }
        }
    }

    private var boothResults: some View {
        let doubleTap: ((CorporateBooth) -> Void)? = isDoubleTapToVisitEnabled ? { booth in
            VisitActor.toggleInBackground(boothID: booth.id, eventNumber: planner.activeEventNumber)
        } : nil
        return CorporateGrid(
            booths: corporateBooths,
            columns: gridColumns,
            onSelect: { unifier.append(.corporateDetail(booth: $0)) },
            onDoubleTap: doubleTap
        )
    }

    @ViewBuilder
    private var results: some View {
        let circles = catalogCache.searchedCircles ?? catalogCache.displayedCircles
        let doubleTap = isDoubleTapToVisitEnabled ? toggleCircleVisit : nil
        switch displayMode {
        case .grid:
            CircleGrid(
                columns: $gridColumns,
                circles: circles,
                showsOverlayWhenEmpty: hasFilter,
                namespace: namespace,
                onSelect: openCircle,
                onDoubleTap: doubleTap
            )
        case .list:
            CircleList(
                circles: circles,
                showsOverlayWhenEmpty: hasFilter,
                displayMode: $listDisplayMode,
                namespace: namespace,
                onSelect: openCircle,
                onDoubleTap: doubleTap
            )
        }
    }

    private func openCircle(_ circle: ComiketCircle) {
        unifier.append(.namespacedCircleDetail(circle: circle, namespace: namespace))
    }

    private func toggleCircleVisit(_ circle: ComiketCircle) {
        VisitActor.toggleInBackground(circleID: circle.id, eventNumber: planner.activeEventNumber)
    }
}
