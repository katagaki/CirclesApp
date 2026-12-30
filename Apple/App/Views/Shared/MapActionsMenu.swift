import SwiftUI

struct MapActionsMenu: View {

    private struct OriginSelection: Identifiable {
        let id = UUID()
        let destination: RouteDestination
        let viewport: MapViewport?
    }

    @Environment(Navigator.self) var navigator
    @Environment(Unifier.self) var unifier
    @Environment(Mapper.self) private var mapper

    let destination: RouteDestination?
    var canLocate = true
    let locate: () -> Void

    @State private var isConfirmingReplacement = false
    @State private var originSelection: OriginSelection?
    @State private var request: RouteRequest?

    var body: some View {
        Menu("Circles.MapActions", systemImage: "mappin.and.ellipse") {
            Button("Circles.ShowOnMap", systemImage: "scope", action: locate)
                .disabled(!canLocate)
            if destination != nil {
                Button("Route.GoHere", systemImage: "figure.walk") {
                    if navigator.isActive && !navigator.isFinished {
                        isConfirmingReplacement = true
                    } else {
                        chooseOrigin()
                    }
                }
            }
        }
        .menuOrder(.fixed)
        .alert("Route.GoHere.Replace.Title", isPresented: $isConfirmingReplacement) {
            Button(role: .cancel) {}
            Button("Route.GoHere", action: chooseOrigin)
        } message: {
            Text("Route.GoHere.Replace.Message")
        }
        .fullScreenCover(item: $originSelection) {
            guard let request else { return }
            self.request = nil
            navigator.requestedDirections = request
            unifier.openGuide()
        } content: { selection in
            RouteOriginPicker(destination: selection.destination, sourceViewport: selection.viewport) { point in
                request = RouteRequest(destination: selection.destination, origin: point)
                originSelection = nil
            }
        }
    }

    private func chooseOrigin() {
        guard let destination else { return }
        originSelection = OriginSelection(destination: destination, viewport: mapper.viewport)
    }
}
