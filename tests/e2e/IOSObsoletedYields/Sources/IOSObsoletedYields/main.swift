// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import OldBox
import NewBox

var failures = 0
func check(_ ok: Bool, _ what: String) {
    if !ok { print("FAIL: \(what)"); failures += 1 }
}

// Unqualified: the one not obsoleted on iOS.
let box = Box(42)
check(box.origin == "NewBox", "unqualified Box is NewBox.Box (got \(box.origin))")
let annotated: Box<String> = Box("x")
check(annotated.origin == "NewBox", "unqualified Box<String> is NewBox.Box")

// Qualified: each module's own, the obsoleted one included.
check(OldBox.Box(1).origin == "OldBox", "OldBox.Box stays reachable qualified")
check(NewBox.Box(1).origin == "NewBox", "NewBox.Box qualified")

if failures > 0 { fatalError("\(failures) failures") }
print("IOSObsoletedYields: all checks passed")
