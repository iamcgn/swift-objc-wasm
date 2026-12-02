// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
// Patch swift/0006: an isolated deinit of a generic class (here main-actor classes generic over
// their context, as IceCubes' MediaUI nests a delegate in a generic view) compiles: SILGen used
// to call the non-generic swift_task_deinitOnExecutor with the class's substitutions, which the
// assertions build rejects. The deinit runs at once when released on the main actor.
import ObjectiveC

var failures = 0
func check(_ cond: Bool, _ what: String, line: Int = #line) { if !cond { print("FAIL \(line): \(what)"); failures += 1 } }
var log: [String] = []

// An Objective-C class nested in a generic struct, with an isolated deinit.
struct Container<Content> {
    final class Coordinator: NSObject {
        let content: Content
        init(content: Content) { self.content = content; super.init() }
        isolated deinit { log.append("Coordinator<\(Content.self)>") }
    }
}

// A generic native class with an isolated deinit.
final class Holder<T> {
    let value: T
    init(_ value: T) { self.value = value }
    isolated deinit { log.append("Holder<\(T.self)>") }
}

func scope() {
    let c = Container<Int>.Coordinator(content: 1)
    let h = Holder("x")
    check(c.content == 1 && h.value == "x", "made")
}
scope()
check(log.sorted() == ["Coordinator<Int>", "Holder<String>"], "both deinits ran on release: \(log)")

if failures > 0 { print("\(failures) failures"); exit(1) }
