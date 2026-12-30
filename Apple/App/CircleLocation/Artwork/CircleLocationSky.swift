import SwiftUI

struct CircleLocationSky: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.32, green: 0.45, blue: 0.93),
                Color(red: 0.56, green: 0.75, blue: 1),
                Color(red: 0.74, green: 0.89, blue: 1)
            ],
            startPoint: .top, endPoint: .bottom
        )
    }
}
