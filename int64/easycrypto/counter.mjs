// Counter in a browser: it shows its count, and a press of + adds one.
//   node counter.mjs <folder with Playwright> <url> <out.png> <chromium|firefox|webkit>
import { createRequire } from 'node:module'; import { join } from 'node:path';
const [tools, url, out, name] = process.argv.slice(2); const playwright = createRequire(join(tools, 'package.json'))('playwright');
const browser = await playwright[name].launch(name === 'chromium' ? { args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] } : name === 'firefox' ? { firefoxUserPrefs: { 'webgl.force-enabled': true } } : {});
const page = await browser.newPage({ viewport: { width: 390, height: 300 } }); const problems = [];
page.on('pageerror', e => problems.push(e.message)); page.on('console', m => m.type() === 'error' && problems.push(m.text().slice(0, 300)));
const texts = () => page.evaluate(() => (window.__swiftuiwebDebug?.displayList() ?? []).map(c => c.match(/^drawText\("([^"]*)".*? at ([-\d.]+),([-\d.]+)/)).filter(Boolean).map(m => [m[1], +m[2], +m[3]])).catch(() => []);
const wait = async f => { let t = []; for (let i = 0; i < 80 && !t.some(f); i++) { await page.waitForTimeout(250); t = await texts(); } return t; };
await page.goto(url); const first = await wait(x => x[0] === 'Count: 0'); const plus = first.find(x => x[0] === '+');
for (let i = 0; plus && i < 3; i++) { await page.mouse.click(plus[1] + 3, plus[2] - 3); await page.waitForTimeout(150); }
const last = plus ? await wait(x => x[0] === 'Count: 3') : []; await page.screenshot({ path: out });
console.log(name, browser.version(), JSON.stringify(first.map(x => x[0])), '->', JSON.stringify(last.map(x => x[0])), 'problems', JSON.stringify(problems)); await browser.close();
process.exitCode = last.some(x => x[0] === 'Count: 3') && !problems.length ? 0 : 1;
