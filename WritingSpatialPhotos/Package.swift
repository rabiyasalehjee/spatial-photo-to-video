// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "spatial-tool",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.3.1"),
    ],
    targets: [
        .executableTarget(
            name: "spatial-tool",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            path: "WritingSpatialPhotos"
        ),
    ]
)
