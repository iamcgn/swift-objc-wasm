# The same Swift program with the full library: the released 32-bit SDK, and the 64-bit Int one.
source "$HERE/common.sh"
W=/w/bench; mkdir -p $W; P=$S/build/b/wasiswiftsdk-linux-x86_64/Toolchains; SYS=$S/build/b/wasi-sysroot/wasm32-wasip1/sysroot
STOCK=$(find / -maxdepth 11 -type d -path "*RELEASE_wasm.artifactbundle/*/wasm32-unknown-wasip1" -not -path "/proc/*" 2>/dev/null | head -1 || true)
C=(-target wasm32-unknown-wasip1 -static-stdlib -wmo -parse-as-library -O -enable-experimental-feature Extern -Xclang-linker -mexec-model=reactor -Xlinker --export=bench "$HERE/probe/bench.swift")
/usr/bin/swiftc "${C[@]}" -sdk $STOCK/WASI.sdk -resource-dir $STOCK/swift.xctoolchain/usr/lib/swift_static -o $W/int32.wasm
$T/usr/bin/swiftc "${C[@]}" -enable-experimental-feature WideInt -sdk $SYS -resource-dir $P/wasm32-unknown-wasip1-wide/usr/lib/swift_static -o $W/int64.wasm
ls -l $W; cd $W; node "$HERE/probe/run.mjs" int32.wasm int64.wasm
export HOME=/root; mkdir -p /tmp/pw; cd /tmp/pw; [ -d node_modules/playwright ] || { npm init -y >/dev/null; npm install --no-audit --no-fund playwright >/dev/null 2>&1; npx playwright install --with-deps chromium firefox webkit > pw.log 2>&1 || tail -3 pw.log; }
for i in 1 2; do node "$HERE/probe/browsers.mjs" /tmp/pw $W/int32.wasm $W/int64.wasm; done
