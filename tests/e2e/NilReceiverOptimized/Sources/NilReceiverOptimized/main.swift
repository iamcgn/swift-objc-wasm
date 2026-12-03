// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
// Patch swift/0007: a message to nil, of any type, does nothing and answers zero. WebAssembly
// traps on an indirect call of another type than the callee's, and the runtime's one nil IMP is
// `id (id, SEL)`: SwiftUI-2048's release build trapped sending `viewWillLayoutSubviews()` (void)
// through a weak view controller that was nil.
import ObjectiveC

var failures = 0
func check(_ cond: Bool, _ what: String, line: Int = #line) { if !cond { print("FAIL \(line): \(what)"); failures += 1 } }

struct Quad { var a: Double; var b: Double; var c: Double; var d: Double }

class Controller: NSObject {
    var calls = 0
    @objc dynamic func willLayout() { calls += 1 }
    @objc dynamic func count() -> Int { calls }
    @objc dynamic func scale(_ x: Double) -> Double { x * 2 }
    @objc dynamic func add(_ a: Int64, _ b: Int32) -> Int64 { a + Int64(b) }
    @objc dynamic func quad() -> Quad { Quad(a: 1, b: 2, c: 3, d: 4) }
}

final class View {
    weak var owner: Controller?
    @inline(never) func layout() { owner?.willLayout() }
    @inline(never) func count() -> Int? { owner?.count() }
    @inline(never) func scale() -> Double? { owner?.scale(1.5) }
    @inline(never) func add() -> Int64? { owner?.add(40, 2) }
    @inline(never) func quad() -> Quad? { owner?.quad() }
}

let view = View()
// Nil: none of these may trap.
view.layout()
check(view.count() == nil, "count() to nil")
check(view.scale() == nil, "scale(_:) to nil")
check(view.add() == nil, "add(_:_:) to nil")
check(view.quad() == nil, "quad() to nil")

// A non-nil receiver still gets each message.
let controller = Controller()
view.owner = controller
view.layout(); view.layout()
check(controller.calls == 2, "willLayout() reaches the controller")
check(view.count() == 2, "count()")
check(view.scale() == 3.0, "scale(_:)")
check(view.add() == 42, "add(_:_:)")
check(view.quad()?.d == 4, "quad()")

// A message whose receiver is nil though its type says otherwise (as the optimizer may leave
// one) answers zero.
let none = unsafeBitCast(Int(0), to: Controller.self)
check(none.count() == 0, "count() to a nil Controller")
check(none.scale(2) == 0, "scale(_:) to a nil Controller")
none.willLayout()

if failures == 0 { print("NilReceiverOptimized: all checks passed") } else { fatalError("\(failures) failures") }
