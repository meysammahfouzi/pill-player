import Foundation

public protocol PlaybackEngine: AnyObject {
    var duration: TimeInterval { get }
    var position: TimeInterval { get }
    var isPlaying: Bool { get }
    var rate: Float { get set }
    var volume: Float { get set }
    var onEnd: (() -> Void)? { get set }
    func play() throws
    func pause()
    func seek(to time: TimeInterval)
}

public enum PlayerError: LocalizedError {
    case empty, badMIDI, noSoundBank

    public var errorDescription: String? {
        switch self {
        case .empty: return "The file has no audio."
        case .badMIDI: return "Not a valid MIDI file."
        case .noSoundBank: return "The system sound bank could not be loaded."
        }
    }
}
