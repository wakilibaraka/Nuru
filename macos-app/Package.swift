// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Nuru",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "NuruCore", targets: ["NuruCore"]),
    ],
    targets: [
        .binaryTarget(name: "NuruCoreFFI", path: "Frameworks/NuruCoreFFI.xcframework"),
        .target(
            name: "NuruCore",
            dependencies: ["NuruCoreFFI"],
            path: "Sources/NuruCore"
        ),
        .testTarget(
            name: "NuruCoreTests",
            dependencies: ["NuruCore"],
            path: "Tests/NuruCoreTests"
        ),
    ]
)
