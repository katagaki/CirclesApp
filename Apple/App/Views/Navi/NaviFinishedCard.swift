import AXiS
import SwiftUI

struct NaviFinishedCard: View {

    @Environment(Database.self) var database
    @Environment(Navigator.self) var navigator

    var body: some View {
        if navigator.canCircleBack {
            VStack(alignment: .leading, spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) {
                        NaviFinishedSummary()
                        Spacer(minLength: 12)
                        circleBackButton
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        NaviFinishedSummary()
                        circleBackButton
                    }
                }
                NaviReturnCard()
            }
        } else {
            NaviFinishedSummary()
        }
    }

    private var circleBackButton: some View {
        Button("Route.Return.Start") {
            navigator.circleBack(database: database)
        }
        .buttonStyle(.glassProminent)
        .font(.subheadline.weight(.semibold))
        .controlSize(.large)
    }
}
