// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Ruche",
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(name: "Ruche", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "RucheTests", dependencies: ["Ruche"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
