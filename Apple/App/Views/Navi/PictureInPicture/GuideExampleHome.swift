import SwiftUI

struct GuideExampleHome: View {

    var body: some View {
        GeometryReader { proxy in
            let side = min(30, proxy.size.width / 13)
            VStack(spacing: 0) {
                ForEach(0..<3) { _ in
                    HStack(spacing: 0) {
                        ForEach(0..<6) { _ in
                            icon(side)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.horizontal, proxy.size.width / 14)
                    .frame(maxHeight: .infinity)
                }
                HStack(spacing: side * 0.23) {
                    ForEach(0..<6) { _ in icon(side) }
                    Divider().frame(height: side)
                    ForEach(0..<3) { _ in icon(side) }
                }
                .padding(side * 0.25)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: side * 0.55))
                .padding(.bottom, 6)
            }
            .padding(.top, 10)
        }
        .background {
            LinearGradient(
                colors: [
                    Color(red: 0.58122, green: 0.82720, blue: 0.99659),
                    Color(red: 0.44932, green: 0.55699, blue: 0.93725)
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
    }

    private func icon(_ side: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: side * 0.25)
            .fill(Color(uiColor: .secondarySystemBackground))
            .frame(width: side, height: side)
    }
}
