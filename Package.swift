// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SambayangReminder",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        // xtool requires a single library product representing the main iOS app.
        .library(
            name: "SambayangReminder",
            targets: ["SambayangReminder"]
        ),
    ],
    dependencies: [
        // Pure-Swift domain layer so `swift test` runs on Windows, Linux, and macOS.
        .package(path: "Packages/SambayangDomain"),
    ],
    targets: [
        .target(
            name: "SambayangReminder",
            dependencies: [
                .product(name: "SambayangDomain", package: "SambayangDomain"),
            ]
        ),
    ]
)
