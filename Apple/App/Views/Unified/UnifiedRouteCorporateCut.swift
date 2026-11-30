import AXiS
import SwiftUI

/// The cut of the corporate booth the route is heading to. Tapping it opens the booth in the panel.
struct UnifiedRouteCorporateCut: View {

    @Environment(Unifier.self) var unifier

    let booth: CorporateBooth?

    var body: some View {
        Group {
            if let booth {
                Button {
                    if unifier.isMinimized || !unifier.isPresenting {
                        unifier.selectedDetent = .height(360)
                    }
                    unifier.append(.corporateDetail(booth: booth))
                } label: {
                    CorporateCutImage(boothID: booth.id)
                }
                .buttonStyle(.plain)
            } else {
                Rectangle()
                    .fill(.quaternary)
            }
        }
        .frame(width: 72.0, height: 54.0)
    }
}
