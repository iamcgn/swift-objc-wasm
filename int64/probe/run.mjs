import fs from 'fs';
const names = ['sum', 'index', 'sort', 'dictionary', 'bytes', 'structs', 'matrix'], out = {};
const files = process.argv.slice(2);
for (const f of files) {
  const m = new WebAssembly.Module(fs.readFileSync(f)), stub = {};
  for (const i of WebAssembly.Module.imports(m)) (stub[i.module] ??= {})[i.name] = () => 0;
  const e = new WebAssembly.Instance(m, stub).exports; e._initialize?.();
  out[f] = { bytes: fs.statSync(f).size, int: e.bench(99), r: names.map(() => Infinity), v: [], bench: e.bench };
}
for (let k = 0; k < 7; k++) for (const f of files) names.forEach((n, i) => {
  const t = performance.now(); const v = out[f].bench(i); out[f].r[i] = Math.min(out[f].r[i], performance.now() - t); out[f].v[i] = v; });
const b = out[files[0]];
console.log(process.version, process.versions.v8);
for (const f of files) console.log(f.padEnd(14), String(out[f].bytes).padStart(8), 'Int', out[f].int, names.map((n, i) => `${n} ${out[f].r[i].toFixed(1)}ms x${(out[f].r[i] / b.r[i]).toFixed(2)}`).join(' | '), out[f].v.join());
