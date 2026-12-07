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
exec ./swift/utils/build-script "${COMMON_ARGS[@]}" "$@"
