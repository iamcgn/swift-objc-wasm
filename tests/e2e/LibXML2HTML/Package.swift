// swift-tools-version: 5.9
// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import PackageDescription

// The SDK's `libxml2` module, as Apple's SDK has it: `import libxml2` with no package or system
// library target, the HTML parser and serializer, and XPath (what Kanna calls).
let package = Package(
    name: "LibXML2HTML",
    targets: [
        .executableTarget(name: "LibXML2HTML"),
    ]
)
