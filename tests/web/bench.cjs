// Processor time of a frame in the browser (scripts/bench.py web, doc/performance.md): runs tests/bench.gd in
// headless Chromium with draw calls that do nothing, so the software renderer does not get in the way, and measures
// how long the game holds the page's main thread per frame (WebAssembly, JavaScript, handing over the WebGL calls).
// Usage: node bench.cjs <playwright-module-dir> <url> [phone|pc] [draw]     (draw: really draws, for the frame rate)
const path = require('path');
const { chromium } = require(path.join(process.argv[2], 'playwright'));
const url = process.argv[3];
const phone = process.argv[4] !== 'pc';
const draw = process.argv[5] === 'draw';

function patch(stub) {
  const b = window.__bench = { ms: 0, frames: 0, calls: 0, draws: 0, on: false, long: 0,
    mark() { this.ms = 0; this.frames = 0; this.calls = 0; this.draws = 0; this.long = 0; this.on = true; },
    take() { this.on = false; return JSON.stringify({ busy: this.ms / Math.max(1, this.frames), frames: this.frames, calls: this.calls / Math.max(1, this.frames), gldraws: this.draws / Math.max(1, this.frames), long: this.long }); } };
  const raf = window.requestAnimationFrame.bind(window);
  window.requestAnimationFrame = cb => raf(t => {
    const a = performance.now();
    cb(t);
    const d = performance.now() - a;
    if (b.on) { b.ms += d; b.frames++; b.long = Math.max(b.long, d); }
  });
  const P = WebGL2RenderingContext.prototype;
  const DRAWS = ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements'];
  for (const k of Object.getOwnPropertyNames(P)) {
    const d = Object.getOwnPropertyDescriptor(P, k);
    if (typeof d.value !== 'function') continue;
    const f = d.value;
    if (DRAWS.includes(k)) P[k] = stub ? function () { b.calls++; b.draws++; } : function (...a) { b.calls++; b.draws++; return f.apply(this, a); };
    else if (stub && (k === 'blitFramebuffer' || k === 'clear' || k === 'clearBufferfv')) P[k] = function () { b.calls++; };
  }
}

(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist',
    '--disable-frame-rate-limit', '--disable-gpu-vsync'] });
  const page = await browser.newPage(phone ? { viewport: { width: 844, height: 390 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true,
    userAgent: 'Mozilla/5.0 (Linux; Android 14; Pixel 7a) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36' } : { viewport: { width: 1280, height: 720 } });
  await page.addInitScript(patch, !draw);
  let done = false;
  page.on('console', m => {
    const t = m.text();
    if (/^BENCH|^BANKFREI|SCRIPT ERROR|^ERROR|GL_INVALID/.test(t)) console.log(t);
    if (t.startsWith('BENCH done')) done = true;
  });
  page.on('pageerror', e => { if (!done) console.log('pageerror: ' + e.message); });
  const t0 = Date.now();
  await page.goto(url);
  while (!done && Date.now() - t0 < 1500000) await page.waitForTimeout(200);
  await browser.close();
  process.exit(done ? 0 : 1);
})();
