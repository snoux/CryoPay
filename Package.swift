// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "CryoPay",
    platforms: [
        .iOS(.v16),
        .macOS(.v11)
    ],
    products: [
        .library(
            name: "CryoPay",
            targets: ["CryoPay"]
        ),
        .library(
            name: "CryoPaySwiftUI",
            targets: ["CryoPaySwiftUI"]
        ),
        .library(
            name: "CryoPayUIKit",
            targets: ["CryoPayUIKit"]
        ),
    ],
    targets: [
        .target(
            name: "CryoPay"
        ),
        .target(
            name: "CryoPaySwiftUI",
            dependencies: ["CryoPay"]
        ),
        .target(
            name: "CryoPayUIKit",
            dependencies: ["CryoPay"]
        ),
        .testTarget(
            name: "CryoPayTests",
            dependencies: ["CryoPay"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
