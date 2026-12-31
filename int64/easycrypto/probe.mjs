// EasyCrypto in headless Chromium with CoinGecko's answers served from here (its real shapes and
// sizes): the list shows its coins, and a coin's page shows its market cap.
//   node probe.mjs <folder with Playwright> <url> <out folder> [chromium|firefox|webkit]
import { createRequire } from 'node:module'; import { join } from 'node:path'; import fs from 'node:fs';
const [tools, url, out, name = 'chromium'] = process.argv.slice(2); fs.mkdirSync(out, { recursive: true });
const playwright = createRequire(join(tools, 'package.json'))('playwright');
const coin = (id, symbol, name, price, cap, rank, supply) => ({ id, symbol, name, image: `https://coin-images.coingecko.com/${id}.png`,
  current_price: price, market_cap: cap, market_cap_rank: rank, fully_diluted_valuation: cap, total_volume: Math.round(cap / 40),
  high_24h: price * 1.02, low_24h: price * 0.98, price_change_24h: price * 0.01, price_change_percentage_24h: 1.04,
  market_cap_change_24h: cap * 0.01, market_cap_change_percentage_24h: 1.1, circulating_supply: supply, total_supply: supply, max_supply: null,
  ath: price * 1.5, last_updated: '2026-12-31T06:00:00.000Z' });
const coins = [coin('bitcoin', 'btc', 'Bitcoin', 98765.43, 1971234567890, 1, 19950000), coin('ethereum', 'eth', 'Ethereum', 3456.7, 419320825566, 2, 120700000),
  coin('tether', 'usdt', 'Tether', 1, 187654321098, 3, 187654321098), coin('dogecoin', 'doge', 'Dogecoin', 0.31, 47123456789, 4, 152000000000)];
const browser = await playwright[name].launch(name === 'chromium' ? { args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] } : name === 'firefox' ? { firefoxUserPrefs: { 'webgl.force-enabled': true } } : {});
const page = await (await browser.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: name !== 'firefox' })).newPage();
const problems = [], asked = [];
page.on('pageerror', e => problems.push('pageerror: ' + e.message + ' ' + (e.stack || '').split('\n').slice(1, 9).join(' <- ')));
page.on('console', m => { if (m.type() === 'error') problems.push('console: ' + m.text().slice(0, 300)); else /API|URL|Method|---|Status|Headers|content-|Body|\[/.test(m.text()) || console.log('page:', m.text().slice(0, 200)); });
const cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' };
await page.route('**/api.coingecko.com/**', r => { asked.push(r.request().url());
  return r.fulfill({ headers: cors, contentType: 'application/json', body: JSON.stringify(/page=1(&|$)/.test(r.request().url()) ? coins : []) }); });
// Icons as CoinGecko sends them: PNGs. (UIImage(data:) reads no SVG, on a phone either.)
import zlib from 'node:zlib';
const png = (r, g, b, n = 64) => { const crc = d => { const o = Buffer.alloc(4); o.writeUInt32BE(zlib.crc32(d)); return o; };
  const chunk = (t, d) => { const l = Buffer.alloc(4); l.writeUInt32BE(d.length); const x = Buffer.concat([Buffer.from(t), d]); return Buffer.concat([l, x, crc(x)]); };
  const h = Buffer.alloc(13); h.writeUInt32BE(n, 0); h.writeUInt32BE(n, 4); h[8] = 8; h[9] = 6;
  const raw = Buffer.alloc(n * (n * 4 + 1)); for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) raw.set([r, g, b, Math.hypot(x - n / 2, y - n / 2) < n / 2 - 1 ? 255 : 0], y * (n * 4 + 1) + 1 + x * 4);
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', h), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]); };
await page.route('**/*.coingecko.com/*.png', r => { asked.push('icon'); return r.fulfill({ headers: cors, contentType: 'image/png', body: png(247, 147, 26) }); });
const texts = () => page.evaluate(() => (window.__swiftuiwebDebug?.displayList() ?? []).filter(c => c.startsWith('drawText')).map(c => { const m = c.match(/^drawText\("([^"]*)".*? at ([-\d.]+),([-\d.]+)/); return m ? [m[1], +m[2], +m[3]] : [c, 0, 0]; }));
const wait = async f => { let t = []; for (let i = 0; i < 80 && !f(t); i++) { await page.waitForTimeout(250); t = await texts().catch(() => []); } return t; };
const t0 = Date.now(); await page.goto(url);
const list = await wait(t => t.some(x => /Bitcoin|BTC/i.test(x[0]))); console.log(name, browser.version(), 'list after', Date.now() - t0, 'ms:', JSON.stringify(list.map(x => x[0])));
await page.waitForTimeout(2500); await page.screenshot({ path: join(out, name + '-list.png') });
const images = await page.evaluate(() => (window.__swiftuiwebDebug?.displayList() ?? []).filter(c => /image/i.test(c))); console.log('images drawn:', images.length, JSON.stringify(images.slice(0, 6)));
const row = list.find(x => /Ethereum/i.test(x[0])) ?? list.find(x => /ETH/i.test(x[0]));
let detail = []; if (row) { await page.touchscreen.tap(row[1] + 10, row[2]); await page.waitForTimeout(1500); detail = await texts(); }
console.log('detail:', JSON.stringify(detail.map(x => x[0]))); await page.screenshot({ path: join(out, name + '-detail.png') });
console.log('asked:', asked.join(' ')); console.log('problems:', JSON.stringify(problems, null, 1)); await browser.close();
process.exitCode = row && !problems.some(p => p.startsWith('pageerror')) ? 0 : 1;
