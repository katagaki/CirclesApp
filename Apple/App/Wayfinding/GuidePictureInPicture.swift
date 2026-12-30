import AVKit
import AXiS
import Observation
import SwiftUI

/// Floats the step being walked over other apps while a Guide route is up.
@MainActor
final class GuidePictureInPicture: NSObject {

    static let isEnabledKey = "Guide.ShowsPictureInPicture"

    static var isSupported: Bool {
        AVPictureInPictureController.isPictureInPictureSupported()
    }

    private struct Status: Equatable, Sendable {
        let route: PlannedRoute?
        let stepIndex: Int
        let closures: [RouteClosure]
        let isFinished: Bool
        let isTrapped: Bool
        let isPlanning: Bool

        var isOnStep: Bool { route != nil && !isFinished && !isTrapped }
        var isActive: Bool { route != nil || isTrapped || isPlanning }
    }

    private struct MapKey: Equatable {
        let hall: ComiketHall?
        let day: Int?
        let filename: String?
        let corporateArea: String?
    }

    let displayLayer = AVSampleBufferDisplayLayer()

    var colorScheme: ColorScheme = .light {
        didSet {
            if colorScheme != oldValue { render() }
        }
    }

    /// Each step lasts as long as one press of the system's skip buttons, so they step through
    /// the route and the progress bar follows along.
    private static let secondsPerStep = 10.0

    private let mapper = Mapper()
    private let trackControls = GuideTrackControls()
    private let timebase = try? CMTimebase(sourceClock: .hostTimeClock)
    private var navigator: Navigator?
    private var database: Database?
    private var controller: AVPictureInPictureController?
    private var mapImage: UIImage?
    private var mapKey: MapKey?

    func follow(_ navigator: Navigator, database: Database) async {
        self.navigator = navigator
        self.database = database
        defer { disarm() }
        let statuses = Observations {
            Status(
                route: navigator.route, stepIndex: navigator.stepIndex, closures: navigator.closures,
                isFinished: navigator.isFinished, isTrapped: navigator.isTrapped, isPlanning: navigator.isPlanning
            )
        }
        for await status in statuses {
            guard !Task.isCancelled else { return }
            let isFloating = controller?.isPictureInPictureActive ?? false
            guard status.isOnStep || (isFloating && status.isActive) else {
                disarm()
                continue
            }
            await loadMapImage()
            guard !Task.isCancelled else { return }
            render()
            arm()
            updateTrackControls()
        }
    }

    private func time(atStep index: Int) -> CMTime {
        CMTime(seconds: Double(index) * Self.secondsPerStep, preferredTimescale: 600)
    }

    func stop() {
        guard let controller, controller.isPictureInPictureActive else { return }
        controller.stopPictureInPicture()
    }

    private func arm() {
        guard controller == nil else { return }
        trackControls.onNext = { [weak self] in self?.step(forward: true) }
        trackControls.onPrevious = { [weak self] in self?.step(forward: false) }
        trackControls.start()
        displayLayer.controlTimebase = timebase
        // A stopped clock counts as paused, which keeps the controls over the map.
        try? timebase?.setRate(0.0001)
        let controller = AVPictureInPictureController(contentSource: .init(
            sampleBufferDisplayLayer: displayLayer, playbackDelegate: self
        ))
        controller.delegate = self
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        self.controller = controller
    }

    private func disarm() {
        guard let controller else { return }
        controller.canStartPictureInPictureAutomaticallyFromInline = false
        controller.stopPictureInPicture()
        self.controller = nil
        displayLayer.sampleBufferRenderer.flush(removingDisplayedImage: true, completionHandler: nil)
        trackControls.stop()
    }

    private func step(forward: Bool) {
        guard let navigator, let database else { return }
        if forward {
            navigator.skip()
        } else {
            navigator.previous(database: database)
        }
    }

    private func updateTrackControls() {
        guard let navigator else { return }
        let title = if navigator.isFinished {
            String(localized: "Navi.Finished.Title")
        } else if navigator.isTrapped {
            String(localized: "Route.Trapped.Title")
        } else {
            navigator.currentInstruction ?? String(localized: "Navi.Planning")
        }
        var progress: String?
        if !navigator.isFinished, let route = navigator.route, let step = navigator.currentStep {
            progress = String(localized: "Route.Stop.\(step.stopIndex + 1).\(route.stops.count)")
        }
        trackControls.update(
            title: title,
            subtitle: progress,
            canGoNext: navigator.route != nil && !navigator.isFinished,
            canGoBack: navigator.isFinished || navigator.stepIndex > 0
        )
    }

    private func loadMapImage() async {
        guard let navigator, let database, navigator.route != nil else { return }
        let key = MapKey(
            hall: navigator.activeHall, day: navigator.activeDay,
            filename: navigator.activeMapFilename, corporateArea: navigator.activeCorporateArea
        )
        guard key != mapKey || mapImage == nil else { return }
        let image: UIImage?
        if navigator.activeIsCorporate, let area = key.corporateArea {
            image = await database.corporateMapImageAsync(forArea: area)
        } else if let hall = key.hall, let day = key.day {
            image = await database.mapImageAsync(for: hall, on: day, usingHighDefinition: true)
        } else if let filename = key.filename {
            image = await database.mapImageAsync(named: filename)
        } else {
            image = nil
        }
        mapKey = key
        mapImage = image
        mapper.canvasSize = image?.size ?? .zero
    }

    private func styled(_ view: some View, navigator: Navigator) -> some View {
        view
            .environment(navigator)
            .environment(mapper)
            .environment(\.colorScheme, colorScheme)
            .accentColor(Color("AccentColor"))
    }

    private func render() {
        guard let navigator, navigator.isActive else { return }
        guard let sampleBuffer = GuidePictureInPictureFrame.make(
            of: styled(GuidePictureInPictureView(mapImage: mapImage), navigator: navigator),
            size: GuidePictureInPictureView.size,
            topBar: styled(GuidePictureInPictureDirections(), navigator: navigator),
            topBarHeight: GuidePictureInPictureDirections.height
        ) else { return }
        let renderer = displayLayer.sampleBufferRenderer
        if renderer.status == .failed || renderer.requiresFlushToResumeDecoding {
            renderer.flush()
        }
        renderer.enqueue(sampleBuffer)
        let position = navigator.isFinished ? navigator.route?.steps.count ?? 0 : navigator.stepIndex
        try? timebase?.setTime(time(atStep: position))
        controller?.invalidatePlaybackState()
    }
}

extension GuidePictureInPicture: @preconcurrency AVPictureInPictureControllerDelegate {

    func pictureInPictureController(
        _ controller: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(true)
    }

    func pictureInPictureControllerDidStopPictureInPicture(_ controller: AVPictureInPictureController) {
        if navigator?.isFinished == true || navigator?.route == nil {
            disarm()
        }
    }
}

extension GuidePictureInPicture: @preconcurrency AVPictureInPictureSampleBufferPlaybackDelegate {

    func pictureInPictureController(_ controller: AVPictureInPictureController, setPlaying playing: Bool) {
        controller.invalidatePlaybackState()
    }

    func pictureInPictureControllerTimeRangeForPlayback(_ controller: AVPictureInPictureController) -> CMTimeRange {
        let stepCount = navigator?.route?.steps.count ?? 1
        return CMTimeRange(start: .zero, duration: time(atStep: stepCount))
    }

    func pictureInPictureControllerIsPlaybackPaused(_ controller: AVPictureInPictureController) -> Bool {
        false
    }

    func pictureInPictureController(
        _ controller: AVPictureInPictureController,
        didTransitionToRenderSize newRenderSize: CMVideoDimensions
    ) {}

    func pictureInPictureController(
        _ controller: AVPictureInPictureController,
        skipByInterval skipInterval: CMTime,
        completion completionHandler: @escaping () -> Void
    ) {
        step(forward: skipInterval.seconds > 0.0)
        completionHandler()
    }
}
