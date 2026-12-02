// swift-tools-version: 6.2
// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import PackageDescription
let package = Package(name: "IsolatedDeinitGeneric", targets: [
    // As IceCubes' MediaUI package builds: Swift 6, every declaration on the main actor.
    .executableTarget(name: "IsolatedDeinitGeneric",
                      swiftSettings: [.swiftLanguageMode(.v6), .defaultIsolation(MainActor.self)]),
])
