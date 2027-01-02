import SwiftUI

struct GuidePictureInPictureMap: View {

    @Environment(Navigator.self) var navigator

    let mapImage: UIImage?
    let topInset: CGFloat

    let zoomRange: ClosedRange<CGFloat> = 0.22...0.8

    var body: some View {
        GeometryReader { reader in
            if let mapImage {
                let camera = camera(in: CGSize(
                    width: reader.size.width, height: reader.size.height - topInset
                ))
                ZStack(alignment: .topLeading) {
                    MapLayer(image: mapImage)
                    MapRouteLayer(spaceSize: Int(navigator.activePlanningSpaceSize))
                }
                .scaleEffect(camera.zoom, anchor: .topLeading)
                .offset(
                    x: reader.size.width / 2.0 - camera.center.x * camera.zoom,
                    y: (reader.size.height + topInset) / 2.0 - camera.center.y * camera.zoom
                )
            }
        }
        .clipped()
    }

    /// Frames the whole step, or where the visitor stands when the step is too long to fit.
    func camera(in size: CGSize) -> (center: CGPoint, zoom: CGFloat) {
        let location = navigator.currentLocation ?? .zero
        guard !navigator.isFinished, let path = navigator.currentStep?.path, !path.isEmpty else {
            return (location, zoomRange.upperBound)
        }
        let bounds = path.reduce(CGRect(origin: path[0], size: .zero)) {
            $0.union(CGRect(origin: $1, size: .zero))
        }
        let margin = navigator.activePlanningSpaceSize * 1.5
        let fitting = min(
            size.width / (bounds.width + margin * 2.0),
            size.height / (bounds.height + margin * 2.0)
        )
        if fitting < zoomRange.lowerBound {
            return (location, zoomRange.lowerBound)
        }
        return (CGPoint(x: bounds.midX, y: bounds.midY), min(fitting, zoomRange.upperBound))
    }
}
