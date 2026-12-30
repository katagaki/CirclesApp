import CoreGraphics
import Observation
import UIKit
import AXiS

@Observable
class Mapper {
    typealias Layouts = [LayoutCatalogMapping: [Int]]

    var canvasSize: CGSize = .zero
    var zoomScale: CGFloat = 1.0
    @ObservationIgnored weak var scrollView: UIScrollView?

    @MainActor var viewport: MapViewport? {
        guard let scrollView else { return nil }
        return MapViewport(
            visible: scrollView.bounds.inset(by: scrollView.adjustedContentInset),
            canvas: canvasSize,
            zoom: scrollView.zoomScale
        )
    }

    var layouts: Layouts = [:]
    var customSpaceSize: CGSize?
    var customSpaceSizes: [String: CGSize] = [:]

    func rect(for layout: LayoutCatalogMapping, defaultSpaceSize: Int) -> CGRect {
        let size = customSpaceSizes["\(layout.blockID)-\(layout.spaceNumber)"]
            ?? customSpaceSize
            ?? CGSize(width: CGFloat(defaultSpaceSize), height: CGFloat(defaultSpaceSize))
        return CGRect(
            x: CGFloat(layout.positionX),
            y: CGFloat(layout.positionY),
            width: size.width,
            height: size.height
        )
    }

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
        customSpaceSizes.removeAll()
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

        let cellRect = rect(for: layout, defaultSpaceSize: spaceSize)
        let xMin: CGFloat = cellRect.minX
        let yMin: CGFloat = cellRect.minY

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
            let rectWidth = cellRect.width / countCGFloat
            highlightRect = CGRect(
                x: xMin + indexCGFloat * rectWidth,
                y: yMin,
                width: rectWidth,
                height: cellRect.height
            )
        case .aOnTop, .aOnBottom:
            let rectHeight = cellRect.height / countCGFloat
            highlightRect = CGRect(
                x: xMin,
                y: yMin + indexCGFloat * rectHeight,
                width: cellRect.width,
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
