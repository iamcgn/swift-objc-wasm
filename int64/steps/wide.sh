# The wasm32 standard library whose Int is 64 bits wide.
source "$HERE/common.sh"
export SWIFT_WIDE_INT=1
bs --build-wasi-stdlib --skip-test-wasi-stdlib
