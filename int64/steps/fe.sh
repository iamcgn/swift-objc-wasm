# Only the compiler, again, after a change to it.
source "$HERE/common.sh"
ninja -C $S/build/b/swift-linux-x86_64 -j4 swift-frontend | tail -3
cp -a $S/build/b/swift-linux-x86_64/bin/swift-frontend $T/usr/bin/
# The library is made again even where nothing but the compiler changed.
