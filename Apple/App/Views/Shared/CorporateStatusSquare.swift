import SwiftUI
import RADiUS

struct CorporateStatusSquare: View {

    let color: WebCatalogColor?
    let isVisited: Bool
    let size: CGFloat

    var body: some View {
        ZStack {
            Rectangle()
                .fill(color?.backgroundColor() ?? .white)
            if isVisited {
                Image(systemName: "checkmark")
                    .resizable()
                    .scaledToFit()
                    .fontWeight(.black)
                    .foregroundStyle(color?.foregroundColor() ?? .black.opacity(0.9))
                    .padding(size * 0.18)
            }
        }
        .frame(width: size, height: size)
        .overlay {
            Rectangle()
                .strokeBorder(.white, lineWidth: max(1.0, size * 0.08))
        }
        .shadow(color: .black.opacity(0.3), radius: size * 0.12, y: size * 0.04)
    }
}
