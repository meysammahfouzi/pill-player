import AVFoundation
import AudioToolbox

extension Waveform {
    /// Plays the file silently, faster than real time, and measures what the synth produces.
    public static func midiPeaks(data original: Data, program: UInt8?, buckets: Int) throws -> [Float] {
        let source = try MIDIRewriter.repairPrograms(in: original)
        let data = try program.map { try MIDIRewriter.overridePrograms(in: source, with: $0) } ?? source
        var programs = try MIDIRewriter.programs(in: data)
        if let program {
            for channel in UInt8(0)..<16 where channel != MIDIRewriter.drumChannel {
                programs[channel] = [program]
            }
        }
        let (messages, duration) = try timedMessages(data: data)
        let sampleRate = 22050.0
        let total = Int(duration * sampleRate)
        var result = [Float](repeating: 0, count: buckets)
        guard total > 0 else { return result }

        let engine = AVAudioEngine()
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 512)
        let synth = try MIDIEngine.makeSynth(in: engine)
        engine.prepare()
        try engine.start()
        defer { engine.stop() }

        func send(_ status: UInt8, _ first: UInt8, _ second: UInt8, at offset: Int = 0) {
            MusicDeviceMIDIEvent(synth.audioUnit, UInt32(status), UInt32(first), UInt32(second), UInt32(offset))
        }
        MIDIEngine.setPreload(true, on: synth)
        for channel in UInt8(0)..<16 {
            for program in programs[channel] ?? [0] { send(0xC0 | channel, program, 0) }
        }
        MIDIEngine.setPreload(false, on: synth)
        for channel in UInt8(0)..<16 { send(0xC0 | channel, programs[channel]?.first ?? 0, 0) }

        guard let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 512)
        else { return result }
        var energy = [Double](repeating: 0, count: buckets)
        var samples = [Int](repeating: 0, count: buckets)
        var frame = 0
        var next = 0
        while frame < total {
            try Task.checkCancellation()
            let wanted = min(512, total - frame)
            while next < messages.count {
                let message = messages[next]
                let at = Int(message.time * sampleRate)
                guard at < frame + wanted else { break }
                send(message.status, message.first, message.second, at: max(at - frame, 0))
                next += 1
            }
            let status = try engine.renderOffline(AVAudioFrameCount(wanted), to: buffer)
            let count = Int(buffer.frameLength)
            guard status == .success, count > 0, let channels = buffer.floatChannelData else { break }
            for i in 0..<count {
                let bucket = min((frame + i) * buckets / total, buckets - 1)
                let left = Double(channels[0][i]), right = Double(channels[1][i])
                energy[bucket] += (left * left + right * right) / 2
                samples[bucket] += 1
            }
            frame += count
        }
        // Average loudness shows more of the phrasing than the loudest moment does.
        for i in 0..<buckets where samples[i] > 0 {
            result[i] = Float((energy[i] / Double(samples[i])).squareRoot())
        }
        // The synth is quiet, so scale the loudest bar to full height.
        let top = result.max() ?? 0
        return top > 0 ? result.map { $0 / top } : result
    }

    /// Note, controller, program and pitch messages with their time in seconds,
    /// plus the time of the file's last event.
    static func timedMessages(data: Data) throws
        -> (messages: [(time: Double, status: UInt8, first: UInt8, second: UInt8)], duration: Double) {
        let bytes = [UInt8](data)
        let midi = try MIDIFile(data: data)
        // Events at the same tick keep their order in the file.
        let events = midi.events.enumerated()
            .sorted { ($0.element.tick, $0.offset) < ($1.element.tick, $1.offset) }
            .map(\.element)
        let ticksPerQuarter = Double(max(midi.division, 1))
        var secondsPerTick = 0.5 / ticksPerQuarter
        var lastTick = 0
        var time = 0.0
        var messages: [(time: Double, status: UInt8, first: UInt8, second: UInt8)] = []
        for event in events {
            time += Double(event.tick - lastTick) * secondsPerTick
            lastTick = event.tick
            if event.status == 0xFF {
                if event.meta == 0x51, event.offset + 2 < bytes.count {
                    let micros = Int(bytes[event.offset]) << 16 | Int(bytes[event.offset + 1]) << 8
                        | Int(bytes[event.offset + 2])
                    secondsPerTick = Double(micros) / 1_000_000 / ticksPerQuarter
                }
                continue
            }
            let single = event.status & 0xF0 == 0xC0 || event.status & 0xF0 == 0xD0
            guard event.offset + (single ? 0 : 1) < bytes.count else { continue }
            messages.append((time, event.status, bytes[event.offset], single ? 0 : bytes[event.offset + 1]))
        }
        return (messages, time)
    }
}
