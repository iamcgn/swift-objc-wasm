// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import ObjectiveC

var failures = 0
func check(_ cond: Bool, _ what: String, line: Int = #line) {
    if !cond { print("FAIL \(line): \(what)"); failures += 1 }
}

final class Controller: NSObject {
    var log: [String] = []
    @IBAction func pressed() { log.append("none") }
    @IBAction func pressed(_ sender: AnyObject?) { log.append("sender") }
    @IBAction func pressed(_ sender: AnyObject?, forEvent event: AnyObject?) { log.append("sender+event") }
}

let c = Controller()
check(c.responds(to: #selector(Controller.pressed as (Controller) -> () -> Void)), "zero-parameter action is an Objective-C method")
check(c.responds(to: #selector(Controller.pressed(_:))), "one-parameter action is an Objective-C method")
check(c.responds(to: #selector(Controller.pressed(_:forEvent:))), "two-parameter action is an Objective-C method")
c.perform(#selector(Controller.pressed as (Controller) -> () -> Void))
c.perform(#selector(Controller.pressed(_:)), with: nil)
c.perform(#selector(Controller.pressed(_:forEvent:)), with: nil, with: nil)
check(c.log == ["none", "sender", "sender+event"], "each action runs when sent: \(c.log)")

if failures > 0 { fatalError("IBActionArity: \(failures) failures") }
print("IBActionArity: all checks passed")
