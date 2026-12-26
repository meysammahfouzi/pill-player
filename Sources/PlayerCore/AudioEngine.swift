import AVFoundation

public final class AudioEngine: PlaybackEngine {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let timePitch = AVAudioUnitTimePitch()
    private let file: AVAudioFile
    private var startFrame: AVAudioFramePosition = 0
    private var lastFrame: AVAudioFramePosition = 0
    /// Bumped on every stop so that stale completion callbacks are ignored.
    private var generation = 0
    private var observer: NSObjectProtocol?

    public private(set) var isPlaying = false
    public var onEnd: (() -> Void)?
    public var rate: Float = 1 { didSet { timePitch.rate = rate } }
    public var volume: Float = 1 { didSet { engine.mainMixerNode.outputVolume = volume } }

    public init(url: URL) throws {
        file = try AVAudioFile(forReading: url)
        guard file.length > 0 else { throw PlayerError.empty }
        engine.attach(node)
        engine.attach(timePitch)
        engine.connect(node, to: timePitch, format: file.processingFormat)
        engine.connect(timePitch, to: engine.mainMixerNode, format: file.processingFormat)
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in self?.outputChanged() }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        generation += 1
        node.stop()
        engine.stop()
    }

    private var sampleRate: Double { file.processingFormat.sampleRate }
    public var duration: TimeInterval { Double(file.length) / sampleRate }

    public var position: TimeInterval { Double(currentFrame()) / sampleRate }

    private func currentFrame() -> AVAudioFramePosition {
        guard isPlaying else { return startFrame }
        if let renderTime = node.lastRenderTime, let time = node.playerTime(forNodeTime: renderTime) {
            lastFrame = min(max(startFrame + time.sampleTime, 0), file.length)
        }
        return lastFrame
    }

    public func play() throws {
        guard !isPlaying else { return }
        if !engine.isRunning { try engine.start() }
        if startFrame >= file.length { startFrame = 0 }
        lastFrame = startFrame
        generation += 1
        let scheduled = generation
        node.scheduleSegment(file, startingFrame: startFrame,
                             frameCount: AVAudioFrameCount(file.length - startFrame), at: nil,
                             completionCallbackType: .dataPlayedBack) { [weak self] _ in
            DispatchQueue.main.async { self?.finished(scheduled) }
        }
        node.play()
        isPlaying = true
    }

    public func pause() {
        guard isPlaying else { return }
        stop(at: currentFrame())
    }

    public func seek(to time: TimeInterval) {
        let wasPlaying = isPlaying
        let frame = AVAudioFramePosition(min(max(time, 0), duration) * sampleRate)
        // Seeking to the very end while playing must end the track, not restart it.
        stop(at: min(frame, wasPlaying ? file.length - 1 : file.length))
        if wasPlaying { try? play() }
    }

    private func stop(at frame: AVAudioFramePosition) {
        generation += 1
        node.stop()
        startFrame = frame
        isPlaying = false
    }

    private func finished(_ scheduled: Int) {
        // A stopped engine means the output device changed, not that the track ended.
        guard scheduled == generation, engine.isRunning else { return }
        stop(at: file.length)
        onEnd?()
    }

    private func outputChanged() {
        guard isPlaying else { return }
        stop(at: lastFrame)
        try? play()
    }
}
