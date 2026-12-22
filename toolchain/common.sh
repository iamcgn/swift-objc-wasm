# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# Shared configuration for the host compiler and wasm stdlib builds.
SWIFT_SOURCE=${SWIFT_SOURCE:-$HOME/Development/swift-source}
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
# Swift 6.4.4's LLVM builds against Xcode 27's macOS 27 SDK (6.3.3's did not, and was pinned
# to the Command Line Tools' MacOSX26 SDK). MACOS_SDK still overrides (xcrun --sdk ignores
# SDKROOT, so the choice is handed to CMake).
MACOS_SDK=${MACOS_SDK:-$(xcrun --sdk macosx --show-sdk-path)}
export SWIFT_BUILD_MACOS_SYSROOT="$MACOS_SDK"
JOBS=${JOBS:-6}
BUILD_SUBDIR=objc-wasm
TOOLCHAIN_DESTDIR="$SWIFT_SOURCE/build/$BUILD_SUBDIR/toolchain-macosx-arm64"
# No assertions, like swift.org's release toolchains: an assertions build also runs Swift's
# debug-only self-checks (the SIL memory-lifetime verifier, the mangling round-trip check in
# Mangler::finalize), which abort on app code that release compilers build (The Composable
# Architecture's @ObservableState inits, SwiftData's #Predicate inside @Query).
COMMON_ARGS=(
  --release --no-assertions --build-subdir "$BUILD_SUBDIR"
  --skip-ios --skip-tvos --skip-watchos --skip-xros --skip-build-osx --skip-build-benchmarks
  --skip-test-swift --skip-test-cmark --skip-build-compiler-rt --build-swift-libexec=0 --reconfigure
  --build-swift-dynamic-stdlib=0 --build-swift-dynamic-sdk-overlay=0
  --build-swift-static-stdlib=0 --build-swift-static-sdk-overlay=0
  --llvm-targets-to-build="AArch64;X86;WebAssembly"
  # The host tools are staged into $TOOLCHAIN_DESTDIR/usr by stage-toolchain.sh (the
  # install targets would also build the macOS clang overlays).
  --install-prefix=/usr --install-destdir="$TOOLCHAIN_DESTDIR"
  --extra-cmake-options="-DLLVM_PARALLEL_LINK_JOBS=1 -DSWIFT_PARALLEL_LINK_JOBS=1 -DCMAKE_OSX_SYSROOT:PATH=$MACOS_SDK"
  --jobs "$JOBS"
)
