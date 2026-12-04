// swift-tools-version: 5.9
// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import PackageDescription

// CGFloat may live in a bottom module named WebCGFloat (patches/swift/0010): Double and CGFloat
// convert implicitly, as on iOS, and a C `CGFloat` typedef imports as the Swift struct.
let package = Package(
    name: "CGFloatHome",
    targets: [
        .target(name: "WebCGFloat"),
        .target(name: "CGFloatGeometry"),
        .executableTarget(name: "CGFloatHome", dependencies: ["WebCGFloat", "CGFloatGeometry"]),
    ]
)
