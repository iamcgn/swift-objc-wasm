#!/usr/bin/env bash
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# The patched swift-frontend and clang for Linux x86_64: the release's sources, this repository's
# patches and the compiler half of the 64-bit Int's (patches/int64), built and staged as an
# installed toolchain. About two and a half hours on four cores.
set -euo pipefail
source "$(dirname "$0")/common.sh"
mkdir -p "$SWIFT_SOURCE"; cd "$SWIFT_SOURCE"
if [ ! -d swift ]; then
  get() { git clone -q --depth 1 --branch "$2" "https://github.com/$3" "$1"; }
  get swift "$TAG" swiftlang/swift
  get cmark "$TAG" swiftlang/swift-cmark
  for r in llvm-project swift-syntax swift-experimental-string-processing swift-corelibs-foundation swift-foundation swift-foundation-icu \
    swift-testing swift-corelibs-libdispatch swift-corelibs-blocksruntime swift-driver; do get $r "$TAG" swiftlang/$r; done
  pinned() { python3 -c "import json,sys; print(json.load(open('swift/utils/update_checkout/update-checkout-config.json'))['branch-schemes']['release/${VERSION%.*}.x']['repos'][sys.argv[1]])" "$1"; }
  get wasi-libc "$(pinned wasi-libc)" WebAssembly/wasi-libc
  get libxml2 "$(pinned libxml2)" GNOME/libxml2
  get swift-collections "$(pinned swift-collections)" apple/swift-collections
  get swift-argument-parser "$(pinned swift-argument-parser)" apple/swift-argument-parser
  python3 "$HERE/toolchain/apply-patches.py" "$SWIFT_SOURCE"
  python3 "$HERE/toolchain/apply-stdlib-patches.py" "$SWIFT_SOURCE"
  git -C swift apply "$HERE/patches/linux/swift-build.patch" "$HERE/patches/int64/swift-1-compiler.patch"
  git -C llvm-project apply "$HERE/patches/int64/llvm-project-1-compiler.patch"
fi
build_script
# Put together as an installed toolchain has them. (The install targets would also build the
# Linux standard library, which nothing here needs.)
O=$BUILD_ROOT/swift-linux-x86_64; mkdir -p "$STAGED/bin" "$STAGED/lib/swift/linux"
cp "$O/bin/swift-frontend" "$STAGED/bin/"
for alias in swift swift-autolink-extract swift-symbolgraph-extract swift-api-extract swift-cache-tool swift-api-digester swift-synthesize-interface; do ln -f "$STAGED/bin/swift-frontend" "$STAGED/bin/$alias"; done
cp /usr/bin/swift-driver "$STAGED/bin/"; ln -f "$STAGED/bin/swift-driver" "$STAGED/bin/swiftc"
cp -R "$O/lib/swift/host" "$STAGED/lib/swift/"
mkdir -p "$STAGED/lib/swift/host/plugins"; cp -Rn /usr/lib/swift/host/plugins/. "$STAGED/lib/swift/host/plugins/" || true
# The compiler and the driver are Swift programs too: the released toolchain's Linux runtime.
cp /usr/lib/swift/linux/*.so "$STAGED/lib/swift/linux/"
ln -sfn "../clang/$(basename "$(ls -d "$STAGED"/lib/clang/* | head -1)")" "$STAGED/lib/swift/clang"
find "$STAGED/bin" "$STAGED/lib/swift/host" -type f -exec strip --strip-unneeded {} + 2>/dev/null || true
"$STAGED/bin/swiftc" --version; du -sh "$STAGED"
