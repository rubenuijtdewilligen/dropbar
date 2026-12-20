// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DropBar",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "DropBar",
            path: "Sources/DropBar",
            resources: [
                .process("Localization")
            ]
        )
    ]
)
