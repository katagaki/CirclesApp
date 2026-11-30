import SwiftUI

extension HallMinimap {

    static func horizontalSpan(of shape: [CGPoint], at positionY: CGFloat) -> ClosedRange<CGFloat>? {
        var crossings: [CGFloat] = []
        for index in shape.indices {
            let start = shape[index]
            let end = shape[(index + 1) % shape.count]
            guard min(start.y, end.y) <= positionY, positionY <= max(start.y, end.y),
                  start.y != end.y else { continue }
            let ratio = (positionY - start.y) / (end.y - start.y)
            crossings.append(start.x + (end.x - start.x) * ratio)
        }
        guard let minimumX = crossings.min(), let maximumX = crossings.max(),
              minimumX < maximumX else { return nil }
        return minimumX...maximumX
    }

    // Keeps the caption inside angled halls, where the bounding box is wider than the hall itself.
    static func labelFrame(of shape: [CGPoint]) -> CGRect {
        let bounds = bounds(of: shape)
        guard !isRectangular(shape) else { return bounds }
        var widest: ClosedRange<CGFloat>?
        var widestY = bounds.midY
        for step in stride(from: 0.35, through: 0.8, by: 0.05) {
            let positionY = bounds.minY + bounds.height * step
            guard let span = horizontalSpan(of: shape, at: positionY) else { continue }
            if span.upperBound - span.lowerBound > (widest.map { $0.upperBound - $0.lowerBound } ?? 0.0) {
                widest = span
                widestY = positionY
            }
        }
        guard let widest else { return bounds }
        let height = bounds.height * 0.5
        return CGRect(x: widest.lowerBound, y: widestY - height / 2.0,
                      width: widest.upperBound - widest.lowerBound, height: height)
    }

    func drawLabel(
        _ text: Text,
        in frame: CGRect,
        color: Color,
        context: GraphicsContext,
        scale: CGFloat
    ) {
        func resolve(_ fontSize: CGFloat) -> GraphicsContext.ResolvedText {
            context.resolve(
                text
                    .font(.system(size: fontSize / scale, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
            )
        }
        var resolved = resolve(Self.labelFontSize)
        let size = resolved.measure(in: CGSize(width: CGFloat.infinity, height: CGFloat.infinity))
        let maximumWidth = frame.width * 0.85
        let maximumHeight = frame.height * 0.8
        let factor = min(maximumWidth / size.width, maximumHeight / size.height, 1.0)
        if factor < 1.0 {
            resolved = resolve(Self.labelFontSize * factor)
        }
        context.draw(resolved, at: CGPoint(x: frame.midX, y: frame.midY))
    }
}
