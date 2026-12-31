# Type-checks the whole library half: modules are written without function bodies (the released
# compiler can't lower them) and object files are replaced by a type check.
mkdir -p /w/fake; cat > /w/fake/swiftc <<'W'
#!/usr/bin/env python3
import subprocess, sys, os
a = sys.argv[1:]
if '-emit-module' in a:
    sys.exit(subprocess.call(['/usr/bin/swiftc', *a, '-Xfrontend', '-experimental-skip-all-function-bodies', '-Xfrontend', '-experimental-allow-module-with-compiler-errors']))
if '-c' in a:
    b, outs, i = [], [], 0
    while i < len(a):
        if a[i] == '-c': i += 1; continue
        if a[i] in ('-o', '-emit-module-interface-path', '-emit-private-module-interface-path', '-emit-module-path', '-output-file-map', '-num-threads'):
            if a[i] == '-o': outs.append(a[i+1])
            i += 2; continue
        b.append(a[i]); i += 1
    r = subprocess.call(['/usr/bin/swiftc', *b, '-typecheck'])
    if r == 0:
        for o in outs: open(o, 'w').close()
    sys.exit(r)
os.execv('/usr/bin/swiftc', ['/usr/bin/swiftc', *a])
W
chmod +x /w/fake/swiftc
sed -i 's#/usr/bin/swiftc #/w/fake/swiftc #g' ${PD:-/w/pre}/build.ninja; cp -n ${PD:-/w/pre}/CMakeFiles/rules.ninja /tmp/ 2>/dev/null; sed -i 's#/usr/bin/swiftc #/w/fake/swiftc #g' ${PD:-/w/pre}/CMakeFiles/rules.ninja
timeout 2400 ninja -C ${PD:-/w/pre} -k 0 swift-stdlib-wasi-wasm32 > /w/logs/types-ninja.txt 2>&1 || true; tail -3 /w/logs/types-ninja.txt | cut -c1-300; grep -E "error:|Assertion|Stack dump|ninja:|FAILED|^[0-9]+\." /w/logs/types-ninja.txt | cut -c1-420 | awk '!s[$0]++' | head -500
