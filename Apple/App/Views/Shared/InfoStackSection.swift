import Foundation
import SwiftUI

struct InfoStackSection: View {
    let title: String
    let contents: String
    let canTranslate: Bool
    var showContextMenu: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4.0) {
            Group {
                Text(LocalizedStringKey(title))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)

                if showContextMenu {
                    TranslatableText(contents, canTranslate: canTranslate)
                        .font(.subheadline)
                } else {
                    Text(contents)
                        .font(.subheadline)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
