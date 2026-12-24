// swift-tools-version: 6.0
import Foundation
import PackageDescription

let minimumIOS = ProcessInfo.processInfo.environment["MAWJ_VARIANT"] == "compatibility" ? "17.0" : "26.0"

let variantSettings: [SwiftSetting] =
    ProcessInfo.processInfo.environment["MAWJ_VARIANT"] == "compatibility"
    ? [.define("MAWJ_COMPATIBILITY")] : []

let package = Package(
    name: "Mawj", platforms: [.iOS(minimumIOS)],
    products: [
        .library(name: "Mawj", targets: ["Mawj"]),
        .library(name: "MawjBridge", targets: ["MawjBridge"]),
        .library(name: "MawjShare", targets: ["MawjShare"]),
        .library(name: "MawjActivityShared", targets: ["MawjActivityShared"]),
        .library(name: "MawjLiveActivity", targets: ["MawjLiveActivity"]),
    ],
    dependencies: [.package(path: "Core"), .package(path: "Dependencies/FFmpegBuild")],
    targets: [
        .binaryTarget(name: "Python", path: "Dependencies/Python.xcframework"),
        .target(
            name: "MawjBridge", dependencies: ["Python", .product(name: "AetherFFmpegBuild", package: "FFmpegBuild")],
            path: "Sources/MawjBridge"),
        .target(
            name: "Mawj",
            dependencies: ["MawjBridge", "MawjActivityShared", .product(name: "MawjCore", package: "Core")],
            path: "Mawj", exclude: ["Info.plist", "Resources", "PrivacyInfo.xcprivacy", "en.lproj", "ar.lproj"],
            swiftSettings: variantSettings
        ),
        .target(
            name: "MawjShare", dependencies: [.product(name: "MawjCore", package: "Core")],
            path: "MawjShare", exclude: ["Info.plist", "en.lproj", "ar.lproj"]),
        .target(
            name: "MawjActivityShared", dependencies: [.product(name: "MawjCore", package: "Core")],
            path: "MawjLiveActivity/Shared"),
        .target(
            name: "MawjLiveActivity",
            dependencies: ["MawjActivityShared", .product(name: "MawjCore", package: "Core")],
            path: "MawjLiveActivity/Widget",
            exclude: ["Info.plist", "en.lproj", "ar.lproj"]),
    ], swiftLanguageModes: [.v6]
)
