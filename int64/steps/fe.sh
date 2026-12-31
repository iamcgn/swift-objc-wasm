# Only the compiler, again, after a change to it.
source "$HERE/common.sh"
ninja -C $S/build/b/swift-linux-x86_64 -j4 swift-frontend | tail -3
cp -a $S/build/b/swift-linux-x86_64/bin/swift-frontend $T/usr/bin/
# The build doesn't know that the library depends on this compiler.
find $S/swift/stdlib/public $S/swift-experimental-string-processing/Sources \( -name '*.swift' -o -name '*.gyb' \) -exec touch {} +
