# This Linux toolchain and the Swift SDKs made with it, in the run's `logs` artifact (sdk-linux/),
# for other jobs. Unpack toolchain-linux-x86_64 to /w/src/build/b/ (or change rootPath in each
# SDK's toolset.json and its swift.xctoolchain/usr/bin link) and the bundles to ~/.swiftpm/swift-sdks.
source "$HERE/common.sh"
O=/w/logs/sdk-linux; mkdir -p $O; D=/root/.swiftpm/swift-sdks
tar -C $S/build/b -c toolchain-linux-x86_64 | zstd -q -T0 -10 -f -o $O/toolchain-linux-x86_64.tar.zst
for k in objc-int32 objc-int64; do tar -C $D -c swift-6.4.4-RELEASE_wasm-$k.artifactbundle | zstd -q -T0 -10 -f -o $O/swift-6.4.4-RELEASE_wasm-$k.tar.zst; done
du -sh $T $D/*; ls -l $O; df -h /w | tail -1; nproc; free -g | head -2
