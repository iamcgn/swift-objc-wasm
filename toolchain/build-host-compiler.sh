#!/usr/bin/env bash
# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# Build and locally install the patched host (macOS arm64) swift-frontend + clang.
# No macOS stdlib, no benchmarks, link jobs capped for a 16 GB machine.
set -euo pipefail
source "$(dirname "$0")/common.sh"
cd "$SWIFT_SOURCE"
# The early swift-driver stage builds llbuild with CMake through SwiftPM, outside the CMake
# options above; CMake takes its default sysroot from SDKROOT, so pin it there too. Without it
# that stage picks Xcode's newest macOS SDK, whose libc++ these LLVM sources do not compile with.
export SDKROOT="$MACOS_SDK"
exec ./swift/utils/build-script "${COMMON_ARGS[@]}" "$@"
