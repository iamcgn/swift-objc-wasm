set -u; cd "$(dirname "$0")"; HERE_PROBE=$PWD; W=/tmp/w; mkdir -p $W
echo "== a whole Swift program for wasm64"
echo 'print(Int.max, 419320825566 as Int)' > $W/hi.swift
for t in wasm64-unknown-wasip1 wasm64-unknown-none-wasm; do echo "-- $t"; swiftc -target $t -c $W/hi.swift -o $W/hi.o 2>&1 | head -6; done
echo "== Embedded Swift, which brings its own generic library"
for a in 32 64; do
  clang -target wasm$a-unknown-none -O2 -DNEED_MULTI3 -mbulk-memory -c rt.c -o $W/rt$a.o || exit 1
  swiftc -target wasm$a-unknown-none-wasm -enable-experimental-feature Embedded -enable-experimental-feature Extern -wmo -parse-as-library -O -Xcc -mbulk-memory -c bench.swift -o $W/b$a.o 2>&1 | grep -v warning | head -20
  wasm-ld $( [ $a = 64 ] && echo -mwasm64 ) --no-entry --export=bench --gc-sections -z stack-size=1048576 $W/b$a.o $W/rt$a.o -o $W/embedded$a.wasm 2>&1 | head
done
ls -l $W/*.wasm; cd $W; node ${OLDPWD}/run.mjs embedded32.wasm embedded64.wasm
echo "== in browsers"; export HOME=/root; mkdir -p /tmp/pw && cd /tmp/pw && npm init -y >/dev/null && npm install --no-audit --no-fund playwright >/dev/null 2>&1
npx playwright install --with-deps chromium firefox webkit > pw.log 2>&1 || tail -3 pw.log
node "$HERE_PROBE/browsers.mjs" /tmp/pw $W/embedded32.wasm $W/embedded64.wasm
