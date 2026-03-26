// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MetalEngine",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "MetalEngine",
            path: "Sources/MetalEngine",
            swiftSettings: [
                // Use targeted concurrency for learning clarity — we handle isolation
                // explicitly with @MainActor where needed rather than relying on
                // Swift 6's full strict concurrency inference.
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("AppKit")
            ]
        ),
        .testTarget(
            name: "MetalEngineTests",
            dependencies: ["MetalEngine"],
            path: "Tests/MetalEngineTests"
        )
    ]
)
