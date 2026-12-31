# The build-script arguments every step shares: assertions on, so a type the compiler mixes up
# stops the build instead of becoming a wrong program.
export CC=/usr/bin/clang CXX=/usr/bin/clang++
T=$S/build/b/toolchain-linux-x86_64
ARGS=(
  --release --assertions --build-subdir b --reconfigure
  --skip-build-benchmarks --skip-test-swift --skip-test-cmark --skip-build-compiler-rt
  --skip-early-swift-driver --build-swift-libexec=0 --skip-build-linux
  --build-swift-dynamic-stdlib=0 --build-swift-dynamic-sdk-overlay=0 --build-swift-static-stdlib=0 --build-swift-static-sdk-overlay=0
  --bootstrapping=hosttools
  --host-cc=/usr/bin/clang --host-cxx=/usr/bin/clang++
  --llvm-targets-to-build="X86;WebAssembly"
  --install-swift --install-llvm --install-prefix=/usr --install-destdir="$T"
  "--llvm-install-components=llvm-ar;llvm-nm;llvm-ranlib;llvm-objdump;llvm-objcopy;llvm-symbolizer;clang;clang-resource-headers;lld"
  "--swift-install-components=compiler;clang-builtin-headers;libexec;toolchain-tools;license"
  --extra-cmake-options="-DLLVM_PARALLEL_LINK_JOBS=1 -DSWIFT_PARALLEL_LINK_JOBS=1"
  --jobs 4
)
bs() { cd $S; timeout -k 60 $(left) ./swift/utils/build-script "${ARGS[@]}" "$@"; }
