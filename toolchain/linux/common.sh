# swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
# SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
# Shared configuration of the Linux (x86_64) build, which runs in the swift:6.4.4 container.
VERSION=${VERSION:-6.4.4}; TAG=swift-$VERSION-RELEASE
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SWIFT_SOURCE=${SWIFT_SOURCE:-$HOME/swift-source}
JOBS=${JOBS:-$(nproc)}
BUILD_SUBDIR=objc-wasm
BUILD_ROOT=$SWIFT_SOURCE/build/$BUILD_SUBDIR
STAGED=$BUILD_ROOT/toolchain-linux-x86_64/usr
export CC=/usr/bin/clang CXX=/usr/bin/clang++
# No assertions, like swift.org's release toolchains and the macOS build (toolchain/common.sh).
ARGS=(
  --release --no-assertions --build-subdir "$BUILD_SUBDIR" --reconfigure
  --skip-build-linux --skip-build-benchmarks --skip-test-swift --skip-test-cmark
  --skip-build-compiler-rt --skip-early-swift-driver --build-swift-libexec=0
  --build-swift-dynamic-stdlib=0 --build-swift-dynamic-sdk-overlay=0
  --build-swift-static-stdlib=0 --build-swift-static-sdk-overlay=0
  --bootstrapping=hosttools --host-cc="$CC" --host-cxx="$CXX"
  --llvm-targets-to-build="X86;WebAssembly"
  --install-llvm --install-prefix=/usr --install-destdir="$(dirname "$STAGED")"
  "--llvm-install-components=llvm-ar;llvm-nm;llvm-ranlib;llvm-objdump;llvm-objcopy;llvm-symbolizer;clang;clang-resource-headers;lld"
  --extra-cmake-options="-DLLVM_PARALLEL_LINK_JOBS=1 -DSWIFT_PARALLEL_LINK_JOBS=1"
  --jobs "$JOBS"
)
build_script() { (cd "$SWIFT_SOURCE" && ./swift/utils/build-script "${ARGS[@]}" "$@"); }
# The stock wasm SDK's artifactbundle, and its wasm32-unknown-wasip1 directory.
stock_bundle() { find "$HOME/.swiftpm" "$HOME/.config" /root/.swiftpm -maxdepth 4 -type d -name "$TAG"_wasm.artifactbundle 2>/dev/null | head -1 || true; }
stock_wasi() { echo "$(stock_bundle)/${TAG}_wasm/wasm32-unknown-wasip1"; }
