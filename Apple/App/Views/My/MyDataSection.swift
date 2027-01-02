import SwiftUI

struct MyDataSection: View {

    var body: some View {
        Section {
            NavigationLink(value: MyComiketPath.eventData) {
                MySettingsIconLabel(
                    title: "ViewTitle.More.DBAdmin", image: Image(systemName: "externaldrive.fill"), color: .red
                )
            }
            NavigationLink(value: MyComiketPath.backup) {
                MySettingsIconLabel(title: "More.Backup", image: Image(systemName: "icloud.fill"), color: .cyan)
            }
        }
    }
}
