import SwiftUI
import AXiS

struct CorporateDetailToolbar: ToolbarContent {

    @Environment(\.openURL) var openURL

    let links: [CorporateLink]

    var urls: [URL] {
        links.compactMap(\.linkURL)
    }

    var body: some ToolbarContent {
        ToolbarSpacer(.flexible, placement: .bottomBar)
        if urls.count == 1, let url = urls.first {
            ToolbarItem(placement: .bottomBar) {
                Button {
                    openURL(url)
                } label: {
                    ToolbarButtonLabel("Shared.Links", image: .system("link"))
                }
            }
        } else if urls.count > 1 {
            ToolbarItem(placement: .bottomBar) {
                Menu {
                    ForEach(urls, id: \.self) { url in
                        Button(url.absoluteString) {
                            openURL(url)
                        }
                    }
                } label: {
                    ToolbarButtonLabel("Shared.Links", image: .system("link"))
                }
            }
        }
    }
}
