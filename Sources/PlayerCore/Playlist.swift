import Foundation

public enum RepeatMode {
    case off, one, all

    public var next: RepeatMode {
        switch self {
        case .off: return .one
        case .one: return .all
        case .all: return .off
        }
    }
}

public struct Playlist {
    public private(set) var files: [URL]
    public var repeatMode: RepeatMode = .off
    private var index = 0
    private let fileManager: FileManager

    public init(opened: [URL], fileManager: FileManager = .default) {
        self.fileManager = fileManager
        let supported = opened.filter { FileKind(url: $0) != nil }
        if supported.count == 1, let file = supported.first {
            let folder = file.deletingLastPathComponent()
            let contents = (try? fileManager.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
            let siblings = Playlist.sorted(contents.filter { FileKind(url: $0) != nil })
            if let found = siblings.firstIndex(where: { $0.lastPathComponent == file.lastPathComponent }) {
                files = siblings
                index = found
            } else {
                files = [file]
            }
        } else {
            files = Playlist.sorted(supported)
        }
    }

    public var current: URL? { files.indices.contains(index) ? files[index] : nil }

    public mutating func next() -> URL? { step(1) }

    public mutating func previous(position: TimeInterval) -> URL? {
        if position > 3 { return current }
        return step(-1) ?? current
    }

    public mutating func trackEnded() -> URL? {
        if repeatMode == .one, let current, fileManager.fileExists(atPath: current.path) { return current }
        return step(1)
    }

    private mutating func step(_ delta: Int) -> URL? {
        var i = index
        for _ in files.indices {
            i += delta
            if !files.indices.contains(i) {
                guard repeatMode == .all else { return nil }
                i = (i + files.count) % files.count
            }
            if fileManager.fileExists(atPath: files[i].path) {
                index = i
                return files[i]
            }
        }
        return nil
    }

    private static func sorted(_ urls: [URL]) -> [URL] {
        urls.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }
}
