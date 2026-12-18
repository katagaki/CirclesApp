import SwiftUI

struct LoginMapBackground: View {
    private static let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
    // Each pair of booth numbers shares a row in a two-column island.
    private static let highlights: [(color: Color, booths: [Int])] = [
        (IconDrawing.pink, [4, 13]), (IconDrawing.orange, [5, 7, 8, 9]),
        (IconDrawing.orange, [6, 10]), (IconDrawing.purple, [11]),
        (IconDrawing.green, [3, 12]), (IconDrawing.blue, []),
        (IconDrawing.blue, [9, 10, 11]), (IconDrawing.cyan, [13]),
        (IconDrawing.pink, [14, 15]), (IconDrawing.green, [7])
    ]

    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.rotate(by: .degrees(-13))
            let columns = Int(ceil((size.width + size.height) / 88))
            let rows = Int(ceil((size.height + size.width * 0.23) / 204))
            for column in -columns...columns {
                for row in -rows...rows {
                    var block = context
                    block.translateBy(x: CGFloat(column * 44), y: CGFloat(row * 102))
                    drawBlock(in: &block, column: column, row: row)
                }
            }
        }
        .mask {
            LinearGradient(colors: [.black, .black, .black.opacity(0.2), .black.opacity(0.08)],
                           startPoint: .top, endPoint: .bottom)
        }
        .accessibilityHidden(true)
    }

    private func drawBlock(in context: inout GraphicsContext, column: Int, row: Int) {
        let count = Self.letters.count
        let letter = Self.letters[(count / 2 - column % count + count) % count]
        let label = Text(verbatim: String(letter))
            .font(.system(size: 14, weight: .heavy, design: .rounded))
            .foregroundStyle(IconDrawing.green.opacity(0.5))
        context.draw(label, at: .zero)

        let island = CGRect(x: -10, y: 11, width: 20, height: 80)
        let outline = Path(roundedRect: island, cornerRadius: 2)
        context.fill(outline, with: .color(.primary.opacity(0.035)))
        let islandCount = Self.highlights.count
        let index = (column + row * 3 + 7) % islandCount
        let highlight = Self.highlights[(index + islandCount) % islandCount]
        for booth in highlight.booths {
            let rect = CGRect(x: booth.isMultiple(of: 2) ? -10 : 0, y: 11 + booth / 2 * 10, width: 10, height: 10)
            context.fill(Path(rect), with: .color(highlight.color.opacity(0.55)))
        }

        var grid = outline
        grid.move(to: CGPoint(x: 0, y: island.minY))
        grid.addLine(to: CGPoint(x: 0, y: island.maxY))
        for line in 1..<8 {
            let y = island.minY + CGFloat(line * 10)
            grid.move(to: CGPoint(x: island.minX, y: y))
            grid.addLine(to: CGPoint(x: island.maxX, y: y))
        }
        context.stroke(grid, with: .color(.primary.opacity(0.24)), lineWidth: 0.85)
    }
}
