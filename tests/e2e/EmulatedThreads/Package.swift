// swift-tools-version: 5.9
// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import PackageDescription
let package = Package(name: "EmulatedThreads", targets: [
    // A C target that starts a thread, as SQLite's and cmark's do in IceCubes and EhPanda: built
    // with wasi-libc's emulated threads and linked with their library, which the SDK provides.
    .target(name: "Spawn",
            cSettings: [.unsafeFlags(["-D_WASI_EMULATED_PTHREAD"])],
            linkerSettings: [.linkedLibrary("wasi-emulated-pthread", .when(platforms: [.wasi]))]),
    .executableTarget(name: "EmulatedThreads", dependencies: ["Spawn"]),
])
