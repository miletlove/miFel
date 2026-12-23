// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "miFel",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "MiFelCore", targets: ["MiFelCore"]),
        .executable(name: "miFel", targets: ["miFel"])
    ],
    targets: [
        .target(
            name: "MiFelCore",
            path: "Sources/MiFelCore"
        ),
        .executableTarget(
            name: "miFel",
            dependencies: ["MiFelCore"],
            path: "Sources/miFel"
        ),
        .executableTarget(
            name: "MiFelCoreTests",
            dependencies: ["MiFelCore"],
            path: "Tests/MiFelCoreTests"
        )
    ]
)
