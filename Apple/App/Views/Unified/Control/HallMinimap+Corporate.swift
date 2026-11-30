import SwiftUI

extension HallMinimap {

    func corporateButton(scale: CGFloat) -> some View {
        let frame = Self.corporateFrame
        let contentFrame = Self.contentFrame
        return Button {
            onSelectCorporate()
        } label: {
            Color.clear
                .contentShape(.rect)
        }
        .buttonStyle(HallButtonStyle { isPressed in
            isCorporatePressed = isPressed
        })
        .frame(width: frame.width * scale, height: frame.height * scale)
        .position(x: (frame.midX - contentFrame.minX) * scale,
                  y: (frame.midY - contentFrame.minY) * scale)
        .accessibilityLabel(Text("Shared.Building.Corporate"))
        .accessibilityAddTraits(isCorporateSelected ? [.isSelected] : [])
    }

    func drawCorporate(in context: GraphicsContext, scale: CGFloat) {
        let path = Path(Self.corporateFrame)
        context.fill(
            path,
            with: .color(Self.corporateColor.opacity(isCorporateAvailable ? 1.0 : Self.disabledOpacity))
        )
        if isCorporatePressed {
            context.fill(path, with: .color(.black.opacity(0.25)))
        }
        if isCorporateSelected {
            context.stroke(path, with: .color(.white), lineWidth: 1.5 / scale)
        }
        drawLabel(
            Text("Shared.Building.Corporate"),
            in: Self.corporateFrame,
            color: isCorporateAvailable ? .white : .white.opacity(Self.disabledOpacity),
            context: context,
            scale: scale
        )
    }
}
