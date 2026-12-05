// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import CGFloatGeometry
import WebCGFloat

func takesDouble(_ value: Double) -> Double { value }
func takesCGFloat(_ value: CGFloat) -> CGFloat { value }

let double: Double = 1.5
let cg: CGFloat = double               // Double -> CGFloat, implicitly (SE-0307)
let back: Double = cg                  // CGFloat -> Double, implicitly
let point = TestPoint(x: cg, y: 2)     // the C typedef imports as WebCGFloat.CGFloat

var failures: [String] = []
if takesDouble(cg) != 1.5 { failures.append("CGFloat argument to a Double parameter") }
if takesCGFloat(double).native != 1.5 { failures.append("Double argument to a CGFloat parameter") }
if back != 1.5 { failures.append("CGFloat to Double") }
if "\(type(of: point.x))" != "CGFloat" { failures.append("C field imported as \(type(of: point.x))") }
if testHalf(cg).native != 0.75 { failures.append("C function on CGFloat") }

if failures.isEmpty {
    print("CGFloatHome: ok")
} else {
    print("CGFloatHome: " + failures.joined(separator: ", "))
    fatalError()
}
