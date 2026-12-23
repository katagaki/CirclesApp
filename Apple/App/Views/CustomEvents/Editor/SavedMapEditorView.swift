import SwiftUI

struct SavedMapEditorView: View {

    @Environment(CustomEventStore.self) private var customEvents

    let request: MapEditRequest

    @State private var map: CustomMap?
    @State private var image: CGImage?

    var body: some View {
        if let map, let image {
            MapEditorView(
                title: map.hallName,
                image: image,
                areas: map.spaces.map { MapArea(space: $0, defaultSize: map.spaceSize) }
            ) { areas in
                await customEvents.updateSpaces(in: request.eventID, mapID: request.mapID, areas: areas)
            }
        } else {
            ProgressView()
                .onAppear {
                    map = customEvents.events.first { $0.id == request.eventID }?
                        .maps.first { $0.id == request.mapID }
                    image = map.flatMap { customEvents.mapImage(for: $0)?.cgImage }
                }
        }
    }
}
