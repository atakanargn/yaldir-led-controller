// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Yaldir",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Yaldir", targets: ["Yaldir"])
    ],
    targets: [
        .executableTarget(
            name: "Yaldir",
            path: "Sources/Yaldir",
            linkerSettings: [
                .linkedFramework("CoreBluetooth"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("IOKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("Network")
            ]
        ),
        .testTarget(name: "YaldirTests", dependencies: ["Yaldir"])
    ]
)
