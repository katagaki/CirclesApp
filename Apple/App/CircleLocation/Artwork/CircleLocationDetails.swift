import SwiftUI

struct CircleLocationDetails: View {
    nonisolated static let maxWidth: CGFloat = 424

    let location: CircleLocation
    let date: Date
    let handle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                CircleBlockPill(LocalizedStringKey(location.dayLabel(on: date)), size: .large)
                    .layoutPriority(1)
                CircleBlockPill(LocalizedStringKey(location.hall + " " + location.circle.spaceName), size: .large)
                    .truncationMode(.head)
            }
            .dynamicTypeSize(.xxLarge)
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            Text(verbatim: location.circle.name.split(whereSeparator: \.isNewline).joined(separator: " "))
                .font(.system(size: 32, weight: .heavy))
                .foregroundStyle(CircleLocationArtwork.ink)
                .fixedSize()
                .visualEffect { content, geometry in
                    let scale = min(1, Self.maxWidth / max(1, geometry.size.width))
                    return content.scaleEffect(x: scale, y: 1, anchor: .leading)
                }
                .frame(maxWidth: Self.maxWidth, alignment: .leading)
                .fixedSize()
            if let handle {
                Text(verbatim: "@\(handle)")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(CircleLocationArtwork.ink.opacity(0.82))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.bottom, handle == nil ? -4 : -2)
    }

    var size: CGSize {
        let renderer = ImageRenderer(content: self)
        renderer.proposedSize = ProposedViewSize(width: Self.maxWidth, height: nil)
        renderer.scale = 2
        var size = CGSize.zero
        renderer.render { measured, _ in size = measured }
        return size
    }
}
