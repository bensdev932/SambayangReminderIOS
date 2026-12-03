// swift-tools-version: 6.0
import PackageDescription

/// Pure-Swift domain layer for Adhan & Prayer Reminder.
/// Zero UIKit, SwiftUI, AVFoundation, or CryptoKit imports so `swift test`
/// compiles and executes cleanly on Windows, Linux, and macOS hosts.
let package = Package(
    name: "SambayangDomain",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "SambayangDomain",
            targets: ["SambayangDomain"]
        ),
    ],
    targets: [
        .target(
            name: "SambayangDomain"
        ),
        .testTarget(
            name: "SambayangDomainTests",
            dependencies: ["SambayangDomain"]
        ),
    ]
)
