import CoreGraphics
import Testing
@testable import CiRCLES

struct MapViewportTests {
    @Test
    func higherResolutionPickerKeepsScaleAndCenter() throws {
        let source = try #require(MapViewport(
            visible: CGRect(x: 300, y: 600, width: 400, height: 300),
            canvas: CGSize(width: 800, height: 1_200),
            zoom: 1.5
        ))
        let canvas = CGSize(width: 1_600, height: 2_400)
        let zoom = source.scaledWidth / canvas.width
        #expect(zoom == 0.75)
        let size = CGSize(width: 400, height: 800)
        let offset = source.offset(in: size, canvas: canvas, zoom: zoom)
        #expect(offset == CGPoint(x: 300, y: 350))
        #expect(canvas.width * zoom / source.canvasWidth == 1.5)
    }

    @Test
    func enlargedPickerStaysWithinBoundsAndCentersNarrowMaps() throws {
        let canvas = CGSize(width: 400, height: 1_200)
        let source = try #require(MapViewport(
            visible: CGRect(x: 0, y: 900, width: 400, height: 300),
            canvas: canvas,
            zoom: 1
        ))
        let size = CGSize(width: 800, height: 700)
        #expect(source.offset(in: size, canvas: canvas, zoom: 1) == CGPoint(x: -200, y: 500))
        #expect(MapViewport(visible: .zero, canvas: canvas, zoom: 1) == nil)
    }
}
