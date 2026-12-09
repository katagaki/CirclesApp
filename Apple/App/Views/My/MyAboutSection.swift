import SwiftUI
import UIKit

private let sourceCodeURL = "https://github.com/katagaki/CirclesApp"

struct MyAboutSection: View {

    var body: some View {
        Section {
            Link(destination: feedbackURL) {
                Text("More.SendFeedback")
            }
            .tint(.primary)
            Link(destination: URL(string: sourceCodeURL)!) {
                HStack {
                    Text("More.GitHub")
                    Spacer()
                    Text(verbatim: "katagaki/CirclesApp")
                        .foregroundStyle(.secondary)
                }
            }
            .tint(.primary)
            NavigationLink(value: MyComiketPath.attributions) {
                Text("More.Attributions")
            }
        } footer: {
            Text("More.Disclaimer")
        }
    }

    var feedbackURL: URL {
        let device = UIDevice.current
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        var components = URLComponents(string: "https://support.ktgk.app/")!
        components.queryItems = [
            URLQueryItem(name: "app", value: "circles"),
            URLQueryItem(name: "platform", value: device.userInterfaceIdiom == .pad ? "ipad" : "iphone"),
            URLQueryItem(name: "version", value: version),
            URLQueryItem(name: "os", value: "\(device.systemName) \(device.systemVersion)"),
            URLQueryItem(name: "device", value: deviceModelIdentifier())
        ]
        return components.url!
    }

    func deviceModelIdentifier() -> String {
        if let simulatorModel = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulatorModel
        }
        var systemInfo = utsname()
        uname(&systemInfo)
        return withUnsafeBytes(of: &systemInfo.machine) { buffer in
            String(decoding: buffer.prefix(while: { $0 != 0 }), as: UTF8.self)
        }
    }
}
