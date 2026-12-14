import SwiftUI
import AXiS

struct CircleDetailHero: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(Favorites.self) var favorites

    @Binding var circle: ComiketCircle
    @Binding var extendedInformation: ComiketCircleExtendedInformation?
    @Binding var favoriteMemo: String

    @State var currentCutType: CircleCutType = .catalog
    @State var displayedCutType: CircleCutType = .catalog
    @State var hasShownWebCutOnce: Bool = false

    @AppStorage(wrappedValue: false, "Customization.ShowWebCut") var showWebCut: Bool

    let namespace: Namespace.ID

    var body: some View {
        HStack(alignment: .top, spacing: 12.0) {
            VStack(alignment: .leading, spacing: 2.0) {
                CircleCutImage(
                    circle,
                    in: namespace,
                    cutType: currentCutType,
                    forceReload: currentCutType == .web && !hasShownWebCutOnce,
                    showSpaceName: .constant(false),
                    showDay: .constant(false),
                    displayedCutType: $displayedCutType
                )
                .frame(width: 120.0, height: 172.0)
                .onTapGesture {
                    guard !authenticator.isUsingWithoutAccount else { return }
                    withAnimation(.smooth.speed(2.0)) {
                        toggleCutType()
                    }
                }
                .overlay(alignment: .topLeading) {
                    CircleDetailVisitToggle(circle: circle, size: 44.0)
                }
                if !authenticator.isUsingWithoutAccount {
                    Group {
                        switch displayedCutType {
                        case .catalog:
                            Text("Circles.Image.Catalog")
                        case .web:
                            Text("Circles.Image.Web")
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }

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
        .onAppear {
            currentCutType = showWebCut ? .web : .catalog
            hasShownWebCutOnce = showWebCut
        }
        .onChange(of: circle.id) {
            hasShownWebCutOnce = false
        }
    }

    func toggleCutType() {
        withAnimation(.smooth.speed(2.0)) {
            switch currentCutType {
            case .catalog:
                currentCutType = .web
                if !hasShownWebCutOnce {
                    hasShownWebCutOnce = true
                }
            case .web:
                currentCutType = .catalog
            }
        }
    }
}
