// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
// Swift meeting an app's own Objective-C: subclassing an Objective-C class, adopting its
// protocol (optional methods included), calling a category and C functions, and using the
// runtime from Swift (swizzling, added methods, IMPs, associated objects).
import ObjectiveC
import Legacy

var failures = 0
func check(_ cond: Bool, _ what: String, line: Int = #line) { if !cond { print("FAIL \(line): \(what)"); failures += 1 } }

// MARK: An Objective-C class used and subclassed from Swift

var swiftDeinits = 0
final class SwiftCounter: LegacyCounter {
    override func value() -> Int32 { super.value() + 100 }
    deinit { swiftDeinits += 1 }
}

let plain = LegacyCounter(start: 3)
check(plain.value() == 3, "initWithStart: imported as init(start:)")
check(plain.bump() == 4, "an Objective-C method called from Swift")
check(plain.twice() == 8, "Objective-C sends -value to itself")
check(LegacyCounter.shared() === LegacyCounter.shared(), "a class method returns the same shared object")

let sub = SwiftCounter(start: 1)
check(sub.value() == 101, "a Swift override calls super's Objective-C method")
check(sub.twice() == 202, "Objective-C's message to self reaches the Swift override")
check(legacy_send_value(sub) == 101, "a C function's message reaches the Swift override")
check(sub.isKind(of: LegacyCounter.self) && !plain.isKind(of: SwiftCounter.self), "isKind(of:) across the language line")
check(sub.isMember(of: SwiftCounter.self), "isMember(of:)")
check(SwiftCounter.instancesMade() >= 2, "a class method inherited by the Swift subclass")
let erased: AnyObject = sub
check((erased as? LegacyCounter)?.value() == 101, "AnyObject cast to the Objective-C class")
check(String(cString: class_getName(class_getSuperclass(SwiftCounter.self)!)) == "LegacyCounter", "the Swift class's superclass is the Objective-C class")

// MARK: The category on NSObject reaches every object

final class Node: NSObject {}
check(plain.legacyTag() == 99 && sub.legacyTag() == 99 && Node().legacyTag() == 99, "an Objective-C category on NSObject")

// MARK: A Swift object as the Objective-C delegate

final class Watcher: NSObject, LegacyObserver {
    var seen: [Int32] = []
    func counter(_ counter: LegacyCounter, didReach value: Int32) { seen.append(value) }
}
final class GenerousWatcher: NSObject, LegacyObserver {
    var seen: [Int32] = []
    func counter(_ counter: LegacyCounter, didReach value: Int32) { seen.append(value) }
    @objc(bonusFor:) func bonus(for counter: LegacyCounter) -> Int32 { 10 }
}
let watcher = Watcher()
let watched = LegacyCounter(start: 0)
watched.observer = watcher
_ = watched.bump(); _ = watched.bump()
check(watcher.seen == [1, 2], "Objective-C calls the Swift delegate (seen \(watcher.seen))")
let generous = GenerousWatcher()
watched.observer = generous
check(watched.bump() == 13 && generous.seen == [13], "the optional method a Swift delegate implements is found and called")
check(!watcher.responds(to: Selector(("bonusFor:"))) && generous.responds(to: Selector(("bonusFor:"))), "respondsToSelector: for an optional protocol method")
watched.observer = nil

// MARK: Deallocation runs Swift deinit, then Objective-C dealloc

let deallocsBefore = legacy_dealloc_count()
do { _ = SwiftCounter(start: 5) }
check(swiftDeinits == 1, "the Swift subclass's deinit ran")
check(legacy_dealloc_count() == deallocsBefore + 1, "the Objective-C superclass's dealloc ran")
weak var weakCounter: LegacyCounter?
do { let c = LegacyCounter(start: 0); weakCounter = c; check(weakCounter != nil, "weak to an Objective-C object") }
check(weakCounter == nil, "a weak reference to a released Objective-C object is nil")

// MARK: The runtime from Swift

final class Greeter: NSObject {
    @objc dynamic func hello() -> Int { 1 }
    @objc dynamic func otherHello() -> Int { 2 }
}
let g = Greeter()
if let m1 = class_getInstanceMethod(Greeter.self, #selector(Greeter.hello)),
   let m2 = class_getInstanceMethod(Greeter.self, #selector(Greeter.otherHello)) {
    typealias HelloIMP = @convention(c) (AnyObject, Selector) -> Int
    let direct = unsafeBitCast(method_getImplementation(m1), to: HelloIMP.self)
    check(direct(g, #selector(Greeter.hello)) == 1, "calling a method's IMP directly")
    method_exchangeImplementations(m1, m2)
    check(g.hello() == 2 && g.otherHello() == 1, "swizzling @objc dynamic methods from Swift")
    method_exchangeImplementations(m1, m2)
    check(g.hello() == 1, "swizzling back")
} else {
    check(false, "class_getInstanceMethod found the @objc methods")
}
let added: @convention(c) (AnyObject, Selector) -> Int = { _, _ in 77 }
let addedSel = Selector(("addedAnswer"))
check(class_addMethod(Greeter.self, addedSel, unsafeBitCast(added, to: IMP.self), MemoryLayout<Int>.size == 8 ? "q@:" : "l@:"), "class_addMethod with a Swift function")
check(g.responds(to: addedSel), "the added method is found")
check(g.perform(addedSel).map { Int(bitPattern: unsafeBitCast($0, to: UnsafeRawPointer.self)) } == 77, "the added method runs")

// Associated objects keep their value alive until the owner goes away.
final class Tag: NSObject { let text: String; init(_ text: String) { self.text = text } }
var tagKey: UInt8 = 0
weak var weakTag: Tag?
do {
    let owner = Greeter()
    do {
        let tag = Tag("hi")
        weakTag = tag
        objc_setAssociatedObject(owner, &tagKey, tag, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
    check((objc_getAssociatedObject(owner, &tagKey) as? Tag)?.text == "hi", "an associated object set from Swift")
    check(weakTag != nil, "the association keeps its value alive")
}
check(weakTag == nil, "the association is released with its owner")

if failures > 0 { print("\(failures) failures"); exit(1) }
print("ObjCInterop: ok")
