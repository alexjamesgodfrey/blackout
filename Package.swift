// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DellShade",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "DellShade"),
        .testTarget(name: "DellShadeTests", dependencies: ["DellShade"])
    ]
)
