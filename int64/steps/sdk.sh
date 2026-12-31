# The Swift SDK swift-6.4.4-RELEASE_wasm-int64: the released wasm SDK's layout with this
# compiler and the library whose Int is 64 bits wide. For this Linux host only.
source "$HERE/common.sh"
V=swift-6.4.4-RELEASE
sdks() { dirname "$(find / -maxdepth 9 -type d -name "${V}_wasm.artifactbundle" -not -path "/proc/*" 2>/dev/null | head -1)"; }
D=$(sdks)
if [ ! -d "$D/${V}_wasm.artifactbundle" ]; then
  for i in 1 2 3; do swift sdk install https://download.swift.org/swift-6.4.4-release/wasm-sdk/$V/${V}_wasm.artifactbundle.tar.gz --checksum 01e9c7af493f398d545050d5279901fff0fd9f3d0bd2fb345fd5ea862063a734 && break; done   # it sometimes crashes
  D=$(sdks)
fi
ls -d $D/*; STOCK=$D/${V}_wasm.artifactbundle/${V}_wasm/wasm32-unknown-wasip1
for kind in int64 int32; do   # int32: the same compiler with the ordinary library, to compare with
  suffix=$([ $kind = int64 ] && echo -wide || true); P=$S/build/b/wasiswiftsdk-linux-x86_64/Toolchains/wasm32-unknown-wasip1$suffix/usr
  [ -d $P/lib/swift_static ] || { echo "no library for $kind at $P"; continue; }
  N=${V}_wasm-$kind; O=$D/$N.artifactbundle; X=$O/$N/wasm32-unknown-wasip1
  rm -rf $O; mkdir -p $X/swift.xctoolchain/usr/lib
  cp -R $STOCK/WASI.sdk $X/; cp $STOCK/swift-sdk.json $X/
  cp -R $P/lib/swift_static $X/swift.xctoolchain/usr/lib/
  mkdir -p $X/swift.xctoolchain/usr/lib/swift; ln -s $T/usr/bin $X/swift.xctoolchain/usr/bin
  extra=; [ $kind = int64 ] && extra=', "-enable-experimental-feature", "WideInt"'; c=; [ $kind = int64 ] && c='"-DSWIFT_WIDE_INT=1"'
  cat > $X/toolset.json <<J
{ "schemaVersion": "1.0", "rootPath": "$T/usr/bin",
  "swiftCompiler": { "path": "swiftc", "extraCLIOptions": ["-static-stdlib"$extra] },
  "cCompiler": { "path": "clang", "extraCLIOptions": [$c] }, "cxxCompiler": { "path": "clang++", "extraCLIOptions": [$c] },
  "linker": { "path": "wasm-ld" } }
J
  echo "{\"artifacts\":{\"$N\":{\"type\":\"swiftSDK\",\"version\":\"0.0.1\",\"variants\":[{\"path\":\"$N/wasm32-unknown-wasip1/swift-sdk.json\"}]}},\"schemaVersion\":\"1.0\"}" > $O/info.json
  cat $X/swift-sdk.json
done
swift sdk list
