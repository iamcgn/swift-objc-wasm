# A first look at the library half with the released compiler, which takes minutes: it doesn't
# know the feature, so a compilation condition stands in for it. Type errors are real; the code
# it makes would not be.
swift sdk list | grep -q wasm || for i in 1 2 3; do swift sdk install https://download.swift.org/swift-6.4.4-release/wasm-sdk/swift-6.4.4-RELEASE/swift-6.4.4-RELEASE_wasm.artifactbundle.tar.gz --checksum 01e9c7af493f398d545050d5279901fff0fd9f3d0bd2fb345fd5ea862063a734 && break; done || true
SDK=$(find / -maxdepth 12 -type d -name WASI.sdk -not -path "/proc/*" 2>/dev/null | head -1 || true); echo "sysroot $SDK"
cd $S
grep -rl 'hasFeature(WideInt)' swift/stdlib | xargs sed -i 's/hasFeature(WideInt)/SWIFT_WIDE_INT/g'
[ -d /w/pre-llvm ] || cmake -G Ninja -S llvm-project/llvm -B /w/pre-llvm -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=/usr/bin/clang -DCMAKE_CXX_COMPILER=/usr/bin/clang++ -DLLVM_ENABLE_ZLIB=FALSE -DLLVM_ENABLE_LIBXML2=FALSE -DLLVM_ENABLE_LIBEDIT=FALSE -DLLVM_ENABLE_TERMINFO=FALSE -DLLVM_TARGETS_TO_BUILD=WebAssembly > /w/logs/pre-llvm.txt 2>&1 || tail -20 /w/logs/pre-llvm.txt
B=/usr/bin
sed -i 's/__swift_int_t/__swift_intptr_t/g; s/__swift_uint_t/__swift_uintptr_t/g' swift/stdlib/public/SwiftShims/swift/shims/GlobalObjects.h swift/stdlib/public/stubs/GlobalObjects.cpp
cmake -G Ninja -S swift -B ${PD:-/w/pre} -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=$B/clang -DCMAKE_CXX_COMPILER=$B/clang++ -DCMAKE_Swift_COMPILER=$B/swiftc -DCMAKE_AR=$B/llvm-ar -DCMAKE_RANLIB=$B/llvm-ranlib \
 -DCMAKE_SYSTEM_NAME=WASI -DCMAKE_SYSTEM_PROCESSOR=wasm32 -DUNIX=TRUE -DSWIFT_STDLIB_BUILD_TYPE=Release -DSWIFT_BUILD_RUNTIME_WITH_HOST_COMPILER=TRUE \
 -DSWIFT_NATIVE_CLANG_TOOLS_PATH=$B -DSWIFT_NATIVE_SWIFT_TOOLS_PATH=$B -DSWIFT_NATIVE_LLVM_TOOLS_PATH=$B -DSWIFT_WASI_SYSROOT_PATH=$SDK \
 -DCMAKE_C_COMPILER_WORKS=TRUE -DCMAKE_CXX_COMPILER_WORKS=TRUE -DCMAKE_Swift_COMPILER_WORKS=TRUE -DLLVM_COMPILER_CHECKED=TRUE -DLLVM_DIR=/w/pre-llvm/lib/cmake/llvm \
 -DSWIFT_INCLUDE_TOOLS=FALSE -DSWIFT_INCLUDE_DOCS=FALSE -DSWIFT_INCLUDE_TESTS=FALSE -DSWIFT_BUILD_REMOTE_MIRROR=FALSE -DSWIFT_BUILD_SOURCEKIT=FALSE \
 -DSWIFT_PRIMARY_VARIANT_SDK=WASI -DSWIFT_PRIMARY_VARIANT_ARCH=wasm32 -DSWIFT_SDKS=WASI -DSWIFT_BUILD_STATIC_STDLIB=TRUE -DSWIFT_BUILD_DYNAMIC_STDLIB=FALSE -DSWIFT_BUILD_STATIC_SDK_OVERLAY=TRUE \
 -DSWIFT_STDLIB_INSTALL_ONLY_CLANG_RESOURCE_HEADERS=TRUE -DSWIFT_STDLIB_STABLE_ABI=TRUE -DSWIFT_STDLIB_TRACING=FALSE -DSWIFT_STDLIB_HAS_ASLR=FALSE -DSWIFT_STDLIB_INSTALL_PARENT_MODULE_FOR_SHIMS=FALSE \
 -DSWIFT_RUNTIME_CRASH_REPORTER_CLIENT=FALSE -DSWIFT_STDLIB_SINGLE_THREADED_CONCURRENCY=TRUE -DSWIFT_ENABLE_DISPATCH=FALSE -DSWIFT_STDLIB_SUPPORTS_BACKTRACE_REPORTING=FALSE -DSWIFT_STDLIB_HAS_DLADDR=FALSE \
 -DSWIFT_STDLIB_COMPACT_ABSOLUTE_FUNCTION_POINTER=TRUE -DSWIFT_ENABLE_EXPERIMENTAL_CONCURRENCY=TRUE -DSWIFT_ENABLE_EXPERIMENTAL_DISTRIBUTED=FALSE -DSWIFT_ENABLE_EXPERIMENTAL_STRING_PROCESSING=TRUE \
 -DSWIFT_PATH_TO_STRING_PROCESSING_SOURCE=$S/swift-experimental-string-processing -DSWIFT_ENABLE_EXPERIMENTAL_CXX_INTEROP=FALSE -DSWIFT_ENABLE_SYNCHRONIZATION=TRUE -DSWIFT_ENABLE_VOLATILE=TRUE -DSWIFT_ENABLE_EXPERIMENTAL_OBSERVATION=TRUE \
 -DSWIFT_ENABLE_EXPERIMENTAL_DIFFERENTIABLE_PROGRAMMING=TRUE -DSWIFT_SHOULD_BUILD_EMBEDDED_STDLIB=FALSE -DSWIFT_THREADING_PACKAGE=none \
 -DSWIFT_STDLIB_WIDE_INT=TRUE "${PX[@]}" "-DSWIFT_STDLIB_EXTRA_C_COMPILE_FLAGS=-DSWIFT_WIDE_INT=1" "-DSWIFT_STDLIB_EXTRA_SWIFT_COMPILE_FLAGS=-DSWIFT_WIDE_INT;-Xcc;-DSWIFT_WIDE_INT=1" > /w/logs/pre-cmake.txt 2>&1 || { grep -A8 "CMake Error" /w/logs/pre-cmake.txt | head -60; exit 1; }
timeout 3000 ninja -C ${PD:-/w/pre} -k 0 swiftCore-wasi-wasm32 > /w/logs/pre-ninja.txt 2>&1 || true; tail -3 /w/logs/pre-ninja.txt | cut -c1-300; grep -vE "warning:" /w/logs/pre-ninja.txt | grep -E "error:|Assertion|Stack dump|ninja:|^[0-9]+\." | cut -c1-420 | awk "!s[\$0]++" | head -400
