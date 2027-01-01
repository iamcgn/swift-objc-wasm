// swift-tools-version: 5.9
// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import PackageDescription
let package = Package(name: "WideEnumCopies", targets: [
    // Unoptimized, so the compiler's copy and consume helpers stay as functions of their own.
    .executableTarget(name: "WideEnumCopies"),
])
