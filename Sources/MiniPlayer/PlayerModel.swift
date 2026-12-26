import AppKit
import PlayerCore
import UniformTypeIdentifiers

/// Changes ten times a second, so it is separate from the model: redrawing the
/// whole player that often empties an open menu.
@MainActor
final class PlaybackProgress: ObservableObject {
    @Published var value = 0.0
}

@MainActor
final class PlayerModel: ObservableObject {
    @Published var title = "No file"
    @Published var error: String?
    @Published var isPlaying = false
    @Published var isMIDI = false
    let progress = PlaybackProgress()
    @Published var peaks: [Float] = []
    @Published var speed: Float = 1
    @Published var program: UInt8?
    @Published var repeatMode = RepeatMode.off
    @Published var volume: Float = UserDefaults.standard.object(forKey: "volume") as? Float ?? 0.7 {
        didSet {
            engine?.volume = volume
            UserDefaults.standard.set(volume, forKey: "volume")
        }
    }

    private var playlist: Playlist?
    private var engine: PlaybackEngine?
    private var timer: Timer?
    private var peaksTask: Task<Void, Never>?

    init() {
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func open(_ urls: [URL]) {
        var list = Playlist(opened: urls)
        list.repeatMode = repeatMode
        guard let url = list.current else { return }
        playlist = list
        load(url)
    }

    func chooseFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.mp3, .wav, .midi]
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK { open(panel.urls) }
    }

    func togglePlay() {
        guard let engine else {
            if playlist == nil { chooseFiles() }
            return
        }
        if engine.isPlaying { engine.pause() } else { start() }
        refresh()
    }

    func next() {
        if let url = playlist?.next() { load(url) }
    }

    func previous() {
        let current = playlist?.current
        guard let url = playlist?.previous(position: engine?.position ?? 0) else { return }
        if url == current, let engine {
            engine.seek(to: 0)
            refresh()
        } else {
            load(url)
        }
    }

    func cycleRepeat() {
        repeatMode = repeatMode.next
        playlist?.repeatMode = repeatMode
    }

    /// 0.5 → 1 → 1.5 → 2 → 0.5
    func cycleSpeed() {
        speed = speed >= 2 ? 0.5 : speed + 0.5
        engine?.rate = speed
    }

    func setProgram(_ value: UInt8?) {
        program = value
        guard isMIDI, let url = playlist?.current else { return }
        load(url, autoplay: engine?.isPlaying ?? false, position: engine?.position ?? 0)
    }

    func seek(fraction: Double) {
        guard let engine else { return }
        engine.seek(to: min(max(fraction, 0), 1) * engine.duration)
        refresh()
    }

    private func load(_ url: URL, autoplay: Bool = true, position: TimeInterval = 0) {
        engine?.onEnd = nil
        engine?.pause()
        engine = nil
        error = nil
        peaksTask?.cancel()
        peaks = []
        title = url.lastPathComponent
        isMIDI = FileKind(url: url) == .midi
        do {
            let new: PlaybackEngine = isMIDI
                ? try MIDIEngine(url: url, program: program)
                : try AudioEngine(url: url)
            new.rate = speed
            new.volume = volume
            new.onEnd = { [weak self] in MainActor.assumeIsolated { self?.trackEnded() } }
            if position > 0 { new.seek(to: position) }
            engine = new
            if autoplay { start() }
            loadPeaks(url)
        } catch {
            self.error = error is PlayerError
                ? error.localizedDescription : "Can't read this file (damaged?)."
        }
        refresh()
    }

    private func start() {
        do { try engine?.play() } catch { self.error = error.localizedDescription }
    }

    private func trackEnded() {
        if let url = playlist?.trackEnded() { load(url) } else { refresh() }
    }

    private func loadPeaks(_ url: URL) {
        let program = program
        peaksTask = Task {
            let work = Task.detached {
                try await Waveform.load(url: url, buckets: 40, program: program)
            }
            let result = try? await withTaskCancellationHandler {
                try await work.value
            } onCancel: {
                work.cancel()
            }
            if !Task.isCancelled { peaks = result ?? [] }
        }
    }

    private func refresh() {
        let playing = engine?.isPlaying ?? false
        if playing != isPlaying { isPlaying = playing }
        let value = engine.map { $0.duration > 0 ? $0.position / $0.duration : 0 } ?? 0
        if value != progress.value { progress.value = value }
    }
}
