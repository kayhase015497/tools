/* 共用測試骨架：open(query, {w,h,ms}) → page；snap(page, name)；errs */
const { chromium } = require('playwright'); const fs = require('fs');
const errs = []; let b;
async function open(query, o = {}) {
  b = b || await chromium.launch({ args: ['--js-flags=--expose-gc', '--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--no-sandbox'] });
  const pg = await b.newPage({ viewport: { width: o.w || 960, height: o.h || 540 } }); pg._ms = o.ms || 100;
  pg.on('pageerror', e => errs.push('PAGEERR ' + e.message + ' ' + (e.stack || '').split('\n')[1])); pg.on('console', m => { if (m.type() === 'error' && !/Failed to load|fonts/.test(m.text())) errs.push(m.text().slice(0, 300)); if (o.log) console.log('>', m.text().slice(0, 1500)); });
  await pg.route(/fonts\.(googleapis|gstatic)/, r => r.abort());
  await pg.addInitScript(() => { if (window.gc) setInterval(() => gc(), 1500); Element.prototype.requestPointerLock = function () {}; }); await pg.addInitScript((ms) => { let s = 7; Math.random = () => { s = (s * 16807) % 2147483647; return s / 2147483647; }; if (ms) window.requestAnimationFrame = (cb) => setTimeout(() => cb(performance.now()), ms); }, o.ms || 0);
  await pg.goto((process.env.BASE || 'http://localhost:8765') + '/gadget/space-war-battle-v3.html?scale=1&' + query);
  await pg.waitForFunction('window.battleDebug && window.battleDebug.ready', null, { timeout: 120000, polling: 300 }).catch((e) => { console.log(errs.join('\n')); throw e; }); if (!o.cine) await pg.evaluate(() => { if (typeof DIR !== 'undefined') { DIR.pref = false; LAUNCH.pref = 'off'; } }); return pg;
}
const snap = async (pg, name) => { await pg.evaluate(() => new Promise((r) => { let n = 3; const f = () => (--n ? requestAnimationFrame(f) : r()); requestAnimationFrame(f); })); const u = await pg.evaluate(() => SW2.snap()); fs.writeFileSync(__dirname + '/' + name + '.png', Buffer.from(u.split(',')[1], 'base64')); };
const done = async () => { console.log(errs.slice(0, 8).join('\n') || 'no errors'); if (b) await b.close(); };
module.exports = { open, snap, done, errs };
process.on('unhandledRejection', (e) => { console.log('ERRS', errs.join('\n')); console.log(String(e).slice(0, 600)); process.exit(1); });
