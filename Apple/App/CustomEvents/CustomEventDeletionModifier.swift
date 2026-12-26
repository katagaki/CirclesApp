import ORBiT
import SwiftUI

/// Confirms deleting an event, and takes its shared copies offline first so they can still be withdrawn.
struct CustomEventDeletionModifier: ViewModifier {

    @Environment(CustomEventStore.self) var customEvents
    @Environment(SharedBuysSession.self) var sharedBuys

    @Binding var event: CustomEvent?

    @State private var failedEvent: CustomEvent?

    func body(content: Content) -> some View {
        content
            .alert(
                "CustomEvents.DeleteEvent.Title",
                isPresented: Binding(get: { event != nil }, set: { if !$0 { event = nil } }),
                presenting: event
            ) { event in
                Button("Shared.Cancel", role: .cancel) { }
                Button("Shared.Delete", role: .destructive) {
                    Task { await delete(event) }
                }
            } message: { event in
                Text(event.isPublished
                     ? "CustomEvents.DeleteEvent.PublishedMessage"
                     : "CustomEvents.DeleteEvent.Message")
            }
            .alert(
                "CustomEvents.DeleteEvent.WithdrawFailed.Title",
                isPresented: Binding(get: { failedEvent != nil }, set: { if !$0 { failedEvent = nil } }),
                presenting: failedEvent
            ) { event in
                Button("Shared.Retry") {
                    Task { await delete(event) }
                }
                Button("CustomEvents.DeleteEvent.WithdrawFailed.Delete", role: .destructive) {
                    Task { await customEvents.deleteEvent(event.id) }
                }
                Button("Shared.Cancel", role: .cancel) { }
            } message: { _ in
                Text("CustomEvents.DeleteEvent.WithdrawFailed.Message")
            }
    }

    func delete(_ event: CustomEvent) async {
        do {
            try await customEvents.withdraw(event.id, using: sharedBuys)
        } catch {
            failedEvent = event
            return
        }
        await customEvents.deleteEvent(event.id)
    }
}

extension View {
    func customEventDeletion(_ event: Binding<CustomEvent?>) -> some View {
        modifier(CustomEventDeletionModifier(event: event))
    }
}
