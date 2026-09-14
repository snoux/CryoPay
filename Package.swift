// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "ApplePayKit",
    platforms: [
        .iOS(.v16),
        .macOS(.v11)
    ],
    products: [
        .library(
            name: "ApplePayKit",
            targets: ["ApplePayKit"]
        ),
        .library(
            name: "ApplePayKitSwiftUI",
            targets: ["ApplePayKitSwiftUI"]
        ),
        .library(
            name: "ApplePayKitUIKit",
            targets: ["ApplePayKitUIKit"]
        ),
    ],
    targets: [
        .target(
            name: "ApplePayKit"
        ),
        .target(
            name: "ApplePayKitSwiftUI",
            dependencies: ["ApplePayKit"]
        ),
        .target(
            name: "ApplePayKitUIKit",
            dependencies: ["ApplePayKit"]
        ),
        .testTarget(
            name: "ApplePayKitTests",
            dependencies: ["ApplePayKit"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
