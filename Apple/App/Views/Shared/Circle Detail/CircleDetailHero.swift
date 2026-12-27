import SwiftUI
import AXiS

struct CircleDetailHero: View {

    @Binding var circle: ComiketCircle
    @Binding var favoriteMemo: String

    let namespace: Namespace.ID

    var body: some View {
        HStack(alignment: .top, spacing: 12.0) {
            CircleDetailCut(circle: circle, namespace: namespace)
                .id(circle.id)

            VStack(alignment: .leading, spacing: 8.0) {
                HStack(spacing: 5.0) {
                    CircleBlockPill("Shared.\(circle.day)th.Day", size: .large)
                    if let circleSpaceName = circle.spaceName() {
                        CircleBlockPill(LocalizedStringKey(circleSpaceName), size: .large)
                    }
                }

                if !favoriteMemo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    InfoStackSection(
                        title: "Shared.Memo.Favorites",
                        contents: favoriteMemo,
                        canTranslate: false,
                        showContextMenu: false
                    )
                }

                if circle.supplementaryDescription.trimmingCharacters(in: .whitespacesAndNewlines).count > 0 {
                    InfoStackSection(
                        title: "Shared.Description",
                        contents: circle.supplementaryDescription,
                        canTranslate: true
                    )
                } else {
                    InfoStackSection(
                        title: "Shared.Description",
                        contents: String(localized: "Circles.NoDescription"),
                        canTranslate: false
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 8.0)
    }
}
