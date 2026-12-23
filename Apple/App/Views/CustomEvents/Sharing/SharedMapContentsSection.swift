import SwiftUI

struct SharedMapContentsSection: View {

    let package: SharedMapPackage

    var body: some View {
        Section(package.name) {
            ForEach(package.maps) { map in
                SharedMapRow(
                    map: map,
                    dayLabel: package.days.first { $0.id == map.dayID }?.label ?? "",
                    thumbnail: package.thumbnails[map.id]
                )
            }
            if !package.circles.isEmpty {
                LabeledContent("CustomEvents.Shared.Circles") {
                    Text(package.circles.count, format: .number)
                }
            }
        }
    }
}
