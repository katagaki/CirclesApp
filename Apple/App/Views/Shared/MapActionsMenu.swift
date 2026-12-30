import SwiftUI

struct MapActionsMenu: View {

    @Environment(Navigator.self) var navigator
    @Environment(Unifier.self) var unifier

    let destination: RouteDestination?
    var canLocate = true
    let locate: () -> Void

    @State private var isConfirmingReplacement = false
    @State private var isChoosingOrigin = false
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
                        isChoosingOrigin = true
                    }
                }
            }
        }
        .menuOrder(.fixed)
        .alert("Route.GoHere.Replace.Title", isPresented: $isConfirmingReplacement) {
            Button(role: .cancel) {}
            Button("Route.GoHere") {
                isChoosingOrigin = true
            }
        } message: {
            Text("Route.GoHere.Replace.Message")
        }
        .fullScreenCover(isPresented: $isChoosingOrigin) {
            guard let request else { return }
            self.request = nil
            navigator.requestedDirections = request
            unifier.openGuide()
        } content: {
            if let destination {
                RouteOriginPicker(destination: destination) { point in
                    request = RouteRequest(destination: destination, origin: point)
                    isChoosingOrigin = false
                }
            }
        }
    }
}
