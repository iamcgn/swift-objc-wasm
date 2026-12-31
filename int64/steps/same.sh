# A build that doesn't ask for a 64-bit Int gets the code it got before.
source "$HERE/common.sh"
W=/w/same; mkdir -p $W; rc=0
STOCK=$(find / -maxdepth 11 -type d -path "*RELEASE_wasm.artifactbundle/*/wasm32-unknown-wasip1" -not -path "/proc/*" 2>/dev/null | head -1 || true)
# 1. The compiler: one program, the released library, the released compiler and this one.
C=(-target wasm32-unknown-wasip1 -static-stdlib -wmo -parse-as-library -O -enable-experimental-feature Extern -sdk $STOCK/WASI.sdk -resource-dir $STOCK/swift.xctoolchain/usr/lib/swift_static -module-name bench -c "$HERE/probe/bench.swift")
/usr/bin/swiftc "${C[@]}" -o $W/released.o; $T/usr/bin/swiftc "${C[@]}" -o $W/this.o
$T/usr/bin/llvm-objdump -dr $W/released.o | tail -n +4 > $W/released.txt; $T/usr/bin/llvm-objdump -dr $W/this.o | tail -n +4 > $W/this.txt
if cmp $W/released.txt $W/this.txt; then echo "compiler: the same $(wc -l < $W/this.txt) lines of code"; else echo "compiler: DIFFERENT"; diff $W/released.txt $W/this.txt | head -20; rc=1; fi
# 2. The library: today's 32-bit one with and without the 64-bit Int's changes to its sources.
B=$S/build/b/wasistdlib-linux-x86_64; cd $S/swift
keep() { mkdir -p $W/$1; cp $B/lib/swift_static/wasi/*.a $B/lib/swift_static/wasi/wasm32/*.a $W/$1/ 2>/dev/null || true; ls $W/$1 | wc -l; }
ninja -C $B -k 0 > $W/with.txt 2>&1 || tail -5 $W/with.txt; keep with
git apply -R "$HERE/patches/swift-stdlib.patch"; ninja -C $B -k 0 > $W/without.txt 2>&1 || { grep error: $W/without.txt | head; tail -5 $W/without.txt; }; keep without
git apply "$HERE/patches/swift-stdlib.patch"
for a in $W/with/*.a; do n=$(basename $a)
  $T/usr/bin/llvm-objdump -dr $a 2>/dev/null | grep -v "file format" | md5sum > $W/1; $T/usr/bin/llvm-objdump -dr $W/without/$n 2>/dev/null | grep -v "file format" | md5sum > $W/2
  if cmp -s $W/1 $W/2; then echo "$n: the same code"; else echo "$n: DIFFERENT"; $T/usr/bin/llvm-objdump -dr $a | sed 's/^ *[0-9a-f]*://' > $W/a; $T/usr/bin/llvm-objdump -dr $W/without/$n | sed 's/^ *[0-9a-f]*://' > $W/b; diff $W/a $W/b | head -30; diff $W/a $W/b | wc -l; rc=1; fi; done
exit $rc
