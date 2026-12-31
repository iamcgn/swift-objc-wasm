# LLVM and the Swift compiler, put together in $T as an installed toolchain has them. (The
# install targets would also build the Linux standard library, which nothing here needs.)
source "$HERE/common.sh"
[ "${STAGE_ONLY:-}" ] || bs
O=$S/build/b/swift-linux-x86_64; mkdir -p $T/usr/bin $T/usr/lib/swift
for b in swift-frontend swift swiftc swift-autolink-extract swift-symbolgraph-extract swift-synthesize-interface swift-api-digester; do [ -e $O/bin/$b ] && cp -a $O/bin/$b $T/usr/bin/; done
for d in host shims apinotes; do [ -e $O/lib/swift/$d ] && cp -a $O/lib/swift/$d $T/usr/lib/swift/; done
ln -sfn /usr/lib/swift/linux $T/usr/lib/swift/linux   # the compiler's own Swift runtime: the released toolchain's
C=$(ls -d $T/usr/lib/clang/* | head -1); ln -sfn ../clang/$(basename $C) $T/usr/lib/swift/clang
ls -la $T/usr/bin $T/usr/lib/swift $O/lib/swift; $T/usr/bin/swiftc --version; du -sh $T; df -h /w | tail -1
