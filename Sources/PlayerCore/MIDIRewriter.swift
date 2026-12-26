import Foundation

public enum MIDIRewriter {
    static let drumChannel: UInt8 = 9

    /// Instrument numbers only go to 127. Turns any higher one into piano (0).
    public static func repairPrograms(in data: Data) throws -> Data {
        var bytes = [UInt8](data)
        for event in try MIDIFile(data: data).events
        where event.status & 0xF0 == 0xC0 && event.offset < bytes.count && bytes[event.offset] > 127 {
            bytes[event.offset] = 0
        }
        return Data(bytes)
    }

    /// Points every program change outside the drum channel at `program`.
    public static func overridePrograms(in data: Data, with program: UInt8) throws -> Data {
        var bytes = [UInt8](data)
        for event in try MIDIFile(data: data).events
        where event.status & 0xF0 == 0xC0 && event.status & 0x0F != drumChannel {
            bytes[event.offset] = program
        }
        return Data(bytes)
    }

    /// Every program each channel asks for, in order of time.
    public static func programs(in data: Data) throws -> [UInt8: [UInt8]] {
        let bytes = [UInt8](data)
        var result: [UInt8: [UInt8]] = [:]
        let changes = try MIDIFile(data: data).events
            .filter { $0.status & 0xF0 == 0xC0 && $0.offset < bytes.count }
            .sorted { $0.tick < $1.tick }
        for event in changes {
            result[event.status & 0x0F, default: []].append(bytes[event.offset])
        }
        return result
    }
}
