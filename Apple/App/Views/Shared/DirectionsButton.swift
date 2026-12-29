import SwiftUI

struct DirectionsButton: View {

    @Environment(Navigator.self) var navigator
    @Environment(Unifier.self) var unifier

    let destination: RouteDestination

    @State var isConfirmingReplacement: Bool = false

    var body: some View {
        Button {
            if navigator.isActive && !navigator.isFinished {
                isConfirmingReplacement = true
            } else {
                requestDirections()
            }
        } label: {
            HStack(spacing: 8.0) {
                Image(systemName: "figure.walk")
                    .accessibilityHidden(true)
                Text("Route.GoHere")
            }
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .alert("Route.GoHere.Replace.Title", isPresented: $isConfirmingReplacement) {
            Button(role: .cancel) {}
            Button("Route.GoHere") {
                requestDirections()
            }
        } message: {
            Text("Route.GoHere.Replace.Message")
        }
    }

    func requestDirections() {
        navigator.requestedDestination = destination
        unifier.openGuide()
    }
}
