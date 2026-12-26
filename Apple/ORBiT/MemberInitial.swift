import SwiftUI

public struct MemberInitial: View {

    let nickname: String
    var size: CGFloat = 26.0

    public init(nickname: String, size: CGFloat = 26.0) {
        self.nickname = nickname
        self.size = size
    }

    public var body: some View {
        Circle()
            .fill(color.gradient)
            .frame(width: size, height: size)
            .overlay {
                Text(String(nickname.prefix(1)))
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundStyle(.white)
            }
    }

    var color: Color {
        let palette: [Color] = [.orange, .teal, .purple, .pink, .indigo, .green]
        return palette[SharedBuysPalette.index(for: nickname, count: palette.count)]
    }
}
