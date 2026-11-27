// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MultiOutputControl",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MultiOutputControl", targets: ["MultiOutputControl"]),
        .executable(name: "AudioProbe", targets: ["AudioProbe"])
    ],
    targets: [
        .target(name: "AudioHardware"),
        .testTarget(name: "AudioHardwareTests", dependencies: ["AudioHardware"]),
        .testTarget(name: "MediaKeyTests", dependencies: ["MultiOutputControl"]),
        .executableTarget(name: "MultiOutputControl", dependencies: ["AudioHardware"]),
        .executableTarget(name: "AudioProbe", dependencies: ["AudioHardware"])
    ]
)
