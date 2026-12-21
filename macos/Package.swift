// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "LinguaVerve",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "LinguaVerve", targets: ["LinguaVerve"]),
        .library(name: "LinguaVerveCore", targets: ["LinguaVerveCore"]),
        .library(name: "LinguaVerveUI", targets: ["LinguaVerveUI"])
    ],
    targets: [
        .target(
            name: "LinguaVerveCore",
            path: "Sources/LinguaVerveCore",
            resources: [
                .copy("Resources/curriculum.json"),
                .copy("Resources/play-variations.json"),
                .copy("Resources/practice-lounge-catalog.json"),
                .copy("Resources/Avatars")
            ]
        ),
        .target(
            name: "LinguaVerveUI",
            dependencies: ["LinguaVerveCore"],
            path: "Sources/LinguaVerveUI"
        ),
        .executableTarget(
            name: "LinguaVerve",
            dependencies: ["LinguaVerveCore", "LinguaVerveUI"],
            path: "Sources/LinguaVerve"
        ),
        .testTarget(
            name: "LinguaVerveTests",
            dependencies: ["LinguaVerveCore", "LinguaVerveUI"],
            path: "Tests/LinguaVerveTests"
        )
    ]
)
