# int64/tests with this compiler: the ordinary wasm32 library, the 64-bit Int one, and Linux.
source "$HERE/common.sh"
W=/w/test; mkdir -p $W; cd "$HERE/tests"
P=$S/build/b/wasiswiftsdk-linux-x86_64/Toolchains; SYS=$S/build/b/wasi-sysroot/wasm32-wasip1/sysroot
R=${R:-$P/wasm32-unknown-wasip1-wide/usr/lib/swift_static}
[ -d $R/wasi ] || R=$S/build/b/wasiwidestdlib-linux-x86_64/lib/swift_static
STOCK=$(find / -maxdepth 11 -type d -path "*RELEASE_wasm.artifactbundle/*/wasm32-unknown-wasip1" -not -path "/proc/*" 2>/dev/null | head -1 || true)
[ -n "$STOCK" ] || { for i in 1 2 3; do swift sdk install https://download.swift.org/swift-6.4.4-release/wasm-sdk/swift-6.4.4-RELEASE/swift-6.4.4-RELEASE_wasm.artifactbundle.tar.gz --checksum 01e9c7af493f398d545050d5279901fff0fd9f3d0bd2fb345fd5ea862063a734 && break; done
  STOCK=$(find / -maxdepth 11 -type d -path "*RELEASE_wasm.artifactbundle/*/wasm32-unknown-wasip1" -not -path "/proc/*" 2>/dev/null | head -1 || true); }
# The library beside the released SDK's clang resources (its builtins library), without -lobjc.
RES=$W/res; mkdir -p $RES; cp -R $R/wasi $R/shims $RES/; [ -e $RES/clang ] || cp -R $STOCK/swift.xctoolchain/usr/lib/swift_static/clang $RES/clang
sed -i '/^-lobjc$/d' $RES/wasi/static-executable-args.lnk; R=$RES; [ -d $SYS/include ] || SYS=$STOCK/WASI.sdk
echo "sysroot $SYS library $R"
wide() { $T/usr/bin/swiftc -target wasm32-unknown-wasip1 -sdk $SYS -resource-dir $R -static-stdlib -swift-version 5 -Xclang-linker -resource-dir -Xclang-linker $RES/clang -enable-experimental-feature WideInt "$@"; }
swiftc -swift-version 5 -parse-as-library core.swift -o $W/core-linux 2>/dev/null; $W/core-linux > $W/linux.txt || true
ok=0
for o in -Onone -O -Osize; do
  wide $o -parse-as-library core.swift -o $W/core$o.wasm > $W/build.txt 2>&1 || { grep -E 'error|undefined|mismatch|>>>|Assert|^[0-9]+\.' $W/build.txt | head -60; ok=1; continue; }
  grep -E "signature mismatch|warning: .*wasm-ld|>>>" $W/build.txt | head -40 || true
  node wasi.mjs $W/core$o.wasm > $W/wide$o.txt 2> $W/err$o.txt || { echo "exit $?"; tail -30 $W/err$o.txt; ok=1; }
  if diff $W/linux.txt $W/wide$o.txt > $W/diff$o.txt; then echo "$o: same as Linux ($(wc -l < $W/linux.txt) lines)"; else echo "$o: DIFFERENT"; cut -c1-500 $W/diff$o.txt | head -60; ok=1; fi
done
wide -O trap.swift -o $W/trap.wasm || { echo "trap.swift does not build"; exit 1; }
for a in add mul narrow index allocate advance; do if node wasi.mjs $W/trap.wasm $a > $W/o.txt 2>&1; then echo "$a: NO TRAP $(cat $W/o.txt)"; ok=1; else echo "$a: traps: $(grep -m1 -E "Fatal|error" $W/o.txt)"; fi; done
node wasi.mjs $W/trap.wasm fine
exit $ok
