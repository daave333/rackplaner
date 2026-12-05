// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "RackplanerKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "RackplanerKit", targets: ["RackplanerKit"]),
    ],
    targets: [
        .target(
            name: "RackplanerKit",
            resources: [.copy("Resources/Library")]
        ),
        .testTarget(
            name: "RackplanerKitTests",
            dependencies: ["RackplanerKit"]
        ),
    ]
)
