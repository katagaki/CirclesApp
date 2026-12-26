import SwiftUI

extension View {
    func cutFailureAlert(_ failure: Binding<CutFailure?>) -> some View {
        alert(
            failure.wrappedValue?.title ?? "",
            isPresented: Binding(
                get: { failure.wrappedValue != nil },
                set: { if !$0 { failure.wrappedValue = nil } }
            ),
            presenting: failure.wrappedValue
        ) { _ in
            Button(role: .close) {}
        } message: { failure in
            Text(failure.message)
        }
    }
}
