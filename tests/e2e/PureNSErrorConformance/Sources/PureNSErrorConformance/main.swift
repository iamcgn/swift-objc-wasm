// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
// patches/swift/0012: an error object that is not the runtime's own box is read as an NSError
// thrown as itself, the way the compiler stores an instance of Foundation's NSError (or of a class
// standing in for it) in `any Error`. The runtime took that object's Error conformance from the
// Foundation overlay by dlsym, which WebAssembly doesn't have, and called through what came back
// (OldOS: `error._domain` on a keychain NSError trapped). It now takes it from the object's class.
import ObjectiveC

var failures = 0
func check(_ cond: Bool, _ what: String, line: Int = #line) {
    if !cond { print("FAIL \(line): \(what)"); failures += 1 }
}

class StandInError: NSObject, Error {
    let domain: String
    let code: Int
    init(domain: String, code: Int) { self.domain = domain; self.code = code }
    var _domain: String { domain }
    var _code: Int { code }
}
final class SubclassError: StandInError {}

// The object itself as the error, with no box: what the compiler emits for NSError.
func pure(_ object: StandInError) -> any Error { unsafeBitCast(object, to: (any Error).self) }

let error = pure(StandInError(domain: "swift.keychain.error", code: -25300))
check(error._domain == "swift.keychain.error", "the domain through the object's own conformance")
check(error._code == -25300, "the code through the object's own conformance")
let sub = pure(SubclassError(domain: "sub.domain", code: 3))
check(sub._domain == "sub.domain" && sub._code == 3, "a subclass takes its superclass's conformance")

// OAuth2's pattern: match a thrown error by its domain and code.
func fetch() throws -> [String: Any] {
    do { throw pure(StandInError(domain: "swift.keychain.error", code: -25300)) }
    catch let error where error._domain == "swift.keychain.error" && error._code == -25300 { return [:] }
}
check((try? fetch())?.isEmpty == true, "a catch clause that reads the domain and code")

// A boxed Swift error still reads its own conformance.
enum Plain: Error { case one, two }
let boxed: any Error = Plain.two
check(boxed._code == 1, "a boxed enum error's code")

if failures > 0 { print("\(failures) failures"); exit(1) }
