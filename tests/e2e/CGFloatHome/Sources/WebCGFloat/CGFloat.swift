// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception

/// A minimal stand-in for the CGFloat that a CoreGraphics layer would define.
///
/// It has to name its storage type `NativeType`, as Apple's CGFloat does: when the compiler
/// hands a CGFloat to C, it finds the matching C type through that member.
public struct CGFloat: Equatable, ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral {
    public typealias NativeType = Double
    public var native: NativeType
    public init(_ value: Double) { native = value }
    public init(floatLiteral value: Double) { native = value }
    public init(integerLiteral value: Int) { native = Double(value) }
}

extension Double {
    public init(_ value: CGFloat) { self = value.native }
}
