# The same Swift program with the full library: the released 32-bit SDK, and the 64-bit Int one.
command -v npm >/dev/null || apt-get install -y -qq --no-install-recommends npm >/dev/null 2>&1 || true
source "$HERE/common.sh"
W=/w/bench; mkdir -p $W; STOCK=$(find / -maxdepth 11 -type d -path "*RELEASE_wasm.artifactbundle/*/wasm32-unknown-wasip1" -not -path "/proc/*" 2>/dev/null | head -1 || true)
LIB64=${STOCK//RELEASE_wasm/RELEASE_wasm-int64}/swift.xctoolchain/usr/lib/swift_static; ls -d $LIB64
C=(-Xclang-linker -resource-dir -Xclang-linker $STOCK/swift.xctoolchain/usr/lib/swift_static/clang -target wasm32-unknown-wasip1 -static-stdlib -wmo -parse-as-library -O -enable-experimental-feature Extern -Xclang-linker -mexec-model=reactor -Xlinker --export=bench "$HERE/probe/bench.swift")
/usr/bin/swiftc "${C[@]}" -sdk $STOCK/WASI.sdk -resource-dir $STOCK/swift.xctoolchain/usr/lib/swift_static -o $W/int32.wasm
$T/usr/bin/swiftc "${C[@]}" -enable-experimental-feature WideInt -sdk $STOCK/WASI.sdk -resource-dir $LIB64 -o $W/int64.wasm
ls -l $W; cd $W; node "$HERE/probe/run.mjs" int32.wasm int64.wasm
export HOME=/root; mkdir -p /tmp/pw; cd /tmp/pw; [ -d node_modules/playwright ] || { npm init -y >/dev/null; npm install --no-audit --no-fund playwright >/dev/null 2>&1; npx playwright install --with-deps chromium firefox webkit > pw.log 2>&1 || tail -3 pw.log; }
for i in 1 2; do node "$HERE/probe/browsers.mjs" /tmp/pw $W/int32.wasm $W/int64.wasm; done
