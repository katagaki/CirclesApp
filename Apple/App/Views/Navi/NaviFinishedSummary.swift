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
                Group {
                    if navigator.canCircleBack {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.counterclockwise.circle.fill")
                                .foregroundStyle(.indigo)
                                .accessibilityHidden(true)
                            Text("Route.Return.Count.\(navigator.returnQueue.pending.count)")
                        }
                    } else if navigator.returnQueue.isReturning {
                        Text("Route.Return.Complete")
                    } else {
                        Text("Navi.Finished.Message.\(navigator.route?.stops.count ?? 0)")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(navigator.canCircleBack ? .primary : .secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
