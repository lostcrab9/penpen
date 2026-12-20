// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EchoCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "EchoCore",
            targets: ["EchoCore"]
        )
    ],
    targets: [
        .target(
            name: "EchoCore",
            path: "Sources/EchoCore"
        ),
        .testTarget(
            name: "EchoCoreTests",
            dependencies: ["EchoCore"],
            path: "Tests/EchoCoreTests"
        )
    ]
)
