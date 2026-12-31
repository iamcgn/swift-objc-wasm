# The library alone, directly, reporting every error at once: DIR names the build directory.
source "$HERE/common.sh"
set +e; B=$S/build/b/${DIR:-wasiwidestdlib}-linux-x86_64
timeout $(( $(left) - 300 )) ninja -C $B -k 0 > /w/logs/nw-ninja.txt 2>&1; r=$?
tail -3 /w/logs/nw-ninja.txt | cut -c1-300
grep -E "error:|Assertion|Stack dump|^[0-9]+\.|FAILED|ninja:|undefined symbol" /w/logs/nw-ninja.txt | cut -c1-600 | awk '!s[$0]++' | head -600
exit $r
