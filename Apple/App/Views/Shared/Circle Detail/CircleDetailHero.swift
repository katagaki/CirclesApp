import SwiftUI
import AXiS

struct CircleDetailHero: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(Favorites.self) var favorites

    @Binding var circle: ComiketCircle
    @Binding var favoriteMemo: String

    @State var currentCutType: CircleCutType = .catalog
    @State var displayedCutType: CircleCutType = .catalog
    @State var hasShownWebCutOnce: Bool = false
    @State private var cutLabelID: UUID?

    @AppStorage(wrappedValue: false, "Customization.ShowWebCut") var showWebCut: Bool

    let namespace: Namespace.ID

    var body: some View {
        HStack(alignment: .top, spacing: 12.0) {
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
            .overlay {
                CircleDetailVisitToggle(circle: circle, canSwitchCuts: !authenticator.isUsingWithoutAccount)
                    .accessibilityActions {
                        if !authenticator.isUsingWithoutAccount {
                            Button(currentCutType == .catalog ? "Circles.Image.Web" : "Circles.Image.Catalog", action: toggleCutType)
                        }
                    }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 30).onEnded { value in
                    let offset = value.translation
                    guard abs(offset.width) > 1.5 * abs(offset.height) else { return }
                    toggleCutType()
                },
                isEnabled: !authenticator.isUsingWithoutAccount
            )
            .overlay(alignment: .bottom) {
                if cutLabelID != nil {
                    Text(displayedCutType == .catalog ? "Circles.Image.Catalog" : "Circles.Image.Web")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .shadow(color: .black, radius: 1)
                        .shadow(color: .black.opacity(0.8), radius: 3, y: 1)
                        .padding(.bottom, 8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
            }
            .task(id: cutLabelID) {
                guard cutLabelID != nil else { return }
                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }
                withAnimation(.easeOut(duration: 0.2)) { cutLabelID = nil }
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
            cutLabelID = nil
        }
    }

    func toggleCutType() {
        cutLabelID = UUID()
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
