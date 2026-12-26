import Foundation

var failures = 0

func check(_ condition: Bool, _ message: String, line: Int = #line, file: String = #fileID) {
    if !condition {
        failures += 1
        print("FAIL \(file):\(line) \(message)")
    }
}

func makeFolder(_ names: [String]) -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for name in names {
        FileManager.default.createFile(atPath: folder.appendingPathComponent(name).path, contents: Data())
    }
    return folder
}
