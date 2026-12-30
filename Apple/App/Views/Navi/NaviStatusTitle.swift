import SwiftUI

struct NaviStatusTitle: View {

    @Environment(Navigator.self) var navigator

    var body: some View {
        if navigator.isFinished {
            Text("Navi.Finished.Title")
        } else if navigator.isTrapped {
            Text("Route.Trapped.Title")
        } else if let instruction = navigator.currentInstruction {
            Text(instruction)
        } else {
            Text("Navi.Planning")
        }
    }
}
