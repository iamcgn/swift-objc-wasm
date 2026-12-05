# Compiler and standard-library patches

Each series is a set of `git format-patch` diffs against tag `swift-6.3.3-RELEASE` of the
named tree. `toolchain/apply-patches.py` and `toolchain/apply-stdlib-patches.py` apply the
same changes idempotently to a checkout made by `toolchain/checkout.sh`.

| Series | Tree | What it does |
|---|---|---|
| `llvm-project/0001-objc-wasm-lookup-dispatch-and-sections.patch` | [swiftlang/llvm-project](https://github.com/swiftlang/llvm-project) | clang: Objective-C metadata sections on wasm as on ELF, lists kept through `llvm.used`, message sends through `objc_msgLookup` + indirect call, no vtable-dispatch selectors |
| `swift/0001-objc-wasm-lookup-dispatch.patch` | [swiftlang/swift](https://github.com/swiftlang/swift) | IRGen: `objc_msgLookup`/`objc_msgLookupSuper2` dispatch on wasm, no stret, dynamic-method branches; SILGen: Swift `UIApplicationMain` entry |
| `swift/0002-stdlib-objc-interop-on-wasi.patch` | swiftlang/swift | Build interop into the WASI stdlib: flags, the ObjectiveC overlay, `performSelector` via typed lookup, dlsym-free `FoundationHelpers`, wasm32 weak-reference marker and spare bits |
| `swift/0003-build-script-macos-sysroot-override.patch` | swiftlang/swift | Host build against a chosen macOS SDK (`SWIFT_BUILD_MACOS_SYSROOT`) |
| `swift/0004-irgen-opaque-accessor-compact-function-ref.patch` | swiftlang/swift | IRGen: the accessor of an opaque result type with `if #available` branches is referenced as a compact function pointer, as the runtime reads it (the stock code asserts on wasm and, without assertions, stores a relative offset to a function) |
| `swift/0005-sema-metatype-objc-dynamic-init.patch` | swiftlang/swift | Sema: on wasm, constructing from a metatype value accepts an `@objc dynamic` initializer, which is sent as a message as an imported Objective-C one is (`View()` on a `UIView`-constrained generic, with UIKit in Swift) |
| `swift/0006-silgen-isolating-deinit-no-substitutions.patch` | swiftlang/swift | SILGen: an isolated deinit of a generic class calls the non-generic `swift_task_deinitOnExecutor` with no substitutions (the stock code passes the class's, which this toolchain's assertions build rejects: IceCubes' MediaUI) |
| `swift/0007-irgen-nil-receiver-typed-imp.patch` | swiftlang/swift | IRGen: on wasm, a message whose receiver may be nil selects a do-nothing IMP of the message's own type, which answers zero (the runtime's one nil IMP is `id (id, SEL)`, and WebAssembly traps on an indirect call of another type: SwiftUI-2048's release build) |
| `swift/0008-namelookup-wasm-ios-obsoleted-yields.patch` | swiftlang/swift | Name lookup: on wasm, a declaration obsoleted on iOS yields to one of the same name that is not, as it does on iOS past the obsoleting version (iOS availability is inactive on wasm: PerceptionCore's `Bindable` and SwiftUI's in EhPanda) |
| `swift/0009-sema-wasm-ibaction-arity.patch` | swiftlang/swift | Attribute checking: on wasm, an `@IBAction` method takes zero, one or two parameters, as on iOS (Clendar's parameterless actions were held to the macOS rule of exactly one) |
| `swift/0010-ast-importer-wasm-cgfloat-home.patch` | swiftlang/swift | Type checking and the Clang importer: CGFloat may also live in a module named `WebCGFloat`, the bottom module below the CoreGraphics and Foundation stand-ins on wasm, so Double and CGFloat convert implicitly (SE-0307), CGFloat bridges trivially and a C `CGFloat` typedef imports as the Swift struct (GRDB and PureSwiftUI clashed with CGFloat as a Double alias) |

## Licensing

The patches are modifications of the upstream files, and their context lines are upstream
code. They are offered under the license of the tree they modify, so they can be submitted
upstream as they are:

- swiftlang/swift: Apache License 2.0 with Runtime Library Exception
  (https://swift.org/LICENSE.txt). Copyright Apple Inc. and the Swift project authors;
  modifications Copyright 2026 Corey Earwood and the swift-objc-wasm contributors.
- swiftlang/llvm-project: Apache License 2.0 with LLVM Exceptions
  (https://llvm.org/LICENSE.txt). Modifications Copyright 2026 Corey Earwood and the
  swift-objc-wasm contributors.

The rest of this repository is under Apache License 2.0 with Runtime Library Exception; see
`LICENSE.txt`, `NOTICE.txt` and `THIRD_PARTY_NOTICES.md`.

## Rebasing

Apply the series to the next release tag with `git am` (or rerun the two apply scripts,
which patch by anchor text and report any hunk whose anchor is gone), rebuild with
`toolchain/build-host-compiler.sh` and `toolchain/build-wasm-stdlib.sh`, and run
`tests/compiler-checks.sh`, `runtime/tests/run.sh` and `tests/e2e/run.sh`.
