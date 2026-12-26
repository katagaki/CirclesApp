import SwiftUI

enum ToolbarButtonLabelImageType {
    case system(String)
    case asset(String)
}

struct ToolbarButtonLabel: View {
    let text: LocalizedStringKey
    let image: ToolbarButtonLabelImageType

    init(_ text: LocalizedStringKey, image: ToolbarButtonLabelImageType) {
        self.text = text
        self.image = image
    }

    var body: some View {
        switch image {
        case .system(let imageName):
            Label(text, systemImage: imageName)
        case .asset(let imageName):
            Label(text, image: imageName)
        }
    }
}
