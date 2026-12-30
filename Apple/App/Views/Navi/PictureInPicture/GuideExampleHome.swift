import SwiftUI

struct GuideExampleHome: View {

    let columns: Int

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<4) { _ in
                HStack {
                    ForEach(0..<columns, id: \.self) { _ in
                        icon
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            HStack(spacing: 14) {
                ForEach(0..<4) { _ in icon }
            }
            .padding(6)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 18))
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 9)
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

    private var icon: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(Color(uiColor: .secondarySystemBackground))
            .frame(width: 36, height: 36)
    }
}
