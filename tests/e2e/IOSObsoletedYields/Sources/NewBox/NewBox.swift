// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
public struct Box<Value> {
    public var value: Value
    public init(_ value: Value) { self.value = value }
    public var origin: String { "NewBox" }
}
