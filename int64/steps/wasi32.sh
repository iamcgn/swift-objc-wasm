# The stock wasm32 standard library, wasi-libc and Foundation, built with this compiler.
source "$HERE/common.sh"
bs --build-wasi-stdlib --skip-test-wasi-stdlib
