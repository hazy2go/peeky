// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Peeky",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "PeekyCore"),
        .executableTarget(name: "Peeky", dependencies: ["PeekyCore"]),
        .testTarget(name: "PeekyCoreTests", dependencies: ["PeekyCore"]),
    ]
)
