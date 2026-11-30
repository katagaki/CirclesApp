import SwiftUI
import AXiS

struct CorporateLinkRow: View {

    let link: CorporateLink

    var body: some View {
        if let url = link.linkURL {
            Link(destination: url) {
                content
            }
        } else {
            content
        }
    }

    var content: some View {
        VStack(alignment: .leading, spacing: 6.0) {
            if let imageURL = link.imageURL {
                AsyncImage(url: imageURL) { image in
                    image
                        .resizable()
                        .scaledToFit()
                } placeholder: {
                    Rectangle()
                        .fill(.primary.opacity(0.05))
                        .frame(height: 60.0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let url = link.linkURL {
                HStack {
                    Text(url.absoluteString)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(.foreground)
                    Spacer()
                    Image(systemName: "safari")
                        .foregroundStyle(.foreground.opacity(0.5))
                }
            }
        }
    }
}
