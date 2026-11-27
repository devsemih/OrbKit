// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OrbKit",
    platforms: [.iOS(.v17), .macOS(.v14), .visionOS(.v1)],
    products: [
        .library(name: "OrbKit", targets: ["OrbKit"]),
    ],
    targets: [
        .target(name: "OrbKit", resources: [.copy("Resources")]),
    ]
)
