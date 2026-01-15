// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "NurtureLocal",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "NurtureLocal",
            targets: ["NurtureLocal"]),
    ],
    dependencies: [
        // Stripe iOS SDK for payments
        .package(url: "https://github.com/stripe/stripe-ios.git", from: "23.0.0"),

        // ExecuTorch for on-device ML (when available via SPM)
        // .package(url: "https://github.com/pytorch/executorch.git", branch: "main"),
    ],
    targets: [
        .target(
            name: "NurtureLocal",
            dependencies: [
                .product(name: "StripePaymentSheet", package: "stripe-ios"),
            ],
            path: "NurtureLocal"
        ),
        .testTarget(
            name: "NurtureLocalTests",
            dependencies: ["NurtureLocal"]),
    ]
)
