import SwiftUI

struct SharedBuysStartView: View {
    let scan: () -> Void
    let create: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Buys.Shared.NotStarted", systemImage: "person.2")
        } description: {
            Text("Buys.Shared.Explain")
                .frame(maxWidth: 400)
        } actions: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { actions }.fixedSize()
                VStack(spacing: 10) { actions }
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        Button(action: scan) {
            Label("Buys.Guest.Scan", systemImage: "qrcode.viewfinder")
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 32)
        }
        .buttonStyle(.glass)
        .foregroundStyle(.primary)
        Button(action: create) {
            Text("Buys.Shared.Create")
                .font(.subheadline.weight(.semibold))
                .frame(minWidth: 48, minHeight: 32)
        }
        .buttonStyle(.glassProminent)
    }
}
