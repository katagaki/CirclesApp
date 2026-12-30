import SwiftUI

struct MapActionsMenu: View {

    @Environment(Navigator.self) var navigator
    @Environment(Unifier.self) var unifier

    let destination: RouteDestination?
    var canLocate = true
    let locate: () -> Void

    @State private var isConfirmingReplacement = false

    var body: some View {
        Menu("Circles.MapActions", systemImage: "mappin.and.ellipse") {
            Button("Circles.ShowOnMap", systemImage: "scope", action: locate)
                .disabled(!canLocate)
            if let destination {
                Button("Route.GoHere", systemImage: "figure.walk") {
                    if navigator.isActive && !navigator.isFinished {
                        isConfirmingReplacement = true
                    } else {
                        requestDirections(to: destination)
                    }
                }
            }
        }
        .menuOrder(.fixed)
        .alert("Route.GoHere.Replace.Title", isPresented: $isConfirmingReplacement, presenting: destination) { target in
            Button(role: .cancel) {}
            Button("Route.GoHere") {
                requestDirections(to: target)
            }
        } message: { _ in
            Text("Route.GoHere.Replace.Message")
        }
    }

    private func requestDirections(to destination: RouteDestination) {
        navigator.requestedDestination = destination
        unifier.openGuide()
    }
}
