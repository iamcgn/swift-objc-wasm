# The test programs with the released toolchain: on Linux (Int is 64 bits: the expected output)
# and on the released wasm32 SDK (32 bits: what goes wrong today).
set -u; cd "$(dirname "$0")"; W=/tmp/t; mkdir -p $W
F="-enable-experimental-feature Volatile -parse-as-library"
swiftc -O -swift-version 5 -parse-as-library core.swift -o $W/core-linux 2>&1 | grep -vE "warning|^ |^$" | head -40; $W/core-linux > $W/linux.txt; echo "linux exit $?"; cat $W/linux.txt | cut -c1-400
SDK=$(dirname "$(find / -type d -name WASI.sdk -path "*artifactbundle*" -not -path "/proc/*" 2>/dev/null | head -1)"); echo "sdk $SDK"
swiftc -target wasm32-unknown-wasip1 -sdk $SDK/WASI.sdk -resource-dir $SDK/swift.xctoolchain/usr/lib/swift_static -static-stdlib -swift-version 5 -parse-as-library -O core.swift -o $W/core32.wasm 2>&1 | grep error | sort | uniq -c
swiftc -O trap.swift -o $W/trap 2>&1 | grep error; for a in add mul narrow index advance fine; do $W/trap $a >/dev/null 2>&1; echo "$a $?"; done
