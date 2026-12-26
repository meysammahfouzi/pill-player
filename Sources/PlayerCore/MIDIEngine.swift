import AVFoundation
import AudioToolbox

public final class MIDIEngine: PlaybackEngine {
    private static let soundBank =
        "/System/Library/Components/CoreAudio.component/Contents/Resources/gs_instruments.dls"

    private let engine = AVAudioEngine()
    private let synth: AVAudioUnitMIDIInstrument
    private let sequencer: AVAudioSequencer
    private var startPrograms: [UInt8] = Array(repeating: 0, count: 16)
    private var timer: Timer?
    private var programs: [UInt8: [UInt8]] = [:]
    private var lastPosition: TimeInterval = 0
    private var observer: NSObjectProtocol?

    public private(set) var duration: TimeInterval = 0
    public private(set) var isPlaying = false
    public var onEnd: (() -> Void)?
    public var rate: Float = 1 { didSet { sequencer.rate = rate } }
    public var volume: Float = 1 { didSet { engine.mainMixerNode.outputVolume = volume } }

    /// `program == nil` plays the instruments written in the file.
    public init(url: URL, program: UInt8?) throws {
        var data = try MIDIRewriter.repairPrograms(in: Data(contentsOf: url))
        var programs = try MIDIRewriter.programs(in: data)
        if let program {
            data = try MIDIRewriter.overridePrograms(in: data, with: program)
            for channel in UInt8(0)..<16 where channel != MIDIRewriter.drumChannel {
                programs[channel] = [program]
            }
        }

        synth = try Self.makeSynth(in: engine)

        sequencer = AVAudioSequencer(audioEngine: engine)
        try sequencer.load(from: data, options: [])
        for track in sequencer.tracks { track.destinationAudioUnit = synth }
        duration = sequencer.tracks.map { $0.lengthInSeconds }.max() ?? 0
        guard duration > 0 else { throw PlayerError.empty }

        engine.prepare()
        try engine.start()
        self.programs = programs
        preload(programs)
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in self?.outputChanged() }
    }

    /// Apple's General MIDI synth with the system sound bank, connected to `engine`.
    static func makeSynth(in engine: AVAudioEngine) throws -> AVAudioUnitMIDIInstrument {
        let synth = AVAudioUnitMIDIInstrument(audioComponentDescription: AudioComponentDescription(
            componentType: kAudioUnitType_MusicDevice,
            componentSubType: kAudioUnitSubType_MIDISynth,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0, componentFlagsMask: 0))
        engine.attach(synth)
        engine.connect(synth, to: engine.mainMixerNode, format: nil)
        var bank = URL(fileURLWithPath: soundBank) as CFURL
        let status = withUnsafePointer(to: &bank) { pointer in
            AudioUnitSetProperty(
                synth.audioUnit, AudioUnitPropertyID(kMusicDeviceProperty_SoundBankURL),
                kAudioUnitScope_Global, 0, pointer, UInt32(MemoryLayout<CFURL>.size))
        }
        guard status == noErr else { throw PlayerError.noSoundBank }
        return synth
    }

    static func setPreload(_ on: Bool, on synth: AVAudioUnitMIDIInstrument) {
        var value: UInt32 = on ? 1 : 0
        AudioUnitSetProperty(
            synth.audioUnit, AudioUnitPropertyID(kAUMIDISynthProperty_EnablePreload),
            kAudioUnitScope_Global, 0, &value, UInt32(MemoryLayout<UInt32>.size))
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        timer?.invalidate()
        sequencer.stop()
        engine.stop()
    }

    /// The synth only sounds instruments that were loaded while preload was on.
    private func preload(_ programs: [UInt8: [UInt8]]) {
        Self.setPreload(true, on: synth)
        for channel in UInt8(0)..<16 {
            let wanted = programs[channel] ?? [0]
            for program in wanted { synth.sendProgramChange(program, onChannel: channel) }
            startPrograms[Int(channel)] = wanted.first ?? 0
        }
        Self.setPreload(false, on: synth)
        selectStartPrograms()
    }

    private func selectStartPrograms() {
        for channel in UInt8(0)..<16 {
            synth.sendProgramChange(startPrograms[Int(channel)], onChannel: channel)
        }
    }

    public var position: TimeInterval { min(max(sequencer.currentPositionInSeconds, 0), duration) }

    public func play() throws {
        guard !isPlaying else { return }
        if !engine.isRunning { try engine.start() }
        if sequencer.currentPositionInSeconds >= duration { seek(to: 0) }
        sequencer.prepareToPlay()
        try sequencer.start()
        isPlaying = true
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.checkEnd() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func pause() {
        timer?.invalidate()
        sequencer.stop()
        silence()
        isPlaying = false
    }

    public func seek(to time: TimeInterval) {
        silence()
        if time <= 0 { selectStartPrograms() }
        sequencer.currentPositionInSeconds = min(max(time, 0), duration)
    }

    private func silence() {
        for channel in UInt8(0)..<16 {
            synth.sendController(64, withValue: 0, onChannel: channel)
            synth.sendController(123, withValue: 0, onChannel: channel)
        }
    }

    private func checkEnd() {
        // A stopped engine is handled by outputChanged().
        guard engine.isRunning else { return }
        lastPosition = position
        guard sequencer.currentPositionInSeconds >= duration else { return }
        pause()
        onEnd?()
    }

    /// A new output device can reset the synth, so load the instruments again.
    private func outputChanged() {
        let wasPlaying = isPlaying
        let resume = wasPlaying ? lastPosition : position
        pause()
        do { try engine.start() } catch { return }
        preload(programs)
        sequencer.currentPositionInSeconds = resume
        if wasPlaying { try? play() }
    }
}
