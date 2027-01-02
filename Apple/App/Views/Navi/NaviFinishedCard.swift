import SwiftUI

struct NaviFinishedCard: View {

    @Environment(Navigator.self) var navigator

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NaviFinishedSummary()
            if navigator.canCircleBack {
                NaviReturnCard()
            }
        }
    }
}
