import SwiftUI

struct MyAccountlessSection: View {

    var body: some View {
        Section {
            HStack(spacing: 14.0) {
                MyProfilePhoto()
                    .frame(width: 60.0, height: 60.0)
                Text("My.Accountless.Title")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .lineLimit(1)
            }
            .padding(.vertical, 2.0)
            .alignmentGuide(.listRowSeparatorLeading) { dimensions in
                dimensions[.leading]
            }
            MyAccountSwitchButton()
        }
    }
}
