import CoreGraphics
import SwiftUI
import UIKit

struct MapImportDraftPage: Identifiable {
    let id = UUID()
    let pageNumber: Int
    let cgImage: CGImage
    let thumbnail: UIImage
    var detection: DetectionResult
    var isIncluded: Bool
    var dayNumber: Int
    var hallName: String
    var supportsSubspaces: Bool
}

struct MapImportPageRow: View {

    @Binding var page: MapImportDraftPage
    let showsIncludeToggle: Bool

    var body: some View {
        Section {
            HStack(spacing: 12.0) {
                Image(uiImage: page.thumbnail)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 64.0, height: 64.0)
                    .background(Color.white)
                    .clipShape(.rect(cornerRadius: 8.0, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8.0, style: .continuous)
                            .stroke(Color.primary.opacity(0.12), lineWidth: 1.0)
                    }

                VStack(alignment: .leading, spacing: 4.0) {
                    Text("CustomEvents.Import.Page.\(page.pageNumber)")
                        .font(.headline)
                    if page.detection.cells.isEmpty {
                        Text("CustomEvents.Import.NoSpacesDetected")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("CustomEvents.Import.SpacesDetected.\(page.detection.cells.count)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0.0)
                if showsIncludeToggle {
                    Toggle("", isOn: $page.isIncluded)
                        .labelsHidden()
                }
            }

            if page.isIncluded {
                MapImportEditButton(page: $page)

                Stepper(value: $page.dayNumber, in: 1...14) {
                    HStack {
                        Text("CustomEvents.Import.Day")
                        Spacer()
                        Text("Shared.\(page.dayNumber)th.Day")
                            .foregroundStyle(.secondary)
                    }
                }

                LabeledContent("CustomEvents.Import.Hall") {
                    TextField("CustomEvents.Import.HallPlaceholder", text: $page.hallName)
                        .multilineTextAlignment(.trailing)
                }

                Toggle("CustomEvents.Import.Subspaces", isOn: $page.supportsSubspaces)
            }
        }
    }
}
