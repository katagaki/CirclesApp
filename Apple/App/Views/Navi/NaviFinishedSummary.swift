import SwiftUI

struct NaviFinishedSummary: View {

    @Environment(Navigator.self) var navigator

    private var title: LocalizedStringKey {
        navigator.canCircleBack ? "Navi.Finished.SavedTitle" : "Navi.Finished.Title"
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "flag.checkered")
                .font(.title2.weight(.bold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(Color.green.gradient, in: .rect(cornerRadius: 14))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                if !navigator.canCircleBack {
                    Group {
                        if navigator.returnQueue.isReturning {
                            Text("Route.Return.Complete")
                        } else {
                            Text("Navi.Finished.Message.\(navigator.route?.stops.count ?? 0)")
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
