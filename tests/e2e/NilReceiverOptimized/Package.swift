// swift-tools-version: 5.9
// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import PackageDescription
let package = Package(name: "NilReceiverOptimized", targets: [
    .target(name: "Quad"),
    // Optimized, as an app's release build is: the optimizer drops Swift's own nil check in
    // `optional?.objcMethod()`, so the message itself reaches a nil receiver.
    .executableTarget(name: "NilReceiverOptimized", dependencies: ["Quad"],
                      swiftSettings: [.unsafeFlags(["-O"])]),
])
