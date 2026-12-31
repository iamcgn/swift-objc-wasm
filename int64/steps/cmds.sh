source "$HERE/common.sh"; W=/w/same; cd $W
cat > f.py <<'P'
import sys, re, subprocess, hashlib
def funcs(a):
    out = subprocess.run([sys.argv[1], '-dr', a], capture_output=True, text=True, errors='replace').stdout.split('\n')
    r, cur = {}, None
    for l in out:
        m = re.match(r'^[0-9a-f]+ <(.*)>:$', l)
        if m: cur = r.setdefault(m[1], []); continue
        if cur is None or not l.strip(): continue
        if 'R_WASM' in l:
            if cur: cur[-1] = re.sub(r'\t[^\t]*$', '', cur[-1]) + ' ' + re.sub(r'^.*R_WASM_', '', l)
            continue
        p = l.split('\t'); cur.append('\t'.join(p[1:]))
    return r
for n in sys.argv[2:]:
    a, b = funcs('with/' + n), funcs('without/' + n)
    changed = [k for k in a if k in b and a[k] != b[k]]
    print(f"== {n}: {len(a)} functions, {len(set(a)-set(b))} only with, {len(set(b)-set(a))} only without, {len(changed)} changed; instructions {sum(map(len,a.values()))} against {sum(map(len,b.values()))}")
    print('  with:', *sorted(set(a)-set(b))[:40]); print('  without:', *sorted(set(b)-set(a))[:40])
    for k in changed[:60]: print('  changed', len(b[k]), '->', len(a[k]), k)
P
ls -l with without | awk '{print $5, $9}'
python3 f.py $T/usr/bin/llvm-objdump $(cd with; ls *.a) | cut -c1-3000
