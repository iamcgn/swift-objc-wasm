// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
@available(iOS, introduced: 13, obsoleted: 17)
@available(macOS, introduced: 10.15, obsoleted: 14)
public struct Box<Value> {
    public var value: Value
    public init(_ value: Value) { self.value = value }
    public var origin: String { "OldBox" }
}
