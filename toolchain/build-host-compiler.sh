#!/usr/bin/env bash
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# Build and locally install the patched host (macOS arm64) swift-frontend + clang.
# No macOS stdlib, no benchmarks, link jobs capped for a 16 GB machine.
set -euo pipefail
source "$(dirname "$0")/common.sh"
cd "$SWIFT_SOURCE"
# The early swift-driver stage's CMake builds (llbuild and the rest) cache the sysroot and its
# implicit include directories from their first configure. One configured against another SDK
# (Xcode's newest, before the pin reached that stage) puts the pinned SDK's usr/include ahead
# of libc++, so configure those afresh.
early="$SWIFT_SOURCE/build/$BUILD_SUBDIR/earlyswiftdriver-macosx-arm64"
if [ -d "$early" ]; then
  find "$early" -name CMakeCache.txt -print0 | while IFS= read -r -d '' cache; do
    grep -q "^CMAKE_OSX_SYSROOT:[A-Z]*=$MACOS_SDK\$" "$cache" || { echo "Reconfiguring $(dirname "$cache") for $MACOS_SDK"; rm -rf "$(dirname "$cache")"; }
  done
fi
# A CMake cache keeps the SDK path it found at first configure (swift's SWIFT_SDK_OSX_PATH and
# SWIFT_COMPILER_SOURCES_SDK_FLAGS, for one). When Xcode updates, that SDK is gone; a cache that
# names a missing SDK, or that CMake could no longer parse, is removed so the next configure
# starts that build directory's cache afresh (its objects stay).
for cache in "$SWIFT_SOURCE/build/$BUILD_SUBDIR"/*/CMakeCache.txt; do
  [ -f "$cache" ] || continue
  # (grep finding nothing is the usual case, so it must not end the script under pipefail.)
  missing=$( { grep -o '/[^];:= "[]*/MacOSX[0-9.]*\.sdk' "$cache" || true; } | sort -u | while IFS= read -r sdk; do [ -d "$sdk" ] || echo "$sdk"; done)
  # CMake reads a run of // help lines and then expects an entry: a help block followed by a
  # blank line, a # line or the end of the file (an entry dropped from under its help) is a
  # parse error too, as is any other line without an =.
  broken=$(awk '{ sub(/^[ \t]+/, "") }
    /^\/\// { help = 1; next }
    help && !(/=/ && !/^#/) { bad = 1; exit }
    !help && $0 != "" && !/^#/ && !/=/ { bad = 1; exit }
    { help = 0 }
    END { if (bad || help) print "unparsable" }' "$cache")
  if [ -n "$missing" ] || [ -n "$broken" ]; then
    echo "Removing $cache (missing SDK: ${missing:-none}${broken:+; unparsable lines})"
    rm -f "$cache"
  fi
done
exec ./swift/utils/build-script "${COMMON_ARGS[@]}" "$@"
