#!/usr/bin/env bash
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# Build libxml2.a for wasm32-unknown-wasip1 from the libxml2 checkout that update-checkout pins
# for swift-6.3.3-RELEASE (v2.11.5), with the options swift.org's wasm SDK uses plus the HTML
# parser and serializer, which Apple's SDK has and packages such as Kanna call
# (htmlReadMemory, htmlNodeDump). The library is static: wasm-ld takes it only into an app
# whose module map links "xml2" (the SDK's `libxml2` module), so other apps carry none of it.
#   CLANG    clang for wasm32 (default: the patched host build's)
#   BUNDLE   the stock Swift SDK's wasm32-unknown-wasip1 directory (WASI.sdk + clang resource dir)
#   SOURCE   the libxml2 sources (default: $SWIFT_SOURCE/libxml2, cloned at v2.11.5 if missing)
#   OUT      install prefix (default: $SWIFT_SOURCE/build/objc-wasm/libxml2-wasm32-wasip1/install)
set -euo pipefail
SWIFT_SOURCE=${SWIFT_SOURCE:-$HOME/Development/swift-source}
BUILD_ROOT=${BUILD_ROOT:-$SWIFT_SOURCE/build/objc-wasm}
CLANG=${CLANG:-$BUILD_ROOT/llvm-macosx-arm64/bin/clang}
TOOLBIN="$(dirname "$CLANG")"
BUNDLE=${BUNDLE:-$HOME/.swiftpm/swift-sdks/swift-6.3.3-RELEASE_wasm.artifactbundle/swift-6.3.3-RELEASE_wasm/wasm32-unknown-wasip1}
SOURCE=${SOURCE:-$SWIFT_SOURCE/libxml2}
WORK=${WORK:-$BUILD_ROOT/libxml2-wasm32-wasip1}
OUT=${OUT:-$WORK/install}
LIBXML2_TAG=v2.11.5

[[ -x "$CLANG" ]] || { echo "no clang at $CLANG"; exit 1; }
[[ -d "$BUNDLE/WASI.sdk" ]] || { echo "no WASI.sdk in $BUNDLE"; exit 1; }
if [[ ! -f "$SOURCE/CMakeLists.txt" ]]; then
  git clone --depth 1 --branch "$LIBXML2_TAG" https://github.com/GNOME/libxml2 "$SOURCE"
fi
version=$(git -C "$SOURCE" describe --tags --exact-match 2>/dev/null || echo unknown)
[[ "$version" == "$LIBXML2_TAG" ]] || echo "note: $SOURCE is at $version, not $LIBXML2_TAG"

flags="-resource-dir $BUNDLE/swift.xctoolchain/usr/lib/swift_static/clang"
rm -rf "$WORK/build" "$OUT"
cmake -G Ninja -S "$SOURCE" -B "$WORK/build" \
  -DCMAKE_SYSTEM_NAME=WASI -DCMAKE_SYSTEM_PROCESSOR=wasm32 \
  -DCMAKE_C_COMPILER="$CLANG" -DCMAKE_C_COMPILER_TARGET=wasm32-unknown-wasip1 \
  -DCMAKE_SYSROOT="$BUNDLE/WASI.sdk" -DCMAKE_C_FLAGS="$flags" \
  -DCMAKE_AR="$TOOLBIN/llvm-ar" -DCMAKE_RANLIB="$TOOLBIN/llvm-ranlib" \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF \
  -DCMAKE_INSTALL_LIBDIR=lib/wasm32-wasip1 \
  -DLIBXML2_WITH_HTML=ON -DLIBXML2_WITH_OUTPUT=ON -DLIBXML2_WITH_PUSH=ON \
  -DLIBXML2_WITH_REGEXPS=ON -DLIBXML2_WITH_TREE=ON -DLIBXML2_WITH_VALID=ON -DLIBXML2_WITH_XPATH=ON \
  -DLIBXML2_WITH_C14N=OFF -DLIBXML2_WITH_CATALOG=OFF -DLIBXML2_WITH_DEBUG=OFF -DLIBXML2_WITH_FTP=OFF \
  -DLIBXML2_WITH_HTTP=OFF -DLIBXML2_WITH_ICONV=OFF -DLIBXML2_WITH_ICU=OFF -DLIBXML2_WITH_ISO8859X=OFF \
  -DLIBXML2_WITH_LEGACY=OFF -DLIBXML2_WITH_LZMA=OFF -DLIBXML2_WITH_MEM_DEBUG=OFF \
  -DLIBXML2_WITH_MODULES=OFF -DLIBXML2_WITH_PATTERN=OFF -DLIBXML2_WITH_PROGRAMS=OFF \
  -DLIBXML2_WITH_PYTHON=OFF -DLIBXML2_WITH_READER=OFF -DLIBXML2_WITH_RUN_DEBUG=OFF \
  -DLIBXML2_WITH_SAX1=OFF -DLIBXML2_WITH_SCHEMAS=OFF -DLIBXML2_WITH_SCHEMATRON=OFF \
  -DLIBXML2_WITH_TESTS=OFF -DLIBXML2_WITH_THREADS=OFF -DLIBXML2_WITH_THREAD_ALLOC=OFF \
  -DHAVE_PTHREAD_H=FALSE -DLIBXML2_WITH_WRITER=OFF -DLIBXML2_WITH_XINCLUDE=OFF \
  -DLIBXML2_WITH_XPTR=OFF -DLIBXML2_WITH_ZLIB=OFF
cmake --build "$WORK/build"
# The install prefix given here, not at configure time: a configured "/" makes GNUInstallDirs
# put everything under usr/.
DESTDIR="$OUT" cmake --install "$WORK/build" --prefix / --component development
[[ -f "$OUT/lib/wasm32-wasip1/libxml2.a" ]] || { echo "no libxml2.a in $OUT"; exit 1; }
grep -q '#define LIBXML_HTML_ENABLED' "$OUT/include/libxml2/libxml/xmlversion.h" || { echo "libxml2 built without HTML"; exit 1; }
echo "built $OUT/lib/wasm32-wasip1/libxml2.a ($version)"
