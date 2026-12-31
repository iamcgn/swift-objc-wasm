# The ordinary (32-bit Int) library with Objective-C interop, the one the current SDK ships,
# from the same compiler and sources: what a Linux build of today's SDK needs.
source "$HERE/common.sh"
STOCK=$(find / -maxdepth 11 -type d -path "*RELEASE_wasm.artifactbundle/*/wasm32-unknown-wasip1" -not -path "/proc/*" 2>/dev/null | head -1 || true)
CLANG=$T/usr/bin/clang BUNDLE=$STOCK OUT=/w/objc-plain WITH_OBJC=1 bash "$HERE/../runtime/build.sh"
unset SWIFT_WIDE_INT; export SWIFT_OBJC_WASM_RUNTIME=/w/objc-plain/install
bs --build-wasi-stdlib --skip-test-wasi-stdlib
