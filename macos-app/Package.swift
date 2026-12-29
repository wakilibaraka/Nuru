// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Nuru",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "NuruCore", targets: ["NuruCore"]),
        .library(name: "NuruPlayer", targets: ["NuruPlayer"]),
        .executable(name: "nuru", targets: ["NuruApp"]),
        .executable(name: "nuru-bench", targets: ["NuruBench"]),
    ],
    targets: [
        .binaryTarget(name: "NuruCoreFFI", path: "Frameworks/NuruCoreFFI.xcframework"),
        .target(
            name: "NuruCore",
            dependencies: ["NuruCoreFFI"],
            path: "Sources/NuruCore"
        ),
        .target(
            name: "NuruPlayer",
            dependencies: ["NuruCore"],
            path: "Sources/NuruPlayer",
            resources: [.process("Resources")]
        ),
        .executableTarget(
            name: "NuruApp",
            dependencies: ["NuruPlayer", "NuruCore"],
            path: "Sources/NuruApp"
        ),
        .executableTarget(
            name: "NuruBench",
            dependencies: ["NuruPlayer", "NuruCore"],
            path: "Sources/NuruBench"
        ),
        .testTarget(
            name: "NuruCoreTests",
            dependencies: ["NuruCore"],
            path: "Tests/NuruCoreTests"
        ),
        .testTarget(
            name: "NuruPlayerTests",
            dependencies: ["NuruPlayer", "NuruCore"],
            path: "Tests/NuruPlayerTests"
        ),
    ]
)
