// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MiniPlayer",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "PlayerCore"),
        .executableTarget(name: "MiniPlayer", dependencies: ["PlayerCore"]),
        .executableTarget(name: "PlayerCoreTests", dependencies: ["PlayerCore"], path: "Tests/PlayerCoreTests"),
    ]
)
