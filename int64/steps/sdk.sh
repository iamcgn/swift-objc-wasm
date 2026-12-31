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
B=$S/build/b; L=linux-x86_64
for kind in ${KINDS:-int64 int32 objc-int64 objc-int32}; do   # int32: the same compiler with the ordinary library, to compare with
  N=${V}_wasm-$kind; O=$D/$N.artifactbundle; X=$O/$N/wasm32-unknown-wasip1; U=$X/swift.xctoolchain/usr
  case $kind in
    objc-int64) P=$B/wasiwideobjcstdlib-$L;;
    objc-int32) P=$B/wasistdlib-$L;;
    int64) P=$B/wasiswiftsdk-$L/Toolchains/wasm32-unknown-wasip1-wide/usr;;
    int32) P=$B/wasiswiftsdk-$L/Toolchains/wasm32-unknown-wasip1/usr;;
  esac
  case $kind in objc-int64) [ -d /w/objc-wide/install ] || continue;; objc-int32) [ -d /w/objc-plain/install ] || continue;; esac
  [ -d $P/lib/swift_static/wasi ] || { echo "no library for $kind at $P"; continue; }
  [ -e $O ] && mv $O /w/old-$kind-$(date +%s); mkdir -p $U/lib/swift
  cp -R $STOCK/WASI.sdk $X/; cp $STOCK/swift-sdk.json $X/; ln -s $T/usr/bin $U/bin
  swiftflags='"-static-stdlib"'; cflags=
  case $kind in
    objc-*)
      F=$B/wasiswiftsdk-$L/foundation/wasm32-unknown-wasip1; I=/w/objc-plain/install
      [ $kind = objc-int64 ] && { F=$F-wideobjc; I=/w/objc-wide/install; }
      W=$U/lib/swift_static/wasi; mkdir -p $W; tar -C $STOCK/swift.xctoolchain/usr/lib/swift_static --exclude=./wasi -c . | tar -x -C $U/lib/swift_static
      cp -R $P/lib/swift_static/wasi/. $W/; cp -R $P/lib/swift_static/shims/. $U/lib/swift_static/shims/
      for m in FoundationEssentials FoundationInternationalization _FoundationCollections; do
        mkdir -p $W/$m.swiftmodule; for e in swiftmodule swiftdoc; do [ -f $F/swift/$m.$e ] && cp $F/swift/$m.$e $W/$m.swiftmodule/wasm32-unknown-wasip1.$e; done; done
      cp $F/lib/lib{FoundationEssentials,FoundationInternationalization,_FoundationCollections,_FoundationCShims,_FoundationICU}.a $W/ || true
      cp -R $I/include/objc $I/include/Block $I/include/Block.h $X/WASI.sdk/include/; cp $I/lib/libobjc.a $W/; cp $I/lib/libobjc.a $X/WASI.sdk/lib/wasm32-wasip1/
      swiftflags='"-static-stdlib", "-Xfrontend", "-enable-objc-interop", "-Xfrontend", "-validate-tbd-against-ir=none", "-Xfrontend", "-disable-objc-attr-requires-foundation-module", "-Xfrontend", "-disable-ast-verifier", "-Xllvm", "-type-lowering-disable-verification"'
      cflags='"-fobjc-runtime=ios-7.0"';;
    *) cp -R $P/lib/swift_static $U/lib/; find $U -name "*.lnk" -exec sed -i '/^-lobjc$/d' {} +;;
  esac
  case $kind in *int64) swiftflags="$swiftflags, \"-enable-experimental-feature\", \"WideInt\""; cflags="${cflags:+$cflags, }\"-DSWIFT_WIDE_INT=1\"";; esac
  cat > $X/toolset.json <<J
{ "schemaVersion": "1.0", "rootPath": "$T/usr/bin",
  "swiftCompiler": { "path": "swiftc", "extraCLIOptions": [$swiftflags] },
  "cCompiler": { "path": "clang", "extraCLIOptions": [$cflags] }, "cxxCompiler": { "path": "clang++", "extraCLIOptions": [$cflags] },
  "linker": { "path": "wasm-ld" } }
J
  python3 -m json.tool $X/toolset.json > /dev/null
  echo "{\"artifacts\":{\"$N\":{\"type\":\"swiftSDK\",\"version\":\"0.0.1\",\"variants\":[{\"path\":\"$N/wasm32-unknown-wasip1/swift-sdk.json\"}]}},\"schemaVersion\":\"1.0\"}" > $O/info.json
  echo "made $N: $(ls $U/lib/swift_static/wasi | tr '\n' ' ')"
done
cat $STOCK/swift-sdk.json $STOCK/toolset.json
# The driver of the released toolchain in front of this frontend, as swiftc.
if [ -x /usr/bin/swift-driver ] && [ ! -e $T/usr/bin/swift-driver ]; then cp /usr/bin/swift-driver $T/usr/bin/; ln -sf swift-driver $T/usr/bin/swiftc; fi
ls -la $T/usr/bin | head -40; swift sdk list
