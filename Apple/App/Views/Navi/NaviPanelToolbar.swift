import SwiftUI

struct NaviPanelToolbar: View {
    @Environment(Unifier.self) private var unifier
    @Environment(Navigator.self) private var navigator

    @Binding var searchTerm: String
    @Binding var isSearchActive: Bool
    let showHelp: () -> Void

    var body: some View {
        if unifier.usesWidePanel || !navigator.isActive {
            PanelToolbar {
                if unifier.usesWidePanel {
                    Spacer(minLength: 0)
                }
                if !navigator.isActive {
                    HStack(spacing: 8) {
                        PanelSearch(text: $searchTerm, isPresented: $isSearchActive)
                        Button(action: showHelp) {
                            Label("Route.Onboarding.Open", systemImage: "questionmark")
                                .panelIcon()
                        }
                    }
                    .frame(maxWidth: unifier.usesWidePanel ? 430 : nil)
                }
            }
        }
    }
}
