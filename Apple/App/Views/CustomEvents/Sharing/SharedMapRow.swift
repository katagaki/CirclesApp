import SwiftUI

struct SharedMapRow: View {

    let map: CustomMap
    let dayLabel: String
    let thumbnail: UIImage?

    var body: some View {
        HStack(spacing: 12.0) {
            Color.white
                .frame(width: 64.0, height: 64.0)
                .overlay {
                    if let thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFit()
                    }
                }
                .clipShape(.rect(cornerRadius: 8.0, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8.0, style: .continuous)
                        .stroke(Color.primary.opacity(0.12), lineWidth: 1.0)
                }
            VStack(alignment: .leading, spacing: 4.0) {
                Text(map.hallName)
                    .font(.headline)
                Text(dayLabel)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("CustomEvents.Shared.Spaces.\(map.spaces.count)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
