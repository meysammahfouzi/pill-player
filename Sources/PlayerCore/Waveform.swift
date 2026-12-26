import AVFoundation

public enum Waveform {
    public static func peaks(samples: [Float], buckets: Int) -> [Float] {
        guard !samples.isEmpty else { return Array(repeating: 0, count: buckets) }
        return (0..<buckets).map { i in
            let low = i * samples.count / buckets
            let high = max(low + 1, (i + 1) * samples.count / buckets)
            return min(samples[low..<high].reduce(0) { max($0, abs($1)) }, 1)
        }
    }

    public static func load(url: URL, buckets: Int, program: UInt8? = nil) async throws -> [Float] {
        if FileKind(url: url) == .midi {
            return try midiPeaks(data: Data(contentsOf: url), program: program, buckets: buckets)
        }
        let file = try AVAudioFile(forReading: url)
        let total = Int(file.length)
        var result = [Float](repeating: 0, count: buckets)
        guard total > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 65536)
        else { return result }
        var frame = 0
        while frame < total {
            try file.read(into: buffer)
            let count = Int(buffer.frameLength)
            guard count > 0, let channels = buffer.floatChannelData else { break }
            for i in 0..<count {
                let bucket = min((frame + i) * buckets / total, buckets - 1)
                result[bucket] = max(result[bucket], min(abs(channels[0][i]), 1))
            }
            frame += count
        }
        return result
    }
}
