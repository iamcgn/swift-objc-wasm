# Type-checks Foundation against the library half that types.sh wrote.
set +e +o pipefail
cat > /w/fake/swiftc <<'W'
#!/usr/bin/env python3
import subprocess, sys, os, json
a = sys.argv[1:]
R = '/usr/bin/swiftc'
SKIP = ['-Xfrontend', '-experimental-skip-all-function-bodies', '-Xfrontend', '-experimental-allow-module-with-compiler-errors', '-Xfrontend', '-experimental-skip-non-exportable-decls'][:4]
def drop(a, flags, pairs):
    b, i = [], 0
    while i < len(a):
        if a[i] in flags: i += 1; continue
        if a[i] in pairs: i += 2; continue
        b.append(a[i]); i += 1
    return b
if not any('wasm32' in x for x in a): os.execv(R, [R, *a])
if '-c' in a or '-emit-module' in a or '-emit-library' in a or '-emit-object' in a:
    outs = [a[i+1] for i in range(len(a)-1) if a[i] == '-o']
    for i in range(len(a)-1):
        if a[i] == '-output-file-map' and os.path.exists(a[i+1]):
            for v in json.load(open(a[i+1])).values():
                outs += [p for k, p in v.items() if k in ('object', 'swift-dependencies', 'dependencies')]
    r = 0
    if '-c' in a:
        r = subprocess.call([R, *drop(a, ('-c', '-emit-module', '-incremental', '-emit-dependencies', '-parse-as-library_'), ('-o', '-emit-module-path', '-output-file-map', '-num-threads', '-emit-module-interface-path', '-emit-private-module-interface-path')), '-typecheck'])
    if '-emit-module' in a:
        m = drop(a, ('-c', '-incremental', '-emit-dependencies'), ('-output-file-map', '-num-threads') + (('-o',) if '-c' in a else ()))
        r2 = subprocess.call([R, *m, *SKIP], stderr=subprocess.DEVNULL if '-c' in a else None); r = r2 if '-c' not in a else r2
    for o in outs:
        os.makedirs(os.path.dirname(o) or '.', exist_ok=True)
        if not os.path.exists(o): open(o, 'w').close()
    sys.exit(r)
os.execv(R, [R, *a])
W
SDK=$(find / -maxdepth 12 -type d -name WASI.sdk -not -path "/proc/*" 2>/dev/null | head -1); CR=$(find $(dirname $SDK) -type d -path "*swift_static/clang" | head -1); echo "$SDK $CR"; find $(dirname $SDK) -iname "*xml2*" | head
cd $S; sed -i 's/|| defined(SWIFT_WIDE_INT)$//' swift-corelibs-foundation/Sources/CoreFoundation/include/CFBase.h
grep -rlE 'hasFeature\(WideInt\)' swift-corelibs-foundation/Sources swift-foundation/Sources | xargs -r sed -i 's/hasFeature(WideInt)/SWIFT_WIDE_INT/g'
F="-sdk $SDK -resource-dir ${PD:-/w/pre}/lib/swift -DSWIFT_WIDE_INT -Xcc -DSWIFT_WIDE_INT=1 $FX"; C="-resource-dir $CR -DSWIFT_WIDE_INT=1"
XI=$(find $(dirname $SDK) -type d -name libxml2 | head -1); XL=$(find $(dirname $SDK) -name libxml2.a | head -1)
cmake -G Ninja -S swift-corelibs-foundation -B ${FD:-/w/fnd} -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=WASI -DCMAKE_SYSTEM_PROCESSOR=wasm32 -DCMAKE_SYSROOT=$SDK \
 -DCMAKE_C_COMPILER=/usr/bin/clang -DCMAKE_CXX_COMPILER=/usr/bin/clang++ -DCMAKE_Swift_COMPILER=/w/fake/swiftc -DCMAKE_AR=/usr/bin/llvm-ar -DCMAKE_RANLIB=/usr/bin/llvm-ranlib \
 -DCMAKE_C_COMPILER_TARGET=wasm32-unknown-wasip1 -DCMAKE_CXX_COMPILER_TARGET=wasm32-unknown-wasip1 -DCMAKE_Swift_COMPILER_TARGET=wasm32-unknown-wasip1 \
 "-DCMAKE_Swift_FLAGS=$F" "-DCMAKE_C_FLAGS=$C" "-DCMAKE_CXX_FLAGS=$C -fno-exceptions" -DCMAKE_Swift_COMPILER_FORCED=TRUE -DCMAKE_C_COMPILER_FORCED=TRUE -DCMAKE_CXX_COMPILER_FORCED=TRUE \
 -DBUILD_SHARED_LIBS=FALSE -DFOUNDATION_BUILD_TOOLS=FALSE -D_SwiftCollections_SourceDIR=$S/swift-collections -D_SwiftFoundation_SourceDIR=$S/swift-foundation -D_SwiftFoundationICU_SourceDIR=$S/swift-foundation-icu \
 -DSwiftFoundation_MACRO=/usr/lib/swift/host/plugins -DCMAKE_PREFIX_PATH=$SDK -DCMAKE_LIBRARY_ARCHITECTURE=wasm32-wasip1 -DLIBXML2_INCLUDE_DIR=${XI:-/usr/include/libxml2} -DLIBXML2_LIBRARY=${XL:-/usr/lib/libxml2.a} > /w/logs/fnd-cmake.txt 2>&1 || { grep -A12 "CMake Error" /w/logs/fnd-cmake.txt | head -60; exit 1; }
timeout 1500 ninja -C ${FD:-/w/fnd} -k 0 $FT > /w/logs/fnd-ninja.txt 2>&1 || true; tail -3 /w/logs/fnd-ninja.txt | cut -c1-300; grep -E "error:|Assertion|FAILED|incompatible-pointer|-Wshorten|-Wint-conversion|-Wshift" /w/logs/fnd-ninja.txt | cut -c1-420 | grep -v '^ .*|' | awk '!s[$0]++' | head -500
