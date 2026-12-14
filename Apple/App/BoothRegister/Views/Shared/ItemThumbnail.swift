import SwiftUI

struct ItemThumbnail: View {
    var name: String
    var photoData: Data?
    var size: CGFloat = 44
    var cornerRadius: CGFloat = 10

    var body: some View {
        Group {
            if let data = photoData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle()
                    .fill(Self.color(for: name).gradient)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    static func color(for name: String) -> Color {
        let idx = abs(Int(name.unicodeScalars.first?.value ?? 0)) % palette.count
        return Color(hex: palette[idx])
    }

    private static let palette: [String] = [
        "#C7372A", "#1F5AA6", "#1E8A38", "#A07300",
        "#6A3FB0", "#B43374", "#9C5F00", "#1A6E5E"
    ]
}
