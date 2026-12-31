// The same modules in Chromium, Firefox and WebKit: node browsers.mjs <playwright folder> a.wasm b.wasm
import { createRequire } from 'node:module'; import { join, basename } from 'node:path'; import fs from 'node:fs'; import http from 'node:http';
const [tools, ...files] = process.argv.slice(2), pw = createRequire(join(tools, 'package.json'))('playwright');
const server = http.createServer((q, s) => { s.setHeader('content-type', 'text/html'); s.end('<p>'); }).listen(8791);
const names = ['sum', 'index', 'sort', 'dictionary', 'bytes', 'structs', 'matrix'];
for (const b of ['chromium', 'firefox', 'webkit']) { let br; try { br = await pw[b].launch(); const page = await br.newPage(); await page.goto('http://127.0.0.1:8791/');
  const r = await page.evaluate(async ([mods, n]) => { const out = []; for (const m of mods) { try { const bytes = Uint8Array.from(atob(m), c => c.charCodeAt(0)), mod = await WebAssembly.compile(bytes), stub = {};
      for (const i of WebAssembly.Module.imports(mod)) (stub[i.module] ??= {})[i.name] = () => 0; const e = (await WebAssembly.instantiate(mod, stub)).exports; e._initialize?.(); out.push({ e, t: Array(n).fill(1e9) }); } catch (x) { out.push({ error: String(x).slice(0, 200) }); } }
    for (let k = 0; k < 9; k++) for (const o of out) if (o.e) for (let i = 0; i < n; i++) { const t = performance.now(); o.e.bench(i); o.t[i] = Math.min(o.t[i], performance.now() - t); }
    return out.map(o => o.error ?? o.t); }, [files.map(f => fs.readFileSync(f).toString('base64')), 7]);
  console.log(b, br.version()); r.forEach((t, i) => console.log('  ' + basename(files[i]).padEnd(16), typeof t === 'string' ? t : names.map((n, j) => `${n} ${t[j].toFixed(1)}ms${typeof r[0] === 'string' ? '' : ' x' + (t[j] / r[0][j]).toFixed(2)}`).join(' | ')));
  } catch (x) { console.log(b, String(x).slice(0, 300)); } await br?.close(); }
server.close();
