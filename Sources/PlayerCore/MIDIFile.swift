import Foundation

/// A minimal Standard MIDI File reader: enough to find events and their byte offsets.
struct MIDIFile {
    struct Event {
        let tick: Int
        /// Channel status (0x80...0xEF) or 0xFF for a meta event.
        let status: UInt8
        /// Offset of the first data byte in the file.
        let offset: Int
        let meta: UInt8
    }

    let division: Int
    let events: [Event]

    init(data: Data) throws {
        let bytes = [UInt8](data)
        var i = 0

        func byte() throws -> UInt8 {
            guard i < bytes.count else { throw PlayerError.badMIDI }
            defer { i += 1 }
            return bytes[i]
        }
        func number(_ count: Int) throws -> Int {
            var value = 0
            for _ in 0..<count { value = value << 8 | Int(try byte()) }
            return value
        }
        func variable() throws -> Int {
            var value = 0
            for _ in 0..<4 {
                let b = try byte()
                value = value << 7 | Int(b & 0x7F)
                if b & 0x80 == 0 { return value }
            }
            throw PlayerError.badMIDI
        }

        guard bytes.count >= 14, Array(bytes[0..<4]) == Array("MThd".utf8) else { throw PlayerError.badMIDI }
        i = 4
        let headerLength = try number(4)
        _ = try number(2)
        _ = try number(2)
        division = try number(2)
        i = 8 + headerLength

        var found: [Event] = []
        while i + 8 <= bytes.count {
            let isTrack = Array(bytes[i..<i + 4]) == Array("MTrk".utf8)
            i += 4
            let length = try number(4)
            let end = i + length
            guard end <= bytes.count else { throw PlayerError.badMIDI }
            if !isTrack { i = end; continue }

            var tick = 0
            var running: UInt8 = 0
            while i < end {
                tick += try variable()
                var status = try byte()
                if status < 0x80 {
                    guard running != 0 else { throw PlayerError.badMIDI }
                    status = running
                    i -= 1
                }
                if status == 0xFF {
                    let type = try byte()
                    let size = try variable()
                    found.append(Event(tick: tick, status: status, offset: i, meta: type))
                    i += size
                } else if status == 0xF0 || status == 0xF7 {
                    let size = try variable()
                    i += size
                } else if status < 0xF0 {
                    running = status
                    let size = (status & 0xF0 == 0xC0 || status & 0xF0 == 0xD0) ? 1 : 2
                    found.append(Event(tick: tick, status: status, offset: i, meta: 0))
                    i += size
                } else {
                    throw PlayerError.badMIDI
                }
                guard i <= end else { throw PlayerError.badMIDI }
            }
        }
        events = found
    }
}
