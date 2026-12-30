import SwiftUI

struct GuidePictureInPictureDirections: View {

    static let height: CGFloat = 72.0

    var body: some View {
        HStack(spacing: 10.0) {
            NaviStatusIcon(size: 40.0)
            NaviStatusTitle()
                .font(.system(size: 16.0, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12.0)
        .frame(height: Self.height)
        .background(Color(uiColor: .systemBackground).opacity(0.6))
    }
}
