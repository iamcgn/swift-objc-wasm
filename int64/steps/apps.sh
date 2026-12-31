# Type-checks swiftui-web's Counter and EasyCrypto against the 64-bit Int library's modules.
set +e +o pipefail
D=/root/.swiftpm/swift-sdks; V=swift-6.4.4-RELEASE; N=${V}_wasm-types; O=$D/$N.artifactbundle; X=$O/$N/wasm32-unknown-wasip1; L=$X/swift.xctoolchain/usr/lib/swift_static
rm -rf $O; mkdir -p $O/$N; cp -R $D/${V}_wasm.artifactbundle/${V}_wasm/wasm32-unknown-wasip1 $O/$N/
cp -R /w/pre/lib/swift/wasi/*.swiftmodule $L/wasi/; rm -rf $L/wasi/_Differentiation.swiftmodule; cp -R /w/pre/lib/swift/shims $L/ 2>/dev/null
cmake --install /w/fnd --prefix /w/fndi > /w/logs/fndi.txt 2>&1 || tail -5 /w/logs/fndi.txt
cp -R /w/fndi/lib/swift_static/* $L/ 2>/dev/null || cp -R /w/fndi/lib/swift/* $L/; ls -d $L/wasi/*.swiftmodule | xargs -n1 basename | tr '\n' ' '
cat > $X/toolset.json <<J
{ "schemaVersion": "1.0", "rootPath": "/usr/bin",
  "swiftCompiler": { "path": "/w/fake/swiftc", "extraCLIOptions": ["-static-stdlib", "-DSWIFT_WIDE_INT", "-Xcc", "-DSWIFT_WIDE_INT=1"] },
  "cCompiler": { "extraCLIOptions": ["-DSWIFT_WIDE_INT=1"] }, "cxxCompiler": { "extraCLIOptions": ["-DSWIFT_WIDE_INT=1"] },
  "linker": { "path": "wasm-ld" } }
J
echo "{\"artifacts\":{\"$N\":{\"type\":\"swiftSDK\",\"version\":\"0.0.1\",\"variants\":[{\"path\":\"$N/wasm32-unknown-wasip1/swift-sdk.json\"}]}},\"schemaVersion\":\"1.0\"}" > $O/info.json
export GIT_CONFIG_GLOBAL=/w/anonymous.gitconfig; touch $GIT_CONFIG_GLOBAL   # the packages are public; the loop keeps the job token
for t in /usr/bin/*; do [ -e /w/fake/$(basename $t) ] || ln -s $t /w/fake/; done
W=/w/web; mkdir -p $W; cd $W
[ -d swiftui-web ] && { git -C swiftui-web fetch -q --depth 1 origin claude/int64; git -C swiftui-web reset -q --hard FETCH_HEAD; } || git clone -q --depth 1 -b claude/int64 https://github.com/iamcgn/swiftui-web
[ -d easycrypto/app ] || { mkdir -p easycrypto; git clone -q https://github.com/mehrankmlf/EasyCrypto easycrypto/app; git -C easycrypto/app checkout -q befca355402723af02d7ba250edc37c85b3dcf72; ln -s ../swiftui-web easycrypto/web; }
cp "$HERE/easycrypto/Package.swift" easycrypto/
for p in ${APPS:-easycrypto}; do echo "=== $p"; ( cd $p; export SWIFT_EXEC=/w/fake/swiftc SWIFT_EXEC_MANIFEST=/usr/bin/swiftc; sed -i "s|^if .-c. in a or|if not any(\"wasm32\" in x for x in a): os.execv(R, [R, *a])\n&|" /w/fake/swiftc; rm -rf .build/wasm32*; timeout 1500 swift build --build-system native --swift-sdk $N -c debug --keep-going > /w/logs/apps.txt 2>&1 || timeout 1500 swift build --build-system native --swift-sdk $N -c debug > /w/logs/apps.txt 2>&1 ); tail -4 /w/logs/apps.txt | cut -c1-300; grep -E "error:|warning: unre|Assertion" /w/logs/apps.txt | grep -v '^ .*|' | cut -c1-420 | awk '!s[$0]++' | head -300; done
