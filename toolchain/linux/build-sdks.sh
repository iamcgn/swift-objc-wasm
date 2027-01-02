#!/usr/bin/env bash
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# Two Swift SDKs for a Linux x86_64 host from the compiler of build-compiler.sh:
#   swift-6.4.4-RELEASE_wasm-objc        what the macOS build ships, its library built from the
#                                        same sources (the 64-bit Int's changes come after it)
#   swift-6.4.4-RELEASE_wasm-objc-int64  the same with a 64-bit Int (patches/int64)
# Archives and their checksums go to $OUT (default build/linux).
set -euo pipefail
source "$(dirname "$0")/common.sh"
OUT=${OUT:-$HERE/build/linux}; mkdir -p "$OUT"
[ -n "$(stock_bundle)" ] || { echo "install the stock ${TAG}_wasm SDK first"; exit 1; }
WASI=$(stock_wasi)
# The standard library's patches again, for a compiler tree from an earlier run (`compiler_run`)
# made before the newest of them; an edit already in the tree is left as it is.
python3 "$HERE/toolchain/apply-stdlib-patches.py" "$SWIFT_SOURCE"
sdk() { # suffix, 1 for a 64-bit Int
  local name=${TAG}_wasm-objc$1 wide=$2 library=wasistdlib foundation=wasm32-unknown-wasip1
  export SWIFT_OBJC_WASM_RUNTIME="$HERE/runtime/build$1/install"
  CLANG="$STAGED/bin/clang" BUNDLE="$WASI" OUT="$HERE/runtime/build$1" WITH_OBJC=1 WIDE_INT=$wide "$HERE/runtime/build.sh"
  if [ "$wide" = 1 ]; then export SWIFT_WIDE_INT=1; library=wasiwideobjcstdlib; foundation+=-wideobjc; fi
  build_script --build-wasi-stdlib --skip-test-wasi-stdlib
  local bundle="$OUT/$name-linux-x86_64.artifactbundle"
  NAME=$name INT64=$wide HOST_OS=linux STOCK="$(stock_bundle)" OUT="$bundle" BUILD_ROOT="$BUILD_ROOT" STAGED="$STAGED" \
    STDLIB_INSTALL="$BUILD_ROOT/$library-linux-x86_64/lib/swift_static" OBJC_INSTALL="$SWIFT_OBJC_WASM_RUNTIME" \
    FOUNDATION_BUILD="$BUILD_ROOT/wasiswiftsdk-linux-x86_64/foundation/$foundation" \
    CLANG="$STAGED/bin/clang" SWIFT_SOURCE="$SWIFT_SOURCE" "$HERE/sdk/assemble-artifactbundle.sh"
  tar -C "$OUT" -czf "$bundle.tar.gz" "$(basename "$bundle")"
}
sdk "" 0
for p in swift swift-foundation swift-experimental-string-processing; do
  git -C "$SWIFT_SOURCE/$p" apply --check -R "$HERE/patches/int64/$p-2-library.patch" 2>/dev/null || git -C "$SWIFT_SOURCE/$p" apply "$HERE/patches/int64/$p-2-library.patch"
done
sdk -int64 1
(cd "$OUT" && sha256sum *.tar.gz | tee SHA256SUMS && ls -l *.tar.gz)
