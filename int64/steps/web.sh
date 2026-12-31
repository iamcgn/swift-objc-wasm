# Counter and EasyCrypto from swiftui-web, built with the 64-bit Int SDK; Counter also with the
command -v npm >/dev/null || apt-get install -y -qq --no-install-recommends npm >/dev/null 2>&1 || true
# ordinary library and this compiler. Bundles stay in /w/web; sizes, texts and pictures are logged.
command -v brotli >/dev/null || apt-get install -y -qq --no-install-recommends brotli binaryen
export GIT_CONFIG_GLOBAL=/w/anonymous.gitconfig; touch $GIT_CONFIG_GLOBAL   # the packages are public; the loop keeps the job token
W=/w/web; mkdir -p $W; cd $W
[ -d swiftui-web ] && { git -C swiftui-web fetch -q --depth 1 origin claude/int64; git -C swiftui-web reset -q --hard FETCH_HEAD; } || git clone -q --depth 1 -b ${WEB_BRANCH:-claude/int64} https://github.com/iamcgn/swiftui-web
[ -d easycrypto/app ] || { mkdir -p easycrypto; git clone -q https://github.com/mehrankmlf/EasyCrypto easycrypto/app; git -C easycrypto/app checkout -q befca355402723af02d7ba250edc37c85b3dcf72; ln -s ../swiftui-web easycrypto/web; }
cp "$HERE/easycrypto/Package.swift" easycrypto/
old() { [ ! -e "$1" ] || { mkdir -p /w/old; mv "$1" "/w/old/$(date +%s%N)"; }; }
size() { for f in "$1"/*.wasm; do echo "$2: raw $(stat -c%s $f) brotli $(brotli -q 11 -c $f | wc -c)"; done; }
build() { # package sdk name [arguments]
  local p=$1 k=$2 n=$3; shift 3; old $p/.build/wasm/plugins
  SWIFTUIWEB_WASM_SDK=swift-6.4.4-RELEASE_wasm-$k swiftui-web/scripts/build-wasm.sh $p "$@" > /w/logs/web-$n.txt 2>&1 || {
    echo "$n: FAILED"; grep -E "error:|signature mismatch|undefined symbol|wasm-ld|Crash|Stack dump|Assertion" /w/logs/web-$n.txt | sort -u | head -150; tail -25 /w/logs/web-$n.txt | cut -c1-500; return 1; }
  grep -E "signature mismatch|>>>" /w/logs/web-$n.txt | head -40 || true
  old $W/$n; cp -R $p/.build/wasm/plugins/PackageToJS/outputs/Package $W/$n; size $W/$n $n; }
for what in ${WEB:-counter64 easycrypto counter32}; do case $what in
  counter64) build swiftui-web/Examples/Counter int64 counter64;;
  counter32) build swiftui-web/Examples/Counter int32 counter32;;
  easycrypto) bash swiftui-web/scripts/objc-sdk/add-api-notes.sh || true; build $W/easycrypto objc-int64 easycrypto64 --product EasyCrypto;;
  counterobjc32) build swiftui-web/Examples/Counter objc-int32 counterobjc32;;
  counterobjc64) build swiftui-web/Examples/Counter objc-int64 counterobjc64;;
esac; done
