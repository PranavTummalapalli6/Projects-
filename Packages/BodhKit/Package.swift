// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "BodhKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "BodhKit", targets: ["BodhKit"])],
    targets: [
        .target(name: "BodhKit", resources: [.process("Resources")]),
        .testTarget(name: "BodhKitTests", dependencies: ["BodhKit"]),
    ]
)
