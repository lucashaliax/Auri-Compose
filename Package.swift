// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Lamina",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "LaminaCore", swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(name: "Lamina", dependencies: ["LaminaCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "LaminaCoreTests", dependencies: ["LaminaCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
