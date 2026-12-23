import UniformTypeIdentifiers

extension UTType {
    nonisolated static let circlesMap = UTType(exportedAs: "com.tsubuzaki.circles.map", conformingTo: .data)
}

extension URL {
    nonisolated var isSharedMap: Bool {
        pathExtension.lowercased() == "circlesmap"
    }
}
