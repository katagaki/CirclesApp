import Foundation

struct PopoverData: Identifiable, Equatable {
    var layout: LayoutCatalogMapping
    var idSet: WebCatalogIDSet
    var reversed: Bool = false
    var sourceRect: CGRect = .null

    var id: String {
        "ID_\(idSet.id),L_\(layout.viewID())"
    }
    var ids: [Int] {
        idSet.ids
    }

    var sourceWidth: CGFloat { sourceRect.width }
    var sourceHeight: CGFloat { sourceRect.height }
    var sourceMidX: CGFloat { sourceRect.midX }
    var sourceMidY: CGFloat { sourceRect.midY }

    static func == (lhs: PopoverData, rhs: PopoverData) -> Bool {
        lhs.id == rhs.id
    }
}

struct WebCatalogIDSet: Identifiable, Equatable {
    var ids: [Int]

    var id: String {
        ids.description
    }
}
