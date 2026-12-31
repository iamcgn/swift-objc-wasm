# The built pages in Chromium, Firefox and WebKit.
command -v npm >/dev/null || apt-get install -y -qq --no-install-recommends npm >/dev/null 2>&1 || true
export HOME=/root; mkdir -p /tmp/pw; cd /tmp/pw; [ -d node_modules/playwright ] || { npm init -y >/dev/null; npm install --no-audit --no-fund playwright >/dev/null 2>&1; npx playwright install --with-deps chromium firefox webkit > pw.log 2>&1 || tail -3 pw.log; }
pkill -f "http.server 8790" || true; python3 -m http.server 8790 --bind 127.0.0.1 --directory /w/web >/dev/null 2>&1 & sleep 1
mkdir -p /w/web/pages /w/logrepo/pages; rc=0; U=http://127.0.0.1:8790/pages
for n in counter64 counterobjc64 counterobjc32 easycrypto64; do [ -d /w/web/$n ] || continue
  sed "s#\./.build/wasm/plugins/PackageToJS/outputs/Package#/$n#g" /w/web/swiftui-web/Apps/index.html > /w/web/pages/$n.html
  for b in chromium firefox webkit; do
    echo "== $n"
    case $n in
      counter*) timeout 90 node "$HERE/easycrypto/counter.mjs" /tmp/pw $U/$n.html /w/logrepo/pages/$n-$b.png $b || rc=1;;
      *) timeout 120 node "$HERE/easycrypto/probe.mjs" /tmp/pw "$U/$n.html?platform=ios" /w/logrepo/pages $b || rc=1;;
    esac
  done; done
exit $rc
