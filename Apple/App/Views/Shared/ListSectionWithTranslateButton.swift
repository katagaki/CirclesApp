import Foundation
import SwiftUI

struct ListSectionWithTranslateButton: View {
    var title: String
    var text: String
    var showContextMenu: Bool = true

    var body: some View {
        Section {
            if showContextMenu {
                TranslatableText(text)
            } else {
                Text(text)
                    .textSelection(.enabled)
            }
        } header: {
            Text(LocalizedStringKey(title))
        }
    }
}
