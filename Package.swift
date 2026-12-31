// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TermFinder",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "TermFinder", targets: ["TermFinder"])
    ],
    targets: [
        .executableTarget(
            name: "TermFinder",
            path: "Sources/TermFinder",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("QuickLookUI"),
                .linkedFramework("QuickLookThumbnailing")
            ]
        )
    ]
)
