// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Alvea",
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(name: "Alvea", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "AlveaTests", dependencies: ["Alvea"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
