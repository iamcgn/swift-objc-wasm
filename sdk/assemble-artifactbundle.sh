#!/usr/bin/env bash
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# Assemble the swift-6.4.4-RELEASE_wasm-objc Swift SDK artifactbundle from:
#   - the stock swift-6.4.4-RELEASE_wasm bundle (WASI.sdk, clang resource dir, layout)
#   - the wasm stdlib built with interop (STDLIB_INSTALL: a swift_static dir)
#   - FoundationEssentials & co. from the SDK-stage build dir (FOUNDATION_BUILD), if present
#   - libobjc-wasm (OBJC_INSTALL: lib/libobjc.a + include/objc, include/Block)
#   - libxml2 with HTML (LIBXML2_INSTALL, else built here by sdk/build-libxml2.sh) and the
#     `libxml2` module map from sdk/libxml2
#   - the staged host toolchain (STAGED: toolchain-macosx-arm64/usr from stage-toolchain.sh)
# HOST_OS=linux takes a toolchain staged on Linux (toolchain/linux). INT64=1 is the variant
# whose Swift Int is 64 bits wide (patches/int64); it has a NAME of its own.
set -euo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
VERSION=${VERSION:-6.4.4}
STOCK=${STOCK:-$HOME/.swiftpm/swift-sdks/swift-${VERSION}-RELEASE_wasm.artifactbundle}
OUT=${OUT:-$HERE/build/swift-${VERSION}-RELEASE_wasm-objc.artifactbundle}
BUILD_ROOT=${BUILD_ROOT:-$HOME/Development/swift-source/build/objc-wasm}
STDLIB_INSTALL=${STDLIB_INSTALL:-$BUILD_ROOT/wasistdlib-macosx-arm64/lib/swift_static}
FOUNDATION_BUILD=${FOUNDATION_BUILD:-$BUILD_ROOT/wasiswiftsdk-macosx-arm64/foundation/wasm32-unknown-wasip1}
OBJC_INSTALL=${OBJC_INSTALL:-$HERE/runtime/build/install}
STAGED=${STAGED:-$BUILD_ROOT/toolchain-macosx-arm64/usr}
NAME=${NAME:-swift-${VERSION}-RELEASE_wasm-objc}
HOST_OS=${HOST_OS:-macosx}
INT64=${INT64:-0}
STOCK_T="$STOCK/swift-${VERSION}-RELEASE_wasm/wasm32-unknown-wasip1"
T="$OUT/$NAME/wasm32-unknown-wasip1"
WASI_LIB="$T/swift.xctoolchain/usr/lib/swift_static/wasi"

[[ -d "$STDLIB_INSTALL/wasi" ]] || { echo "no stdlib at $STDLIB_INSTALL"; exit 1; }
[[ -f "$OBJC_INSTALL/lib/libobjc.a" ]] || { echo "no libobjc.a at $OBJC_INSTALL"; exit 1; }
[[ -x "$STAGED/bin/swift-frontend" ]] || { echo "no staged toolchain at $STAGED"; exit 1; }

if [[ -z "${LIBXML2_INSTALL:-}" ]]; then
  LIBXML2_INSTALL="$BUILD_ROOT/libxml2-wasm32-wasip1/install"
  BUILD_ROOT="$BUILD_ROOT" BUNDLE="$STOCK_T" OUT="$LIBXML2_INSTALL" \
    SWIFT_SOURCE="${SWIFT_SOURCE:-$(cd "$BUILD_ROOT/../.." && pwd)}" "$HERE/sdk/build-libxml2.sh"
fi

rm -rf "$OUT" && mkdir -p "$T/swift.xctoolchain/usr/lib/swift"
cp -R "$STOCK_T/WASI.sdk" "$T/"
cp -R "$STOCK_T/swift.xctoolchain/usr/lib/swift_static" "$T/swift.xctoolchain/usr/lib/"

# The WASI stdlib and shims from the interop build replace the stock ones. The stock
# Foundation/XCTest/Testing libraries were built against the non-interop stdlib: drop them.
rm -rf "$WASI_LIB" "$T/swift.xctoolchain/usr/lib/swift_static/shims"
cp -R "$STDLIB_INSTALL/wasi" "$WASI_LIB"
cp -R "$STDLIB_INSTALL/shims" "$T/swift.xctoolchain/usr/lib/swift_static/"

# FoundationEssentials and its support libraries from the SDK-stage build.
if [[ -d "$FOUNDATION_BUILD/lib" ]]; then
  for name in FoundationEssentials FoundationInternationalization _FoundationCollections; do
    rm -rf "$WASI_LIB/$name.swiftmodule"
    mkdir -p "$WASI_LIB/$name.swiftmodule"
    for ext in swiftmodule swiftdoc swiftinterface private.swiftinterface swiftsourceinfo; do
      [[ -f "$FOUNDATION_BUILD/swift/$name.$ext" ]] && cp "$FOUNDATION_BUILD/swift/$name.$ext" "$WASI_LIB/$name.swiftmodule/wasm32-unknown-wasip1.$ext"
    done
    [[ -f "$FOUNDATION_BUILD/lib/lib$name.a" ]] && cp "$FOUNDATION_BUILD/lib/lib$name.a" "$WASI_LIB/"
  done
  for name in _FoundationCShims _FoundationICU; do
    [[ -f "$FOUNDATION_BUILD/lib/lib$name.a" ]] && cp "$FOUNDATION_BUILD/lib/lib$name.a" "$WASI_LIB/"
  done
fi

# Objective-C runtime: headers in the sysroot, library on both link paths.
cp -R "$OBJC_INSTALL/include/objc" "$OBJC_INSTALL/include/Block" "$T/WASI.sdk/include/"
cp "$OBJC_INSTALL/include/Block.h" "$T/WASI.sdk/include/"
cp "$OBJC_INSTALL/lib/libobjc.a" "$WASI_LIB/"
cp "$OBJC_INSTALL/lib/libobjc.a" "$T/WASI.sdk/lib/wasm32-wasip1/"

# wasi-libc's emulated threads library, which the stock sysroot lacks: a C package that starts
# threads builds with -D_WASI_EMULATED_PTHREAD and links -lwasi-emulated-pthread (IceCubes' and
# EhPanda's). As wasi-libc's own, pthread_create reports EAGAIN, no thread being available on
# wasip1, and the caller takes its single-threaded path; the other pthread calls are libc.a's.
PTHREAD_LIB="$T/WASI.sdk/lib/wasm32-wasip1/libwasi-emulated-pthread.a"
if [[ ! -f "$PTHREAD_LIB" ]]; then
  E=$(mktemp -d)
  cat > "$E/pthread-emulated.c" <<'C'
#include <errno.h>
#include <pthread.h>
int pthread_create(pthread_t *restrict thread, const pthread_attr_t *restrict attr,
                   void *(*start)(void *), void *restrict arg) {
  (void)thread; (void)attr; (void)start; (void)arg;
  return EAGAIN;
}
C
  if "$STAGED/bin/llvm-nm" --defined-only "$T/WASI.sdk/lib/wasm32-wasip1/libc.a" 2>/dev/null | grep -q " T pthread_create$"; then
    # libc.a has its own: an empty library, so the link finds the name and takes libc's.
    "$STAGED/bin/llvm-ar" rcs "$PTHREAD_LIB"
  else
    "${CLANG:-$STAGED/bin/clang}" --target=wasm32-unknown-wasip1 --sysroot="$T/WASI.sdk" -D_WASI_EMULATED_PTHREAD -O2 \
      -c "$E/pthread-emulated.c" -o "$E/pthread-emulated.o"
    "$STAGED/bin/llvm-ar" rcs "$PTHREAD_LIB" "$E/pthread-emulated.o"
  fi
  ls -l "$PTHREAD_LIB"
  rm -rf "$E"
fi

# libxml2 with the HTML parser in place of the stock sysroot's (same version, built without
# HTML): headers in include/libxml, where their `#include <libxml/...>` lines resolve, and the
# `libxml2` module over them. A static library, linked only into apps that import libxml2.
rm -rf "$T/WASI.sdk/include/libxml2" "$T/WASI.sdk/include/libxml" \
  "$T/WASI.sdk/lib/wasm32-wasip1/libxml2.a" "$T/WASI.sdk/lib/wasm32-wasip1/pkgconfig/libxml-2.0.pc"
rm -rf "$T/WASI.sdk/lib/wasm32-wasip1/cmake"/libxml2-*
cp -R "$LIBXML2_INSTALL/include/libxml2/libxml" "$T/WASI.sdk/include/libxml"
mkdir -p "$T/WASI.sdk/include/libxml2"
cp "$HERE/sdk/libxml2/module.modulemap" "$T/WASI.sdk/include/libxml2/"
cp "$LIBXML2_INSTALL/lib/wasm32-wasip1/libxml2.a" "$T/WASI.sdk/lib/wasm32-wasip1/"
n=$(find "$T" -name libxml2.a | wc -l | tr -d ' ')
[[ "$n" == 1 ]] || { echo "expected one libxml2.a in the bundle, found $n"; exit 1; }

# Host tools and compiler libraries.
cp -R "$STAGED/bin" "$T/swift.xctoolchain/usr/"
cp -R "$STAGED/lib/swift/host" "$T/swift.xctoolchain/usr/lib/swift/"
cp -R "$STAGED/lib/clang" "$T/swift.xctoolchain/usr/lib/"
cp -R "$STAGED/lib/swift/$HOST_OS" "$T/swift.xctoolchain/usr/lib/swift/"   # the stock driver's dylibs
[[ ! -f "$STAGED/lib/libzstd.1.dylib" ]] || cp "$STAGED/lib/libzstd.1.dylib" "$T/swift.xctoolchain/usr/lib/"

# Bundle metadata.
cat > "$OUT/info.json" <<JSON
{
  "artifacts": {
    "$NAME": {
      "type": "swiftSDK",
      "version": "0.0.1",
      "variants": [ { "path": "$NAME/wasm32-unknown-wasip1/swift-sdk.json" } ]
    }
  },
  "schemaVersion": "1.0"
}
JSON
cp "$STOCK_T/swift-sdk.json" "$T/"
cp "$HERE/sdk/toolset.json" "$T/toolset.json"
if [[ "$INT64" == 1 ]]; then
  python3 - "$T/toolset.json" <<'PY'
import json, sys
path = sys.argv[1]; toolset = json.load(open(path))
toolset["swiftCompiler"]["extraCLIOptions"] += ["-enable-experimental-feature", "WideInt"]
for c in ("cCompiler", "cxxCompiler"): toolset[c]["extraCLIOptions"].append("-DSWIFT_WIDE_INT=1")
json.dump(toolset, open(path, "w"), indent=2)
PY
fi

# License and provenance at the bundle root (see THIRD_PARTY_NOTICES.md for what the
# bundle redistributes), and the exact sources this bundle was built from.
cp "$HERE/LICENSE.txt" "$HERE/NOTICE.txt" "$HERE/THIRD_PARTY_NOTICES.md" "$OUT/"
{
  echo "swift-objc-wasm $(git -C "$HERE" describe --tags --always --dirty 2>/dev/null) ($(git -C "$HERE" rev-parse HEAD 2>/dev/null))"
  echo "swift / llvm-project base: swift-6.4.4-RELEASE"
  echo "patch series sha256: $(cat "$HERE"/patches/*/*.patch | $(command -v shasum >/dev/null && echo 'shasum -a 256' || echo sha256sum) | cut -d' ' -f1)"
  echo "assembled: $(date -u +%Y-%m-%dT%H:%M:%SZ) on $(uname -m)-$(uname -s | tr '[:upper:]' '[:lower:]')"
} > "$OUT/VERSION"
echo "assembled $OUT"
ls "$WASI_LIB" | tr '\n' ' '; echo
