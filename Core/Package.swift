// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MawjCore",
    defaultLocalization: "en",
    platforms: [.iOS("17.0"), .macOS(.v14)],
    products: [.library(name: "MawjCore", targets: ["MawjCore"])],
    targets: [
        .target(name: "MawjCore", resources: [.process("Resources")]),
        .testTarget(name: "MawjCoreTests", dependencies: ["MawjCore"]),
    ])
