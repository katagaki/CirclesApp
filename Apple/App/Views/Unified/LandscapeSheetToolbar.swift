import SwiftUI

struct LandscapeSheetToolbar: ToolbarContent {
    @Environment(Unifier.self) private var unifier

    var body: some ToolbarContent {
        if unifier.isLandscapeSheet {
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                LandscapeClock()
            }
            .sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) {
                MapSheetToggle()
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }
}
