import SwiftUI
import TipKit
import AXiS

struct MapPopoverDetail: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Database.self) var database
    @Environment(Mapper.self) var mapper
    @Environment(Unifier.self) var unifier
    @Environment(Favorites.self) var favorites
    @Environment(Events.self) var planner
    @Environment(UserSelections.self) var selections

    @Environment(\.modelContext) var modelContext

    @State var selection: PopoverData?

    @State var circles: [ComiketCircle]?

    @AppStorage(wrappedValue: false, "Customization.ShowWebCut") var showWebCut: Bool
    @AppStorage(wrappedValue: true, "Customization.DoubleTapToVisit") var isDoubleTapToVisitEnabled: Bool

    @Namespace var popoverNamespace

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8.0) {
                if let circles {
                    if let spaceName = spaceName(of: circles) {
                        Text(spaceName)
                            .font(.body.weight(.semibold))
                    } else if let emptySpaceName = emptyCustomSpaceName() {
                        Text(emptySpaceName)
                            .font(.body.weight(.semibold))
                    }
                    if circles.isEmpty && authenticator.isUsingWithoutAccount {
                        Button {
                            openAddCircleForSelectedSpace()
                        } label: {
                            Label("CustomEvents.Popover.AddCircle", systemImage: "plus.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6.0)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    ForEach(Array(circles.enumerated()), id: \.element.id) { index, circle in
                        HStack {
                            CircleCutImage(
                                circle, in: popoverNamespace, cutType: .web,
                                showSpaceName: .constant(false), showDay: .constant(false)
                            )
                            .frame(width: 49.0, height: 70.0, alignment: .center)
                            VStack(alignment: .leading, spacing: 2.0) {
                                Text(circle.circleName)
                                    .lineLimit(2)
                                if let extendedInfo = circle.extendedInformation,
                                   let memo = favorites.wcIDMappedItems?[extendedInfo.webCatalogID]?.favorite.memo,
                                   !memo.isEmpty {
                                    Text(memo)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            Spacer(minLength: 0.0)
                        }
                        .contentShape(.rect)
                        .onFastDoubleTap(doubleTap: {
                            if isDoubleTapToVisitEnabled {
                                let circleID = circle.id
                                let eventNumber = planner.activeEventNumber
                                Task.detached {
                                    let actor = VisitActor(modelContainer: sharedModelContainer)
                                    await actor.toggleVisit(circleID: circleID, eventNumber: eventNumber)
                                }
                            }
                        }, singleTap: {
                            if unifier.isMinimized {
                                unifier.selectedDetent = .height(360)
                            }
                            unifier.append(.circleDetail(circle: circle))
                        })
                        .popoverTip((index == 0 && isDoubleTapToVisitEnabled) ? DoubleTapVisitTip() : nil)
                    }
                    if !circles.isEmpty && authenticator.isUsingWithoutAccount {
                        Button {
                            openAddCircleForSelectedSpace()
                        } label: {
                            Label("CustomEvents.Popover.AddAnother", systemImage: "plus")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                } else {
                    ProgressView()
                        .padding()
                }
            }
            .presentationCompactAdaptation(.popover)
            .onAppear {
                fetchCircles()
            }
        }
    }

    func spaceName(of circles: [ComiketCircle]) -> String? {
        guard let first = circles.first, let block = first.block else { return nil }
        let hallInitial = String(selections.map?.name.prefix(1) ?? "")
        let hall = ["東", "西", "南"].contains(hallInitial) ? hallInitial : ""
        let letters = ["a", "b", "c"]
        let suffixes = Set(circles.map(\.spaceNumberSuffix)).sorted()
            .filter { letters.indices.contains($0) }
            .map { letters[$0] }
            .joined()
        return "\(hall)\(block.name)\(String(format: "%02d", first.spaceNumber))\(suffixes)"
    }

    func emptyCustomSpaceName() -> String? {
        guard authenticator.isUsingWithoutAccount,
              let selection,
              let mapID = selections.map?.id,
              let space = customEvents.customSpace(
                  mapID: mapID,
                  blockID: selection.layout.blockID,
                  spaceNumber: selection.layout.spaceNumber
              ) else { return nil }
        return space.displayName
    }

    func openAddCircleForSelectedSpace() {
        guard let selection,
              let event = customEvents.activeEvent,
              let mapID = selections.map?.id,
              let map = customEvents.customMap(id: mapID),
              let space = customEvents.customSpace(
                  mapID: mapID,
                  blockID: selection.layout.blockID,
                  spaceNumber: selection.layout.spaceNumber
              ) else { return }
        mapper.popoverData = nil
        unifier.addCircleRequest = AddCircleRequest(
            preselectedSpace: CustomSpaceSelection(
                eventID: event.id,
                mapID: map.id,
                dayID: map.dayID,
                blockID: space.blockID,
                blockName: space.blockName,
                spaceNumber: space.spaceNumber
            )
        )
    }

    func fetchCircles() {
        if let selection {
            if selection.ids.isEmpty {
                self.circles = []
                return
            }
            Task.detached {
                let textDatabase = await database.getTextDatabase()
                let actor = DataFetcher(database: textDatabase)
                let circleIdentifiers = await actor.circles(withWebCatalogIDs: selection.ids)
                await MainActor.run {
                    let circles = database.circles(circleIdentifiers, reversed: selection.reversed)
                    self.circles = circles
                }
            }

        }
    }

}
