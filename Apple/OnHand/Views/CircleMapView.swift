import SwiftUI

struct CircleMapView: View {

    @Environment(OnHandStore.self) var store

    let circleID: Int?
    let guide: OnHandGuide?

    @State var image: UIImage?
    @State var zoom: Double = 0.5
    @State var pan: CGSize = .zero
    @State var panWhenDragStarted: CGSize = .zero
    @State var isPanning: Bool = false
    @State var isDragging: Bool = false

    init(circleID: Int) {
        self.circleID = circleID
        self.guide = nil
    }

    init(guide: OnHandGuide) {
        self.circleID = nil
        self.guide = guide
    }

    var activeGuide: OnHandGuide? {
        guard guide != nil else { return nil }
        return store.payload.guide ?? guide
    }

    var favorite: OnHandFavorite? {
        guard let circleID else { return nil }
        return store.payload.favorites.first { $0.id == circleID }
    }

    var targetMapKey: String? {
        activeGuide?.mapKey ?? favorite?.mapKey
    }

    var targetHallName: String {
        activeGuide?.hallName ?? favorite?.hallName ?? ""
    }

    var targetRect: OnHandRect? {
        if let activeGuide {
            if !activeGuide.isCorporate,
               let favRect = store.payload.favorites.first(where: { $0.id == activeGuide.circleID })?.mapRect {
                return favRect
            }
            return activeGuide.stopRect
        }
        return favorite?.mapRect
    }

    var stepPath: [OnHandPoint] {
        activeGuide?.stepPath ?? []
    }

    var neighbours: [OnHandFavorite] {
        guard let mapKey = targetMapKey else { return [] }
        let excludedID = activeGuide?.isCorporate == true ? nil : (activeGuide?.circleID ?? circleID)
        return store.payload.favorites.filter {
            $0.mapKey == mapKey && $0.mapRect != nil && $0.id != excludedID
        }
    }

    var body: some View {
        Group {
            if let image, let rect = targetRect {
                map(image: image, rect: rect)
            } else {
                ContentUnavailableView(
                    "OnHand.Map.Unavailable",
                    systemImage: "map",
                    description: Text("OnHand.Map.Unavailable.Description")
                )
            }
        }
        .navigationTitle(targetHallName)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(store.assetsVersion)-\(targetMapKey ?? "")") {
            await load()
        }
    }

    func map(image: UIImage, rect: OnHandRect) -> some View {
        canvas(image: image, rect: rect)
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                scrim(startPoint: .top, endPoint: .bottom)
                    .frame(height: 44.0)
            }
            .overlay(alignment: .bottom) {
                scrim(startPoint: .bottom, endPoint: .top)
                    .frame(height: 28.0)
            }
    }

    func scrim(startPoint: UnitPoint, endPoint: UnitPoint) -> some View {
        LinearGradient(
            colors: [Color.black.opacity(0.6), Color.black.opacity(0.0)],
            startPoint: startPoint,
            endPoint: endPoint
        )
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }

    func canvas(image: UIImage, rect: OnHandRect) -> some View {
        GeometryReader { proxy in
            let layout = MapLayout(
                imageSize: image.size,
                viewport: proxy.size,
                target: rect,
                zoom: zoom
            )
            let offset = isPanning ? layout.clamped(pan) : layout.centeringOffset

            ZStack(alignment: .topLeading) {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: layout.content.width, height: layout.content.height)

                ForEach(neighbours) { neighbour in
                    if let neighbourRect = neighbour.mapRect {
                        marker(
                            color: OnHandColor(value: neighbour.colorValue).background,
                            isVisited: neighbour.isVisited,
                            in: neighbourRect,
                            layout: layout
                        )
                    }
                }

                if stepPath.count > 1 {
                    routeOverlay(points: stepPath, layout: layout)
                }

                marker(color: .red, isVisited: false, in: rect, layout: layout)

                if max(rect.width * layout.content.width, rect.height * layout.content.height) < 22.0 {
                    Circle()
                        .stroke(Color.red, lineWidth: 2.0)
                        .frame(width: 22.0, height: 22.0)
                        .offset(
                            x: rect.midX * layout.content.width - 11.0,
                            y: rect.midY * layout.content.height - 11.0
                        )
                }
            }
            .frame(width: layout.content.width, height: layout.content.height, alignment: .topLeading)
            .offset(x: offset.width, y: offset.height)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .clipped()
            .contentShape(.rect)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if !isDragging {
                            isDragging = true
                            isPanning = true
                            panWhenDragStarted = offset
                        }
                        pan = CGSize(
                            width: panWhenDragStarted.width + value.translation.width,
                            height: panWhenDragStarted.height + value.translation.height
                        )
                    }
                    .onEnded { _ in
                        isDragging = false
                        pan = layout.clamped(pan)
                    }
            )
        }
        .focusable()
        .digitalCrownRotation(
            $zoom,
            from: 0.0,
            through: 1.0,
            by: 0.05,
            sensitivity: .low,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onChange(of: zoom) {
            isPanning = false
        }
    }

    func routeOverlay(points: [OnHandPoint], layout: MapLayout) -> some View {
        Path { path in
            for (index, point) in points.enumerated() {
                let cgPoint = CGPoint(
                    x: point.x * layout.content.width,
                    y: point.y * layout.content.height
                )
                if index == 0 {
                    path.move(to: cgPoint)
                } else {
                    path.addLine(to: cgPoint)
                }
            }
        }
        .stroke(
            Color.accentColor,
            style: StrokeStyle(lineWidth: 3.0, lineCap: .round, lineJoin: .round)
        )
        .frame(width: layout.content.width, height: layout.content.height, alignment: .topLeading)
    }

    func marker(color: Color, isVisited: Bool, in rect: OnHandRect, layout: MapLayout) -> some View {
        Rectangle()
            .fill(color.opacity(isVisited ? 0.3 : 0.75))
            .frame(
                width: max(3.0, rect.width * layout.content.width),
                height: max(3.0, rect.height * layout.content.height)
            )
            .offset(x: rect.originX * layout.content.width, y: rect.originY * layout.content.height)
    }

    func load() async {
        guard let mapKey = targetMapKey else { return }
        let url = OnHandAssets.mapURL(forKey: mapKey)
        image = await Task.detached(priority: .userInitiated) {
            OnHandAssets.image(at: url)
        }.value
    }
}

struct MapLayout {

    let content: CGSize
    let viewport: CGSize
    let target: OnHandRect

    init(imageSize: CGSize, viewport: CGSize, target: OnHandRect, zoom: Double) {
        self.viewport = viewport
        self.target = target

        guard viewport.width > 0.0, viewport.height > 0.0,
              imageSize.width > 0.0, imageSize.height > 0.0 else {
            content = .zero
            return
        }

        let fitScale = min(viewport.width / imageSize.width, viewport.height / imageSize.height)
        let readableScale = max(fitScale, 32.0 / max(1.0, target.width * imageSize.width))
        let scale = fitScale * pow(readableScale / fitScale, max(0.0, min(1.0, zoom)))

        content = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
    }

    var centeringOffset: CGSize {
        clamped(CGSize(
            width: viewport.width / 2.0 - target.midX * content.width,
            height: viewport.height / 2.0 - target.midY * content.height
        ))
    }

    func clamped(_ offset: CGSize) -> CGSize {
        CGSize(
            width: clamp(offset.width, span: content.width, within: viewport.width),
            height: clamp(offset.height, span: content.height, within: viewport.height)
        )
    }

    private func clamp(_ value: CGFloat, span: CGFloat, within available: CGFloat) -> CGFloat {
        guard span > available else { return (available - span) / 2.0 }
        return min(0.0, max(available - span, value))
    }
}
