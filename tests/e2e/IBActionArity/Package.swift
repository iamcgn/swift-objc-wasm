// swift-tools-version: 5.9
// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import PackageDescription

// An iOS action method takes zero, one or two parameters; on wasm it is held to the iOS rule,
// not macOS's exactly one (patches/swift/0009).
let package = Package(
    name: "IBActionArity",
    targets: [
        .executableTarget(
            name: "IBActionArity",
            swiftSettings: [.unsafeFlags(["-Xfrontend", "-disable-objc-attr-requires-foundation-module"])]
        ),
    ]
)
