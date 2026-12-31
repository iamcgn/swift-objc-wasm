# The built pages in Chromium (and Firefox and WebKit, where Playwright has them).
command -v npm >/dev/null || apt-get install -y -qq --no-install-recommends npm >/dev/null 2>&1 || true
cd /w/web/swiftui-web/Playwright; [ -d node_modules/playwright ] || { npm install --no-audit --no-fund >/dev/null; npx playwright install --with-deps chromium > /w/logs/pw.txt 2>&1 || tail -5 /w/logs/pw.txt; }
pkill -f "http.server 8790" || true; python3 -m http.server 8790 --bind 127.0.0.1 --directory /w/web >/dev/null 2>&1 & sleep 1
mkdir -p /w/web/pages; rc=0
for n in counter64 easycrypto64; do [ -d /w/web/$n ] || continue
  sed "s#\./.build/wasm/plugins/PackageToJS/outputs/Package#/$n#g" /w/web/swiftui-web/Apps/index.html > /w/web/pages/$n.html; done
node "$HERE/easycrypto/probe.mjs" /w/web/swiftui-web/Playwright "http://127.0.0.1:8790/pages/easycrypto64.html?platform=ios" /w/logrepo/easycrypto || rc=1
exit $rc
