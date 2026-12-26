import Foundation

public enum FileKind: Equatable {
    case audio, midi

    public init?(url: URL) {
        switch url.pathExtension.lowercased() {
        case "mp3", "wav": self = .audio
        case "mid", "midi": self = .midi
        default: return nil
        }
    }
}
