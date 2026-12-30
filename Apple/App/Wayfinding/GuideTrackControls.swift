import AVFoundation
import MediaPlayer

/// Moves through the route with the next and previous track buttons on headphones,
/// the Lock Screen and Control Center, unless the visitor is playing something else.
@MainActor
final class GuideTrackControls {

    var onNext: () -> Void = {}
    var onPrevious: () -> Void = {}

    private let session = AVAudioSession.sharedInstance()
    private let commands = MPRemoteCommandCenter.shared()
    private var silence: AVAudioPlayer?
    private var targets: [(command: MPRemoteCommand, target: Any)] = []
    private var info: [String: Any] = [:]
    private var interruptions: Task<Void, Never>?

    func start() {
        guard interruptions == nil else { return }
        activate(yielding: session.isOtherAudioPlaying)
        interruptions = Task { [weak self] in
            let types = NotificationCenter.default
                .notifications(named: AVAudioSession.interruptionNotification)
                .compactMap { $0.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt }
            for await type in types {
                guard let self, !Task.isCancelled else { return }
                let hasBegun = type == AVAudioSession.InterruptionType.began.rawValue
                activate(yielding: hasBegun || session.isOtherAudioPlaying)
            }
        }
    }

    func stop() {
        interruptions?.cancel()
        interruptions = nil
        release()
        info = [:]
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    func update(title: String, subtitle: String?, canGoNext: Bool, canGoBack: Bool) {
        commands.nextTrackCommand.isEnabled = canGoNext
        commands.previousTrackCommand.isEnabled = canGoBack
        info = [
            MPMediaItemPropertyTitle: title,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0
        ]
        info[MPMediaItemPropertyArtist] = subtitle
        if silence != nil { MPNowPlayingInfoCenter.default().nowPlayingInfo = info }
    }

    /// Picture in Picture needs an active playback session either way.
    private func activate(yielding: Bool) {
        if yielding { release() }
        try? session.setCategory(.playback, options: yielding ? .mixWithOthers : [])
        try? session.setActive(true)
        if !yielding { claim() }
    }

    private func claim() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        guard silence == nil else {
            silence?.play()
            return
        }
        // Track buttons only reach the app that is playing audio.
        silence = try? AVAudioPlayer(data: Self.silentAudio)
        silence?.numberOfLoops = -1
        silence?.play()
        targets = [
            (commands.nextTrackCommand, commands.nextTrackCommand.addTarget { @Sendable [weak self] _ in
                Task { @MainActor in self?.onNext() }
                return .success
            }),
            (commands.previousTrackCommand, commands.previousTrackCommand.addTarget { @Sendable [weak self] _ in
                Task { @MainActor in self?.onPrevious() }
                return .success
            })
        ]
    }

    private func release() {
        silence?.stop()
        silence = nil
        targets.forEach { $0.command.removeTarget($0.target) }
        targets = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private static let silentAudio: Data = {
        let sampleRate: UInt32 = 8000
        let byteCount = sampleRate * 2
        var data = Data("RIFF".utf8)
        func append(_ value: some FixedWidthInteger) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        append(36 + byteCount)
        data.append(Data("WAVEfmt ".utf8))
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(1))
        append(sampleRate)
        append(sampleRate * 2)
        append(UInt16(2))
        append(UInt16(16))
        data.append(Data("data".utf8))
        append(byteCount)
        data.append(Data(count: Int(byteCount)))
        return data
    }()
}
