import SwiftUI

struct MyToolbar: ToolbarContent {
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.verticalSizeClass) var verticalSizeClass

    @Binding var eventTitle: String?
    @Binding var eventCoverImage: UIImage?
    @Binding var isShowingEventCoverImage: Bool

    var body: some ToolbarContent {
        if eventCoverImage != nil, !(horizontalSizeClass == .regular && verticalSizeClass == .regular) {
            ToolbarItem(placement: .primaryAction) {
                Button(eventTitle ?? String(localized: "ViewTitle.My"), systemImage: "photo") {
                    withAnimation(.smooth.speed(2.0)) {
                        isShowingEventCoverImage.toggle()
                    }
                }
            }
        }
    }
}
