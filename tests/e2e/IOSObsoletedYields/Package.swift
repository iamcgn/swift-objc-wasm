// swift-tools-version: 5.9
// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import PackageDescription
// Two modules declare a generic `Box`; one is obsoleted on iOS, as PerceptionCore's `Bindable`
// is next to SwiftUI's. iOS availability is inactive on wasm, so an unqualified `Box` was
// ambiguous there; it now names the one that is not obsoleted, as on iOS 17 and later.
let package = Package(name: "IOSObsoletedYields", targets: [
    .target(name: "OldBox"),
    .target(name: "NewBox"),
    .executableTarget(name: "IOSObsoletedYields", dependencies: ["OldBox", "NewBox"]),
])
