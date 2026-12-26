import AVFoundation
import PlayerCore

func kindTests() {
    let kind = { (name: String) in FileKind(url: URL(fileURLWithPath: "/tmp/" + name)) }
    check(kind("a.MP3") == .audio && kind("a.wav") == .audio, "audio extensions")
    check(kind("a.Mid") == .midi && kind("a.midi") == .midi, "midi extensions")
    check(kind("a.flac") == nil && kind("a") == nil, "unsupported")
}

func playlistTests() {
    let folder = makeFolder(["b10.wav", "b2.mp3", "a.mid", "x.txt"])
    let file = { folder.appendingPathComponent($0) }
    let name = { (url: URL?) in url?.lastPathComponent ?? "nil" }

    var list = Playlist(opened: [file("b2.mp3")])
    check(list.files.map(\.lastPathComponent) == ["a.mid", "b2.mp3", "b10.wav"], "Finder order")
    check(name(list.current) == "b2.mp3", "opened file is current")
    check(name(list.previous(position: 3.1)) == "b2.mp3", "restart after 3 s")
    check(name(list.previous(position: 2)) == "a.mid", "go back")

    let two = Playlist(opened: [file("b10.wav"), file("a.mid")])
    check(two.files.count == 2, "several files are the whole list")

    var end = Playlist(opened: [file("b10.wav")])
    check(end.trackEnded() == nil, "repeat off stops")
    end.repeatMode = .one
    check(name(end.trackEnded()) == "b10.wav", "repeat one")
    end.repeatMode = .all
    check(name(end.trackEnded()) == "a.mid", "repeat all wraps")

    var missing = Playlist(opened: [file("a.mid")])
    try! FileManager.default.removeItem(at: file("b2.mp3"))
    check(name(missing.next()) == "b10.wav", "skips a deleted file")
}

func audioTests() {
    let url = makeFolder([]).appendingPathComponent("tone.wav")
    do {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 88200)!
        buffer.frameLength = 88200
        do {
            let writer = try AVAudioFile(forWriting: url, settings: format.settings)
            try writer.write(from: buffer)
        }
        let engine = try AudioEngine(url: url)
        check(abs(engine.duration - 2) < 0.05, "duration")
        engine.seek(to: 99)
        check(abs(engine.position - 2) < 0.05, "seek past end")
        engine.seek(to: -1)
        check(engine.position == 0, "seek before start")
    } catch {
        check(false, "audio engine: \(error)")
    }
    let empty = makeFolder(["empty.wav"]).appendingPathComponent("empty.wav")
    check((try? AudioEngine(url: empty)) == nil, "empty file throws")
}

func smf(_ track: [UInt8]) -> Data {
    let header: [UInt8] = Array("MThd".utf8) + [0, 0, 0, 6, 0, 0, 0, 1, 0, 96]
    let full = track + [0, 0xFF, 0x2F, 0]
    return Data(header + Array("MTrk".utf8) + [0, 0, 0, UInt8(full.count)] + full)
}

func midiTests() {
    let replaced = { try? MIDIRewriter.overridePrograms(in: smf($0), with: 40) }
    check(replaced([0, 0xC0, 1]) == smf([0, 0xC0, 40]), "replaces program change")
    check(replaced([0, 0xC9, 1]) == smf([0, 0xC9, 1]), "leaves drums")
    check(replaced([0, 0xC0, 1, 5, 2]) == smf([0, 0xC0, 40, 5, 40]), "running status")
    check(replaced([0, 0xF0, 2, 1, 0xF7, 0, 0xFF, 1, 1, 65, 0, 0xC1, 3])
          == smf([0, 0xF0, 2, 1, 0xF7, 0, 0xFF, 1, 1, 65, 0, 0xC1, 40]), "skips SysEx and meta")
    check(replaced([]) != nil, "empty track is valid")
    check((try? MIDIRewriter.repairPrograms(in: smf([0, 0xC0, 0xE9, 0, 0xC1, 40]))) == smf([0, 0xC0, 0, 0, 0xC1, 40]),
          "invalid instrument becomes piano")
    let cut = smf([0, 0xC0, 1]).dropLast(3)
    check((try? MIDIRewriter.overridePrograms(in: Data(cut), with: 40)) == nil, "truncated throws")
}

func waveformTests() {
    check(Waveform.peaks(samples: [0, 0.5, -1, 0.25], buckets: 2) == [0.5, 1], "peaks")
    check(Waveform.peaks(samples: [0.5], buckets: 4).count == 4, "few samples")
    check(Waveform.peaks(samples: [], buckets: 3) == [0, 0, 0], "no samples")

    // One half-second piano note, then silence until 5.5 s.
    let note = smf([0, 0x90, 60, 100, 96, 0x80, 60, 0, 0x87, 0x40, 0xFF, 1, 0])
    do {
        let peaks = try Waveform.midiPeaks(data: note, program: nil, buckets: 11)
        check(peaks[0] == 1, "rendered note is loudest at the start: \(peaks)")
        check(peaks[10] < 0.1, "silent at the end: \(peaks)")
    } catch {
        check(false, "midi render: \(error)")
    }
}

let suites: [(String, () -> Void)] = [
    ("Kind", kindTests), ("Playlist", playlistTests), ("Audio", audioTests),
    ("MIDI", midiTests), ("Waveform", waveformTests),
]
let filter = CommandLine.arguments.dropFirst().first
for (name, run) in suites where filter == nil || filter == name { run() }
print(failures == 0 ? "All tests passed" : "\(failures) failure(s)")
exit(failures == 0 ? 0 : 1)
