import CoreGraphics
import Observation
import UIKit
import AXiS

@Observable
class Mapper {
    typealias Layouts = [LayoutCatalogMapping: [Int]]

    var canvasSize: CGSize = .zero
    var zoomScale: CGFloat = 1.0

    var layouts: Layouts = [:]

    let popoverWidth: CGFloat = 240.0
    let popoverHeight: CGFloat = (16.0 * 2) + 22.0 + 8.0 + (70.0 * 2) + 8.0
    let popoverDistance: CGFloat = 8.0
    let popoverEdgePadding: CGFloat = 16.0

    var popoverData: PopoverData?
    var popoverPosition: CGPoint?
    var scrollToPosition: CGPoint?
    var zoomToPosition: CGPoint?

    var highlightData: HighlightData?
    var highlightTarget: ComiketCircle?

    func removeAllLayouts() {
        layouts.removeAll()
    }

    @MainActor
    func highlightCircle(
        spaceSize: Int
    ) async -> Bool {
        guard let circle = highlightTarget else { return false }
        let blockID = circle.blockID
        let spaceNumber = circle.spaceNumber
        let spaceNumberSuffix = circle.spaceNumberSuffix

        guard let (layout, webCatalogIDs) = self.layouts.first(
            where: { (layout: LayoutCatalogMapping, _) in
                layout.blockID == blockID && layout.spaceNumber == spaceNumber
            }
        ) else {
            return false
        }

        let xMin: CGFloat = CGFloat(layout.positionX)
        let yMin: CGFloat = CGFloat(layout.positionY)
        let scaledSpaceSize = CGFloat(spaceSize)

        let count = webCatalogIDs.count
        guard count > 0 else { return false }

        var circleIndex = max(0, min(spaceNumberSuffix, count - 1))

        if layout.layoutType == .aOnBottom || layout.layoutType == .aOnRight {
            circleIndex = max(0, min(count - 1 - circleIndex, count - 1))
        }

        let countCGFloat = CGFloat(count)
        let indexCGFloat = CGFloat(circleIndex)

        let highlightRect: CGRect
        switch layout.layoutType {
        case .aOnLeft, .aOnRight, .unknown:
            let rectWidth = scaledSpaceSize / countCGFloat
            highlightRect = CGRect(
                x: xMin + indexCGFloat * rectWidth,
                y: yMin,
                width: rectWidth,
                height: scaledSpaceSize
            )
        case .aOnTop, .aOnBottom:
            let rectHeight = scaledSpaceSize / countCGFloat
            highlightRect = CGRect(
                x: xMin,
                y: yMin + indexCGFloat * rectHeight,
                width: scaledSpaceSize,
                height: rectHeight
            )
        }

        let scrollPosition = CGPoint(
            x: highlightRect.midX,
            y: highlightRect.midY
        )

        self.popoverData = nil
        self.scrollToPosition = scrollPosition
        self.highlightData = HighlightData(
            sourceRect: highlightRect, shouldBlink: true
        )

        return true
    }
}
