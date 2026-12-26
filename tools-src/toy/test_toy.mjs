/* 模擬 Toy 平台環境測試上傳包。用法：node test_toy.mjs <site 資料夾> [top|nolock|opaque|phone] */
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import { createRequire } from 'node:module';
const { chromium } = createRequire('/')('playwright'), DIR = path.resolve(process.argv[2]), CASES = (process.argv[3] || 'top,nolock,opaque,phone').split(',');
const CDN = 'https://cdn.jsdelivr.net https://unpkg.com https://fonts.googleapis.com', CSP = `default-src 'self'; script-src 'self' 'unsafe-inline' 'wasm-unsafe-eval' ${CDN}; style-src 'self' 'unsafe-inline' ${CDN}; font-src 'self' ${CDN}; img-src 'self' data: blob:; media-src 'self' data: blob:; connect-src 'self' ${CDN}; worker-src 'self' blob:`;
const MT = { html: 'text/html', js: 'text/javascript', css: 'text/css', json: 'application/json', webp: 'image/webp', png: 'image/png', woff2: 'font/woff2', txt: 'text/plain' };
const srv = http.createServer((q, r) => { const u = new URL(q.url, 'http://x'); if (u.pathname === '/host') { r.setHeader('content-type', 'text/html'); return r.end(`<body style="margin:0"><iframe src="/toy/space-war/index.html?r=gl&q=low" sandbox="${u.searchParams.get('s')}" style="border:0;width:100vw;height:100vh"></iframe>`); }
  const f = path.join(DIR, decodeURIComponent(u.pathname.replace('/toy/space-war/', '')) || 'index.html'); if (!u.pathname.startsWith('/toy/space-war/') || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.statusCode = 404; return r.end(); }
  r.writeHead(200, { 'content-type': MT[f.split('.').pop()] || 'application/octet-stream', 'content-security-policy': CSP.replaceAll("'self'", `'self' http://localhost:${srv.address().port}`), 'access-control-allow-origin': '*' }); fs.createReadStream(f).pipe(r); });
await new Promise((k) => srv.listen(0, k)); const B = `http://localhost:${srv.address().port}`; let fail = 0;
for (const c of CASES) {
  const br = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-sandbox', '--autoplay-policy=no-user-gesture-required'] });
  const cx = await br.newContext({ locale: 'zh-CN', viewport: c === 'phone' ? { width: 390, height: 844 } : { width: 960, height: 540 }, ...(c === 'phone' ? { hasTouch: true, isMobile: true } : {}) }), p = await cx.newPage(), err = [], net = new Set();
  p.on('pageerror', (e) => err.push('PAGE ' + e.message.slice(0, 160))); p.on('console', (m) => { if (m.type() === 'error' || /Content Security|載入失敗|加载失败/.test(m.text())) err.push('CON ' + m.text().slice(0, 200)); }); p.on('response', (r) => { net.add(new URL(r.url()).pathname); if (r.status() >= 400 && !/favicon/.test(r.url())) err.push(r.status() + ' ' + r.url()); }); p.on('request', (r) => { if (/^http/.test(r.url()) && !r.url().startsWith(B)) err.push('外連 ' + r.url()); });
  if (c === 'phone') await p.addInitScript(() => { const m = window.matchMedia; window.matchMedia = (q) => /any-pointer: fine/.test(q) ? { matches: false } : m.call(window, q); });
  await p.goto(c === 'nolock' ? B + '/host?s=allow-scripts+allow-same-origin' : c === 'opaque' ? B + '/host?s=allow-scripts' : B + '/toy/space-war/index.html?r=gl&q=low'); await p.waitForTimeout(800);
  const f = c === 'nolock' || c === 'opaque' ? p.frames()[1] : p.mainFrame(); let out = '';
  if (c === 'phone') { out = await f.evaluate(() => document.getElementById('toy-pc')?.innerText.replace(/\n+/g, '｜')); await p.screenshot({ path: path.join(DIR, '../phone.png') }); const big = [...net].filter((u) => /glb|dat|boot/.test(u)); if (!out || big.length) err.push('手機提示異常 ' + big); }
  else {
    let ok = 0; for (let i = 0; i < 180 && !ok; i++) { ok = await f.evaluate(() => !!(window.battleDebug && window.battleDebug.ready && !document.body.classList.contains('booting'))).catch(() => 0); if (!ok) await p.waitForTimeout(300); } if (!ok) err.push('載入逾時 ' + await f.evaluate(() => document.getElementById('b-boot')?.innerText + ' ready=' + (window.battleDebug && window.battleDebug.ready)));
    else {
      await p.screenshot({ path: path.join(DIR, `../${c}_menu.png`) });
      await f.click('#b-go'); await p.waitForTimeout(6000); await p.mouse.move(480, 270); await p.mouse.down(); await p.waitForTimeout(150); await p.mouse.up(); await p.waitForTimeout(400);
      out = await f.evaluate(async () => { const s = { lang: G.lang, html: document.documentElement.lang, lock: !!document.pointerLockElement, noLock: !!window.TOY_NOLOCK, 暫停: G.paused, 字型: [...document.fonts].filter((x) => x.status === 'loaded').map((x) => x.family.replace(/"/g, '')).filter((x, i, a) => a.indexOf(x) === i).join('/') }; const r = await fetch('./g/voice/radio/zh/kill0_0.mp3').then((r) => r.ok ? r.arrayBuffer() : null).catch(() => null); s.語音 = r ? r.byteLength : Object.keys({}).length; s.對話秒數 = CUES.map((c) => +c.dur.toFixed(1)).join(); s.劇情配音 = 0; for (const l of ['zh', 'en', 'ja', 'ko']) { VOICE_SEL = l; applyCueLang(G.lang); for (const c of CUES) if (c.voice) { const b = await (await fetch(c.voice)).arrayBuffer(); const a = await new OfflineAudioContext(1, 1, 44100).decodeAudioData(b); if (Math.abs(a.duration - c.vdur) < 1) s.劇情配音++; } } VOICE_SEL = 'follow'; applyCueLang(G.lang); s.音效 = (await (await fetch('./g/sfx/manifest.json')).json()) ? 'ok' : ''; return s; });
      const h0 = await f.evaluate(() => { window.__mx = 0; addEventListener('mousemove', (e) => { window.__mx += document.pointerLockElement ? Math.abs(e.movementX) : 0; }); return 0; }); await p.mouse.move(600, 300, { steps: 5 }); out.滑鼠操作 = await f.evaluate(() => window.__mx > 0);
      if (c === 'nolock') { await p.keyboard.press('Escape'); await p.waitForTimeout(200); out.Esc暫停 = await f.evaluate(() => G.paused); }
      await p.screenshot({ path: path.join(DIR, `../${c}_play.png`) }); out.音樂 = [...net].some((u) => /bgm/.test(u)); out = JSON.stringify(out);
    }
  }
  console.log(`[${c}]`, out, '請求', net.size, err.length ? '\n   問題 ' + [...new Set(err)].slice(0, 6).join('\n   ') : '無錯誤'); fail += err.length; await br.close();
}
srv.close(); process.exit(fail ? 1 : 0);
