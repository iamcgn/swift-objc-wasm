# swift-objc-wasm

An Objective-C runtime for WebAssembly (`libobjc-wasm`) that implements Apple's objc4 ABI,
plus the small compiler and standard-library patches and the SDK packaging needed to build
Swift for `wasm32-unknown-wasip1` with `-enable-objc-interop`: `@objc`, `#selector`,
`NSObject`, `perform(_:)`, `@objc protocol`, `@objc enum`, blocks.

Why: [swiftui-web](https://github.com/iamcgn/swiftui-web) builds unmodified upstream iOS apps
for the browser, and some of those apps start from a `UIApplicationDelegate` that uses
selectors. On Darwin every Swift class is an Objective-C class; this project keeps that model
on wasm instead of inventing a foreign-class one. The design, the alternatives considered
(GNUstep's libobjc2 among them) and the full plan are in [PLAN.md](PLAN.md).

## How it works

- **Compilers emit objc4-format metadata on wasm.** clang already does for ELF; two small
  patches (`patches/`) let it and Swift's IRGen do the same for wasm, keep the metadata
  through `wasm-ld --gc-sections` via `llvm.used`, and replace `objc_msgSend` (a variadic
  trampoline wasm cannot express) with `imp = objc_msgLookup(receiver, sel); imp(...)`.
- **libobjc-wasm** (`runtime/`, C with a few Objective-C files) loads that metadata from the
  `__start_`/`__stop_` section symbols, realizes classes, categories and protocols, and
  provides dispatch with per-class caches, reference counting (forwarding to `swift_retain`
  for Swift classes), weak references, associated objects, autorelease pools, a typed
  `performSelector`, and a Foundation-lite: the `NSObject` root class, `NSString` for
  `@""` literals and `description`, `NSNull`, and the few CoreFoundation entry points the
  Swift runtime calls. Single-threaded, static linking only, no exceptions, no tagged
  pointers.
- **The Swift standard library is rebuilt for WASI with interop on**, with a port of the
  historical `ObjectiveC` overlay (`ObjCBool`, `Selector`, `NSZone`, `autoreleasepool`).
- **The result is a Swift SDK artifactbundle**, `swift-6.4.4-RELEASE_wasm-objc`, usable with
  `swift build --swift-sdk swift-6.4.4-RELEASE_wasm-objc` from a stock swiftly toolchain of
  the same version. It ships the patched compilers (macOS arm64 host), the interop stdlib,
  FoundationEssentials and its support libraries, and libobjc. It does not ship corelibs
  Foundation, CoreFoundation, XCTest or Swift Testing (see Limits).
- **libxml2 with its HTML parser**, as Apple's SDK has it: `import libxml2` works with no
  package or system library target (Kanna and other libxml2 wrappers). `sdk/build-libxml2.sh`
  builds the version swift.org's wasm SDK pins (v2.11.5) with the same options plus HTML, in
  place of that SDK's build without HTML. It is a static library that only a module importing
  `libxml2` links (`link "xml2"` in `sdk/libxml2/module.modulemap`), so other apps carry none of
  it; `tests/e2e/run.sh` checks both.

## Status (2026-10-15)

Working end to end on macOS arm64: the SDK builds and runs `tests/e2e/*` on WasmKit, and
swiftui-web's acceptance case, the unmodified SwiftUI-2048 app (`@UIApplicationMain`,
`@objc func newGame`, `#selector`, `UIKeyCommand`), runs in Chromium with ⌘N starting a new
game (five consecutive probe passes against the SDK as assembled here; swiftui-web branch
`objc-runtime-wasm`, decision 0023).

Verified on the same date, with the commands under Verify below:

| Check | Outcome |
|---|---|
| `runtime/tests/run.sh` (C) and with `WITH_OBJC=1` (Objective-C) | pass |
| `tests/e2e/run.sh` (ObjCBasics, ObjCMore, EssentialsSmoke; BridgingNegative must not compile) | pass, XFAIL as documented |
| `tests/compiler-checks.sh`: patched compilers emit the same IR as the stock toolchain with interop off (`llvm-diff`, `-O` and `-Onone`) | identical |
| `tests/compiler-checks.sh`: Darwin `swift/test/IRGen/objc_*` lit with the patched frontend | 60 passed, 1 expected failure, 25 unsupported on macOS arm64 |
| Line-by-line comparison of the runtime sources and headers against objc4 (local scan, not in the repo) | 0 verbatim objc4 comment lines |
| `tests/bundle-portability.sh` (added for v0.1.1: the v0.1.0 asset's `swiftc` loaded dylibs by absolute paths into the build machine, and the LLVM tools loaded Homebrew's zstd) | pass |
| swiftui-web (branch `objc-runtime-wasm` at fbb333cf): SwiftUI-2048 bundle built with the SDK assembled from commit 828cbce, the four upstream pins verified unchanged, `Playwright/2048-probe.mjs` three consecutive runs | bundle and pins OK; 3/3 `full_app_pass` (launch, swipes, ⌘N) |

The bundle's `ObjectiveC` overlay binary was compiled before the overlay source gained its restored license header (a comment-only change); the next stdlib build picks it up. The shipped `libswiftCore.a` defines `OBJC_CLASS_$__TtCs12_SwiftObject` and its metaclass.
The `Swift.swiftinterface` flag line carries `-disable-objc-interop` (from the stdlib's
CMake) before this project's `-enable-objc-interop`; the last one wins.

## Limits

- No bridging of `String`, `Array`, `Dictionary` or `Error` to Foundation classes:
  `String as NSString` is a compile error. Planned next (v1.5): `String` bridging in
  swiftui-web's WebFoundation over the runtime's `NSString`.
- No corelibs Foundation, CoreFoundation, XCTest or Swift Testing in the SDK; test suites run
  on the stock SDK. The eventual direction is corelibs Foundation rebuilt with interop on.
- No Objective-C exceptions (`@throw` aborts), no tagged pointers or non-pointer isa, no KVO,
  KVC or `NSInvocation`, no `objc_msgSend` callable from C or JavaScript, no dynamic
  libraries, no threads.
- `NSObject.description` overrides from Swift need `NSString`, which the Foundation-lite
  only provides for literals and `UTF8String`.
- Host toolset for macOS arm64 only. The toolset passes `-validate-tbd-against-ir=none`
  (TBDGen knows no Objective-C class symbols off Mach-O),
  `-disable-objc-attr-requires-foundation-module`, `-disable-ast-verifier` and `-Xllvm
  -type-lowering-disable-verification`. The compiler is built without assertions, like
  swift.org's release toolchains, so Swift 6.3.3's debug-only self-checks (the SIL verifier, the
  mangling round-trip check) don't run; an assertions build aborts on some app code that release
  compilers build, such as The Composable Architecture's `@ObservableState` inits and SwiftData's
  `#Predicate` inside `@Query`. The two flags keep a local assertions build past the AST
  verifier's closure discriminator check (`LocalDiscriminator is set multiple times`) and
  SILGen's `verifyLexicalLowering`.

## Requirements to build

- macOS on Apple silicon with Xcode 27 and its macOS 27 SDK (Swift 6.4.4's LLVM builds against
  it; verified 2026-12-22 with Xcode 27.2). `MACOS_SDK` overrides the SDK.
- [swiftly](https://www.swift.org/install/) with Swift 6.4.4 and the stock
  `swift-6.4.4-RELEASE_wasm` SDK installed (`swift sdk list`).
- `cmake`, `ninja`, `python3`, `git`; 16 GB RAM is enough with the link-job caps in
  `toolchain/common.sh`; about 60 GB of disk for the checkout and build.
- The host compiler build takes 2 to 4 hours; the wasm stdlib about 30 minutes.

## Build

```sh
toolchain/checkout.sh                       # clone swiftlang/swift + companions at swift-6.4.4-RELEASE
toolchain/apply-patches.py                  # compiler patches (clang + swift), idempotent
toolchain/apply-stdlib-patches.py           # stdlib/runtime/build patches, idempotent
toolchain/build-host-compiler.sh            # patched swift-frontend + clang
toolchain/stage-toolchain.sh                # a unified usr/bin + usr/lib for the SDK
CLANG=$SWIFT_SOURCE/build/objc-wasm/llvm-macosx-arm64/bin/clang WITH_OBJC=1 runtime/build.sh
toolchain/build-wasm-stdlib.sh              # wasm stdlib + FoundationEssentials with interop
sdk/assemble-artifactbundle.sh && swift sdk install build/swift-6.4.4-RELEASE_wasm-objc.artifactbundle
```

`SWIFT_SOURCE` defaults to `~/Development/swift-source`.

### For Linux hosts, and with a 64-bit Int

`toolchain/linux` builds the SDK for a Linux x86_64 host in the `swift:6.4.4` container
(`.github/workflows/linux-sdk.yml`: about two and a half hours for the compiler, then the
libraries, then the checks from the release archives in a clean container). It makes two:

- `swift-6.4.4-RELEASE_wasm-objc`, the SDK above, its library built from the same sources;
- `swift-6.4.4-RELEASE_wasm-objc-int64`, whose Swift `Int` and `UInt` are 64 bits wide, as on a
  phone, over the same 32-bit memory. An app chooses it when it builds, for numbers over
  2,147,483,647. `NSInteger` and `CFIndex` follow `Int`; pointers, `size_t` and C's `long` stay 32
  bits. `patches/README.md` says how, `tests/int64` checks it.

```sh
toolchain/linux/apt.sh && toolchain/linux/install-sdk.sh <the stock wasm SDK's URL> <its checksum>
toolchain/linux/build-compiler.sh && toolchain/linux/build-sdks.sh   # archives in build/linux
```

Their releases are tagged `linux-*`.

## Install a release

Needs the swiftly `6.3.3` toolchain on macOS arm64; the bundle brings its own patched
compilers.

```sh
swift sdk install https://github.com/iamcgn/swift-objc-wasm/releases/download/v0.1.1/swift-6.3.3-RELEASE_wasm-objc.artifactbundle.tar.gz \
  --checksum d493aecef947d8a8a4d224264ace14d28a423677d949bcd756838c3080638328
swift build --swift-sdk swift-6.3.3-RELEASE_wasm-objc
```

The bundle (659 MB compressed) was assembled from the `v0.1.1` sources; its `VERSION` file
names the commit and the patch-series checksum. Each release's notes carry the asset's checksum.
`include/objc/ObjectiveC.apinotes` (Swift sees the runtime's NSObject `description` as
`__description`) is newer than v0.1.1 and not in its bundle; the next release carries it, and
swiftui-web's CI adds it to the installed v0.1.1 SDK until then. v0.1.0's asset ran only on the machine that built it (see its release notes); v0.1.1 is the first
one checked with `tests/bundle-portability.sh`, and swiftui-web's CI installs it on a GitHub
macOS runner.

## Verify

```sh
CLANG=... runtime/tests/run.sh              # runtime tests on WasmKit (C)
CLANG=... WITH_OBJC=1 runtime/tests/run.sh  # and Objective-C
tests/e2e/run.sh                            # Swift end-to-end packages on WasmKit
tests/compiler-checks.sh                    # baseline IR vs stock toolchain + Darwin IRGen objc_* lit
tests/bundle-portability.sh                 # the assembled bundle loads nothing from outside itself or macOS
```

`tests/e2e/run.sh` expects WasmKit from the swiftly toolchain (`WASMKIT=` to override).

## Layout

- `runtime/`   libobjc-wasm: objc4-ABI runtime, NSObject, Foundation-lite, blocks runtime, overlay, tests
- `patches/`   `git format-patch` series against `swift-6.4.4-RELEASE` for swiftlang/swift and swiftlang/llvm-project ([patches/README.md](patches/README.md))
- `toolchain/` checkout and build scripts (host compiler + wasm stdlib with interop)
- `sdk/`       assembly of the `swift-6.4.4-RELEASE_wasm-objc` Swift SDK artifactbundle
- `tests/`     link-level experiments, end-to-end SwiftPM packages, compiler and provenance checks

## Reporting problems

Open an issue with the output of the failing command from Verify, `swift --version`, and
`swift sdk list`. Problems in apps built with the SDK through swiftui-web belong in that
repository.

## License

Apache License 2.0 with the Runtime Library Exception (`LICENSE.txt`, `NOTICE.txt`), so
apps that link libobjc-wasm need not carry attribution. The third-party files in this
repository and the components the SDK bundle redistributes are listed with their licenses
in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). libobjc-wasm implements the ABI and
public API of Apple's objc4 for compatibility and contains no objc4 code. Apple, Objective-C
and Swift are trademarks of Apple Inc.; this project is not affiliated with or endorsed by
Apple.
