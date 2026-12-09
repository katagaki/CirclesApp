import UIKit

enum FeedbackLink {

    @MainActor
    static var url: URL {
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

    private static func deviceModelIdentifier() -> String {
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
