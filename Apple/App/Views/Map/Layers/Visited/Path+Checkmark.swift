import SwiftUI

extension Path {
    init(checkmarkIn rect: CGRect, maximumSide: CGFloat = .infinity) {
        self.init()
        let side = min(rect.width, rect.height, maximumSide)
        let originX = rect.midX - side / 2
        let originY = rect.midY - side / 2
        move(to: CGPoint(x: originX + side * 0.20, y: originY + side * 0.50))
        addLine(to: CGPoint(x: originX + side * 0.45, y: originY + side * 0.80))
        addLine(to: CGPoint(x: originX + side * 0.80, y: originY + side * 0.20))
    }
}
