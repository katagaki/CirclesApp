import SwiftUI

struct CircleCutCard: View {

    let item: CutLibraryItem

    @State private var thumbnail: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 8.0) {
            Color.clear
                .aspectRatio(1.0, contentMode: .fit)
                .overlay {
                    if let thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFit()
                            .border(.separator)
                            .shadow(color: .black.opacity(0.15), radius: 4.0, y: 2.0)
                    } else {
                        Rectangle()
                            .fill(.quaternary)
                            .aspectRatio(item.canvasSize, contentMode: .fit)
                    }
                }
            VStack(alignment: .leading, spacing: 2.0) {
                Text(item.circleName.isEmpty ? String(localized: "Cuts.Projects.Untitled") : item.circleName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Group {
                    if item.spaceNumber.isEmpty {
                        Text("\(Int(item.canvasSize.width))×\(Int(item.canvasSize.height))px")
                    } else {
                        Text(item.spaceNumber)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .contentShape(.rect)
        .task(id: item.updatedAt) {
            let url = item.thumbnailURL
            thumbnail = await Task.detached {
                UIImage(contentsOfFile: url.path)
            }.value
        }
    }
}
