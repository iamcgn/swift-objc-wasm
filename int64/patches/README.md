# The 64-bit Int patches

Against swiftlang/swift at swift-6.4.4-RELEASE; `int64/steps/patch.sh` applies them.

- `swift-compiler.patch`: the experimental feature `WideInt` (Int and UInt are 64 bits on a target
  with 32-bit pointers; `Builtin.Word`, pointers, metadata and C's `size_t` stay 32) and what the
  importer, SILGen and IRGen need for it. Nothing changes without the feature.
- `swift-stdlib.patch`: the standard library and runtime under `WideInt` and `SWIFT_WIDE_INT`.
- `swift-build-script.patch`: how this directory's CI builds both libraries.
