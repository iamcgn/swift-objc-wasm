# Compiler and standard-library patches

Each series is a set of `git format-patch` diffs against tag `swift-6.4.4-RELEASE` of the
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
| `swift/0007-irgen-nil-receiver-typed-imp.patch` | swiftlang/swift | IRGen: on wasm, a message whose receiver may be nil selects a do-nothing IMP of the message's own type, which answers zero (the runtime's one nil IMP is `id (id, SEL)`, and WebAssembly traps on an indirect call of another type: SwiftUI-2048's release build) |
| `swift/0008-namelookup-wasm-ios-obsoleted-yields.patch` | swiftlang/swift | Name lookup: on wasm, a declaration obsoleted on iOS yields to one of the same name that is not, as it does on iOS past the obsoleting version (iOS availability is inactive on wasm: PerceptionCore's `Bindable` and SwiftUI's in EhPanda) |
| `swift/0009-sema-wasm-ibaction-arity.patch` | swiftlang/swift | Attribute checking: on wasm, an `@IBAction` method takes zero, one or two parameters, as on iOS (Clendar's parameterless actions were held to the macOS rule of exactly one) |
| `swift/0010-ast-importer-wasm-cgfloat-home.patch` | swiftlang/swift | Type checking and the Clang importer: CGFloat may also live in a module named `WebCGFloat`, the bottom module below the CoreGraphics and Foundation stand-ins on wasm, so Double and CGFloat convert implicitly (SE-0307), CGFloat bridges trivially and a C `CGFloat` typedef imports as the Swift struct (GRDB and PureSwiftUI clashed with CGFloat as a Double alias) |
| `swift/0011-irgen-wasm-inline-wide-enum-copies.patch` | swiftlang/swift | IRGen: on wasm, a loadable enum whose explosion is over 900 values is copied and consumed inline, not through an outlined helper that would take every value as a parameter (WebAssembly engines refuse a function of more than 1,000; Mlem's MlemMiddleware made helpers of 1,721 and 1,011, so the browser would not load the app) |
| `swift/0012-runtime-wasm-nserror-conformance-from-class.patch` | swiftlang/swift | Runtime: on wasm, an NSError stored in `any Error` as itself (not in the runtime's box) takes its `Error` and `Hashable` conformances from its own class. The runtime looked them up in the Foundation and ObjectiveC overlays by `dlsym`, which WebAssembly has neither of, and called through what came back (OldOS: `error._domain` on a thrown NSError trapped) |

Two more folders belong to the Linux build (`toolchain/linux`), and are applied after the two
scripts:

| Patch | Tree | What it does |
|---|---|---|
| `linux/swift-build.patch` | swiftlang/swift | build-script: no threads variant, tests or generated SDK; the released Foundation macros; a build directory of its own for the library with a 64-bit `Int` |
| `int64/swift-1-compiler.patch` | swiftlang/swift | The experimental feature `WideInt`: `Int` and `UInt` are 64 bits on a target with 32-bit pointers, while `Builtin.Word`, pointers, metadata and C's `size_t` stay 32. The importer, SILGen, IRGen and the optimizer convert between them. A build without the feature gets the same code as before |
| `int64/llvm-project-1-compiler.patch` | swiftlang/llvm-project | clang on wasm: fast enumeration's `NSUInteger` is the one the headers declare |
| `int64/swift-2-library.patch` | swiftlang/swift | The standard library and runtime under `WideInt` and `SWIFT_WIDE_INT` |
| `int64/swift-foundation-2-library.patch`, `int64/swift-experimental-string-processing-2-library.patch` | swiftlang/swift-foundation, swiftlang/swift-experimental-string-processing | The few places that take an `Int` for a pointer's width |

`build-sdks.sh` applies the `2-library` patches only after the ordinary library is built, so that
one comes from the same sources as the macOS SDK's.

What source code sees with the 64-bit `Int`: `unsafeBitCast` between a pointer and an `Int` stops
the program (`Int(bitPattern:)` works), a method that returns `Int` has the type encoding `q`, not
`l`, and a C function pointer or struct with `size_t` in it shows `UInt32`. The `Distributed`
module is not in its library.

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

### From 6.3.3 to 6.4.4 (December 2026)

- `swift/0006` (isolated deinit with no substitutions) is gone: 6.4 calls
  `swift_task_deinitOnExecutor` with an empty substitution map itself. The numbers of the
  others are kept, so 0006 is missing from the series.
- `swift/0002`: build-script renamed its WebAssembly products, so the hunks for
  `products/wasmstdlib.py` and `products/wasmswiftsdk.py` now patch `wasistdlib.py` and
  `wasiswiftsdk.py` (`WASIStdlib`, `WASISwiftSDK`, `test_wasistdlib`). The options are now
  `--build-wasi-stdlib` and `--skip-test-wasi-stdlib`, and the build directories
  `wasistdlib-<host>` and `wasiswiftsdk-<host>`.
- Every other hunk applies with no change of context beyond line offsets. The llvm-project
  patch applies to the new `CGObjCMac.cpp` as it is.
- `toolchain/apply-patches.py`: the `IRGenSIL.cpp` anchor read `Builder.IRBuilderBase::CreateCall`,
  which 6.3.3 already spelled `Builder.CreateCall` (the series had applied the change first, so
  the stale anchor never ran). swift-driver's `build-script-helper.py` was reformatted, so its
  two anchors were rewritten.
- The companions moved too: wasi-libc to wasi-sdk-31 (was 27) and WasmKit to 0.3.1 (was
  0.1.6); libxml2 stays at v2.11.5.
- The series has been checked only by applying it (`git am` onto `swift-6.4.4-RELEASE` of
  both trees, and both apply scripts on a fresh checkout). It has not been compiled yet.
