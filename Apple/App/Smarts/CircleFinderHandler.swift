import SwiftUI
import AXiS

/// Opens the circles that App Intents, Visual Intelligence and shared posts ask for.
struct CircleFinderHandlerModifier: ViewModifier {

    @Environment(Authenticator.self) var authenticator
    @Environment(CustomEventStore.self) var customEvents
    @Environment(Database.self) var database
    @Environment(Events.self) var planner
    @Environment(Oasis.self) var oasis
    @Environment(Unifier.self) var unifier

    @State var router = CircleFinderRouter.shared

    func body(content: Content) -> some View {
        content
            .task(id: router.pendingCircle) {
                guard let identifier = router.pendingCircle else { return }
                // A cold launch from an intent arrives before the catalog is open, and a
                // circle picked in the attachment sheet arrives before that sheet has gone.
                var attempts = 0
                while (database.getTextDatabase() == nil || oasis.isShowing
                       || unifier.pendingAttachmentData != nil) && attempts < 60 {
                    attempts += 1
                    try? await Task.sleep(for: .milliseconds(500))
                }
                guard !Task.isCancelled else { return }
                router.pendingCircle = nil
                guard let parsed = CircleEntity.parse(identifier),
                      parsed.eventNumber == planner.activeEventNumber,
                      let circle = database.circles([parsed.circleID]).first else { return }
                unifier.append(.circleDetail(circle: circle))
            }
            .task(id: router.pendingCustomCircleText) {
                guard let text = router.pendingCustomCircleText else { return }
                var attempts = 0
                while (!authenticator.isReady || oasis.isShowing) && attempts < 60 {
                    attempts += 1
                    try? await Task.sleep(for: .milliseconds(250))
                }
                guard !Task.isCancelled else { return }
                router.pendingCustomCircleText = nil
                guard customEvents.hasAnyMaps else {
                    unifier.isCustomMapRequiredAlertPresented = true
                    return
                }
                if !authenticator.isUsingWithoutAccount {
                    authenticator.enterWithoutAccount()
                    try? await Task.sleep(for: .milliseconds(300))
                }
                unifier.addCircleRequest = AddCircleRequest(importedText: text)
            }
    }
}

/// Shows the circles found in shared text above the panel, which stays open underneath.
struct CircleFinderSheetModifier: ViewModifier {

    @Environment(Unifier.self) var unifier

    @State var router = CircleFinderRouter.shared
    @State var circleToOpen: ComiketCircle?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: Binding(
                get: { router.pendingText != nil },
                set: { if !$0 { router.pendingText = nil } }
            )) {
                if let circleToOpen {
                    self.circleToOpen = nil
                    unifier.append(.circleDetail(circle: circleToOpen))
                }
            } content: {
                if let text = router.pendingText {
                    CircleFinderView(text: text) { circle in
                        circleToOpen = circle
                    }
                }
            }
    }
}

extension View {
    func circleFinderHandler() -> some View {
        self.modifier(CircleFinderHandlerModifier())
    }

    func circleFinderSheet() -> some View {
        self.modifier(CircleFinderSheetModifier())
    }
}
