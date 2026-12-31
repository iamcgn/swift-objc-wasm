# The 64-bit Int library with Objective-C interop: libobjc first, then the library and Foundation.
source "$HERE/common.sh"
STOCK=$(find / -maxdepth 11 -type d -path "*RELEASE_wasm.artifactbundle/*/wasm32-unknown-wasip1" -not -path "/proc/*" 2>/dev/null | head -1 || true)
CLANG=$T/usr/bin/clang BUNDLE=$STOCK OUT=/w/objc-wide WITH_OBJC=1 WIDE_INT=1 bash "$HERE/../runtime/build.sh"
export SWIFT_WIDE_INT=1 SWIFT_OBJC_WASM_RUNTIME=/w/objc-wide/install
bs --build-wasi-stdlib --skip-test-wasi-stdlib
