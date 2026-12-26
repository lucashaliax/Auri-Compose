// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AuriCompose",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "ComposeCore", swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(name: "Compose", dependencies: ["ComposeCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "ComposeCoreTests", dependencies: ["ComposeCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
