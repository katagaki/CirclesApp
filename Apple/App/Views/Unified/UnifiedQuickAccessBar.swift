import SwiftUI

struct UnifiedQuickAccessBar: View {

    @Environment(Authenticator.self) var authenticator
    @Environment(Unifier.self) var unifier
    @Environment(UserSelections.self) var selections

    var body: some View {
        Button {
            if authenticator.isUsingWithoutAccount {
                if unifier.current == .circles || unifier.current == nil {
                    unifier.current = .favorites
                }
                unifier.expand()
            } else {
                unifier.requestSearch()
            }
        } label: {
            HStack(spacing: 8.0) {
                if authenticator.isUsingWithoutAccount {
                    Image(systemName: "star.fill")
                        .font(.body)
                    Text("ViewTitle.Favorites")
                        .lineLimit(1)
                } else {
                    Image(systemName: "magnifyingglass")
                        .font(.body)
                    Text(selections.isCorporate ? "Corporate.Search.Prompt" : "Circles.Search.Prompt")
                        .lineLimit(1)
                }
                Spacer(minLength: 0.0)
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14.0)
            .frame(maxWidth: .infinity, minHeight: 48.0)
            .quickAccessBackground(in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(authenticator.isUsingWithoutAccount ? .isButton : .isSearchField)
        .padding(.horizontal, 20.0)
        .padding(.top, 20.0)
        .padding(.bottom, 20.0)
    }
}

fileprivate extension View {
    @ViewBuilder
    func quickAccessBackground(in shape: some Shape) -> some View {
        if #available(iOS 27.0, *) {
            self.glassEffect(.regular.interactive(), in: shape)
        } else {
            self.background(Color(uiColor: .tertiarySystemFill), in: shape)
        }
    }
}
