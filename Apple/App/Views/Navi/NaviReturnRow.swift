import AXiS
import SwiftUI

struct NaviReturnRow: View {

    let stop: RouteStop
    let hall: String?
    let circle: ComiketCircle?

    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 12) {
            cut
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                let location = [hall, stop.spaceName].compactMap { $0 }.joined(separator: " ")
                CircleBlockPill(LocalizedStringKey(location))
                Text(stop.name)
                    .font(.subheadline.weight(.medium))
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var cut: some View {
        if stop.isCorporate {
            CorporateCutImage(boothID: stop.circleID)
                .frame(width: 64, height: 48)
        } else {
            Group {
                if let circle {
                    CircleCutImage(
                        circle, in: namespace, showVisitStatus: false,
                        showSpaceName: .constant(false), showDay: .constant(false)
                    )
                } else {
                    Rectangle().fill(.quaternary)
                }
            }
            .frame(width: 38, height: 54)
        }
    }
}
