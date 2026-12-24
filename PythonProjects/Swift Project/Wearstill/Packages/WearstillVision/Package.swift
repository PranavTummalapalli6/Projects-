// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "WearstillVision",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "WearstillVision", targets: ["WearstillVision"])],
    targets: [
        // Pixel loops are unusable at -Onone, so this package is optimised in Debug too.
        .target(name: "WearstillVision", swiftSettings: [.unsafeFlags(["-O"], .when(configuration: .debug))]),
        .executableTarget(name: "wearstill-eval", dependencies: ["WearstillVision"]),
        .testTarget(name: "WearstillVisionTests", dependencies: ["WearstillVision"]),
    ]
)
