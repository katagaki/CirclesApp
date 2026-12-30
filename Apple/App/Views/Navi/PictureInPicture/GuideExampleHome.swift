import SwiftUI

struct GuideExampleHome: View {

    private let symbols = ["map.fill", "cloud.sun.fill", "envelope.fill", "camera.fill", "heart.fill", "calendar", "book.fill", "clock.fill", "message.fill", "sun.max.fill", "bookmark.fill", "gearshape.fill", "phone.fill", "safari.fill", "paperplane.fill", "folder.fill"]
    private let colors: [Color] = [.blue, .cyan, .indigo, .gray, .pink, .red, .orange, .purple, .green, .orange, .teal, .gray, .green, .blue, .indigo, .cyan]

    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<2) { row in
                HStack {
                    ForEach(0..<6) { column in
                        icon(row * 6 + column)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            Spacer()
            HStack(spacing: 14) {
                ForEach(12..<16) { icon($0) }
            }
            .padding(8)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 18))
        }
        .padding(.horizontal, 10)
        .padding(.top, 22)
        .padding(.bottom, 12)
        .background {
            LinearGradient(colors: [.indigo, .blue.opacity(0.62), .mint], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .accessibilityHidden(true)
    }

    private func icon(_ index: Int) -> some View {
        Image(systemName: symbols[index])
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(colors[index].gradient, in: .rect(cornerRadius: 8))
    }
}
