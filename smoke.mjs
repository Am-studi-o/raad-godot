// Smoke test for the published Godot build. Runs after deploy, in CI.
// Fails on console/page errors, on a black screen, and on a stick that does not move anything.
import { chromium } from 'playwright';

const URL = process.env.SMOKE_URL || 'https://am-studi-o.github.io/raad-godot/';
const errors = [];
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
page.on('console', m => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
page.on('pageerror', e => errors.push('pageerror: ' + (e && e.message ? e.message : String(e))));

await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 60000 });
// The splash is the loading screen; the game has started when the status overlay is gone.
await page.waitForFunction(() => {
  const s = document.querySelector('#status');
  return !s || getComputedStyle(s).display === 'none' || s.innerText.trim() === '';
}, null, { timeout: 180000 }).catch(() => errors.push('load: the splash never cleared within 180s'));

await page.waitForTimeout(4000);
const shot = async (path) => { try { return await page.screenshot(path ? { path, timeout: 180000, animations: 'disabled' } : { timeout: 180000, animations: 'disabled' }); } catch (e) { errors.push('screenshot ' + (path || 'buffer') + ': ' + e.message.split('\n')[0]); return null; } };
await shot('smoke.png');

// darkness
const dark = await page.evaluate(async () => {
  const c = document.querySelector('canvas');
  if (!c) return 1;
  const g = document.createElement('canvas');
  g.width = 320; g.height = 180;
  const ctx = g.getContext('2d');
  ctx.drawImage(c, 0, 0, g.width, g.height);
  const d = ctx.getImageData(0, 0, g.width, g.height).data;
  let n = 0, dark = 0;
  for (let i = 0; i < d.length; i += 4) { n++; if (d[i] < 20 && d[i+1] < 20 && d[i+2] < 20) dark++; }
  return dark / n;
});

// touch: drag the stick area and see whether the frame changes

await page.setViewportSize({ width: 390, height: 844 });
await page.waitForTimeout(1000);
const b2 = await shot('before-mobile.png');
const sx = Math.round(390 * 0.15), sy = Math.round(844 * 0.85);
await page.mouse.move(sx, sy);
await page.mouse.down();
for (let i = 1; i <= 12; i++) await page.mouse.move(sx + i * 4, sy - i * 3);
await page.waitForTimeout(1500);
const a2 = await shot('after-mobile.png');
await page.mouse.up();
const moved = !!(b2 && a2) && Buffer.compare(b2, a2) !== 0;

const lines = [
  `sha: ${(process.env.GITHUB_SHA || '').slice(0, 7)}`,
  `url: ${URL}`,
  `console/page errors: ${errors.length}`,
  `dark pixels: ${(dark * 100).toFixed(1)}%`,
  `stick drag changed the frame: ${moved}`
];
for (const e of errors.slice(0, 40)) lines.push('  ' + e);
const summary = lines.join('\n');
console.log(summary);
if (process.env.GITHUB_STEP_SUMMARY) {
  const fs = await import('node:fs');
  fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, '### smoke\n```\n' + summary + '\n```\n');
}
await browser.close();

if (errors.length > 0) { console.log('SMOKE FAILED: errors'); process.exit(1); }
if (dark > 0.40) { console.log('SMOKE FAILED: the screen is mostly black'); process.exit(1); }
if (!moved) { console.log('SMOKE FAILED: the stick moved nothing'); process.exit(1); }
console.log('SMOKE OK');
