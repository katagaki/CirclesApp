import SwiftUI

struct GuideMapCanvas: View {

    @Environment(OnHandStore.self) var store
    @Environment(\.isLuminanceReduced) var isLuminanceReduced

    let guide: OnHandGuide

    @State var image: UIImage?
    @State var zoom: Double = 0.65
    @State var pan: CGSize = .zero
    @State var panWhenDragStarted: CGSize = .zero
    @State var isPanning: Bool = false
    @State var isDragging: Bool = false

    var targetRect: OnHandRect? {
        if !guide.isCorporate,
           let favRect = store.payload.favorites.first(where: { $0.id == guide.circleID })?.mapRect {
            return favRect
        }
        return guide.stopRect
    }

    var focusRect: OnHandRect {
        if !guide.isArriving, guide.stepPath.count >= 2 {
            let mid = guide.stepPath[guide.stepPath.count / 2]
            let size = targetRect?.width ?? 0.05
            return OnHandRect(
                originX: mid.x - size / 2.0,
                originY: mid.y - size / 2.0,
                width: size,
                height: size
            )
        }
        if let targetRect {
            return targetRect
        }
        if let current = guide.currentPoint ?? guide.stepPath.first {
            return OnHandRect(originX: current.x - 0.025, originY: current.y - 0.025, width: 0.05, height: 0.05)
        }
        return OnHandRect(originX: 0.45, originY: 0.45, width: 0.1, height: 0.1)
    }

    var neighbours: [OnHandFavorite] {
        let excludedID = guide.isCorporate ? nil : guide.circleID
        return store.payload.favorites.filter {
            $0.mapKey == guide.mapKey && $0.mapRect != nil && $0.id != excludedID
        }
    }

    var currentLocation: OnHandPoint? {
        guide.currentPoint ?? guide.stepPath.first
    }

    var body: some View {
        Group {
            if let image {
                canvas(image: image)
                    .opacity(isLuminanceReduced ? 0.35 : 1.0)
            } else {
                Rectangle()
                    .fill(OnHandColor(value: guide.colorValue).background.gradient)
                    .opacity(isLuminanceReduced ? 0.0 : 0.18)
            }
        }
        .ignoresSafeArea()
        .task(id: "\(store.assetsVersion)-\(guide.mapKey)") {
            await load()
        }
        .onChange(of: guide.stepIndex) {
            withAnimation(.smooth) {
                isPanning = false
            }
        }
        .onChange(of: guide.stopNumber) {
            withAnimation(.smooth) {
                isPanning = false
            }
        }
    }

    func canvas(image: UIImage) -> some View {
        GeometryReader { proxy in
            let layout = MapLayout(
                imageSize: image.size,
                viewport: proxy.size,
                target: focusRect,
                zoom: zoom
            )
            // Shift map center slightly downward so the top maneuver banner does not cover the focus point.
            let verticalBias: CGFloat = 14.0
            let defaultOffset = layout.clamped(CGSize(
                width: layout.centeringOffset.width,
                height: layout.centeringOffset.height + verticalBias
            ))
            let offset = isPanning ? layout.clamped(pan) : defaultOffset

            ZStack(alignment: .topLeading) {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: layout.content.width, height: layout.content.height)

                ForEach(neighbours) { neighbour in
                    if let rect = neighbour.mapRect {
                        Rectangle()
                            .fill(OnHandColor(value: neighbour.colorValue).background.opacity(neighbour.isVisited ? 0.25 : 0.65))
                            .frame(
                                width: max(3.0, rect.width * layout.content.width),
                                height: max(3.0, rect.height * layout.content.height)
                            )
                            .offset(
                                x: rect.originX * layout.content.width,
                                y: rect.originY * layout.content.height
                            )
                    }
                }

                let routePoints = guide.legPath.count > 1 ? guide.legPath : guide.stepPath
                ZStack(alignment: .topLeading) {
                    if routePoints.count > 1 {
                        polyline(routePoints, layout: layout)
                            .stroke(.white, style: StrokeStyle(lineWidth: 7.0, lineCap: .round, lineJoin: .round))
                            .shadow(color: .black.opacity(0.3), radius: 2.0)
                        polyline(routePoints, layout: layout)
                            .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
                    }

                    if guide.stepPath.count > 1 {
                        polyline(guide.stepPath, layout: layout)
                            .stroke(
                                .white.opacity(0.9),
                                style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round, dash: [2.0, 5.0])
                            )
                    }
                }
                .compositingGroup()
                .opacity(0.6)

                if let rect = targetRect {
                    let stopColor = OnHandColor(value: guide.colorValue).background
                    Rectangle()
                        .fill(stopColor.opacity(0.85))
                        .frame(
                            width: max(5.0, rect.width * layout.content.width),
                            height: max(5.0, rect.height * layout.content.height)
                        )
                        .offset(
                            x: rect.originX * layout.content.width,
                            y: rect.originY * layout.content.height
                        )

                    stopBadge(number: guide.stopNumber, color: stopColor)
                        .position(
                            x: rect.midX * layout.content.width,
                            y: rect.midY * layout.content.height
                        )
                }

                if let location = currentLocation {
                    locationPuck
                        .position(
                            x: location.x * layout.content.width,
                            y: location.y * layout.content.height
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

    func polyline(_ points: [OnHandPoint], layout: MapLayout) -> Path {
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
    }

    func stopBadge(number: Int, color: Color) -> some View {
        ZStack {
            Circle()
                .fill(.white)
                .frame(width: 20.0, height: 20.0)
                .shadow(color: .black.opacity(0.35), radius: 2.0, y: 1.0)
            Circle()
                .fill(color)
                .frame(width: 16.0, height: 16.0)
            if number > 0 {
                Text("\(number)")
                    .font(.system(size: 10.0, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
    }

    var locationPuck: some View {
        ZStack {
            Circle()
                .fill(Color.accentColor.opacity(0.25))
                .frame(width: 24.0, height: 24.0)
            Circle()
                .fill(.white)
                .frame(width: 14.0, height: 14.0)
                .shadow(color: .black.opacity(0.35), radius: 2.0, y: 1.0)
            Circle()
                .fill(Color.accentColor)
                .frame(width: 10.0, height: 10.0)
        }
    }

    func load() async {
        guard !guide.mapKey.isEmpty else {
            image = nil
            return
        }
        let url = OnHandAssets.mapURL(forKey: guide.mapKey)
        image = await Task.detached(priority: .userInitiated) {
            OnHandAssets.image(at: url)
        }.value
    }
}
