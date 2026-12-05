// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PixelBudsManager",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "PixelBudsManager",
            targets: ["PixelBudsManager"]
        )
    ],
    targets: [
        .executableTarget(
            name: "PixelBudsManager",
            dependencies: [],
            path: "Sources",
            linkerSettings: [
                .linkedFramework("IOBluetooth"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .testTarget(
            name: "PixelBudsManagerTests",
            dependencies: ["PixelBudsManager"]
        )
    ]
)
