/* 把網頁 v3 打包成 Bilibili Toy 可上傳的 zip。不改動網站本身的檔案。
 * 用法：npm i && node build_toy.mjs <輸出資料夾> [--no-bgm] [--no-story-voice]
 * 簡繁兩套腳本（legacy／legacy-t），共用模型、語音、音效；預設簡體，語言選單可切換（使用者 2026-12-29 指定）。
 * 與網站版的差別：預設簡體介面、字型內建、小音檔合併、手機提示、滑鼠鎖定備援 */
import fs from 'node:fs'; import os from 'node:os'; import { execFileSync } from 'node:child_process'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
import * as esbuild from 'esbuild'; import * as acorn from 'acorn'; import { ancestor } from 'acorn-walk'; import * as OpenCC from 'opencc-js'; import subsetFont from 'subset-font'; import { zipSync } from 'fflate';
const ARG = process.argv.slice(2), STORY = !ARG.includes('--no-story-voice'), NOBGM = ARG.includes('--no-bgm');   // --no-story-voice：劇情角色只留字幕；--no-bgm：不放遊戲原聲音樂（官方要求移除時用）
const HERE = path.dirname(fileURLToPath(import.meta.url)), ROOT = path.resolve(HERE, '../..'), SW = path.join(ROOT, 'assets/space-war'), OUT = path.resolve(ARG[0] || 'toy-out'), DIR = path.join(OUT, 'site'), G = path.join(DIR, 'g');
fs.rmSync(DIR, { recursive: true, force: true }); for (const d of ['legacy', 'legacy-t', 'tex', 'fonts']) fs.mkdirSync(path.join(G, d), { recursive: true });
const rd = (p) => fs.readFileSync(p, 'utf8'), swap = (s, a, b) => { if (!s.includes(a)) throw new Error('找不到：' + a); return s.split(a).join(b); };

const BGM = NOBGM ? null : path.join(ROOT, 'assets/irontomb-bgm.mp3');

/* ── 繁轉簡：逐一看字串，日文韓文不碰 ── */
const cc = OpenCC.Converter({ from: 'twp', to: 'cn' }), HAN = /[\u3400-\u9fff]/, KANA = /[\u3041-\u309f\u30a1-\u30fa]/, HANG = /[\uac00-\ud7af]/;
const chars = new Set(), charsT = new Set(), review = [], ALLZ = [];
const TERM = [['重载引擎', '过载引擎'], ['重载反应炉', '过载反应炉'], ['牠', '它'], ['繁体中文', '简体中文'], ['飞弹', '导弹'], ['铁墓内核', '铁墓核心'], ['台词与设置', '台词与设定'], ['使用桌机鼠标键盘', '使用电脑，以鼠标和键盘操作'], ['左键／空白', '左键／空格'], ['拷贝', '复制'], ['黑塔太空站', '黑塔空间站'], ['超出量表', '超出量程'], ['砲', '炮'], ['调用支持', '呼叫支援'], ['・', '·']];
const JAONLY = /[撃団戦発対応鉄闘弾気図]/;   // 日文專用漢字：繁體原文不會出現
const conv = (s) => TERM.reduce((v, [a, b]) => v.split(a).join(b), cc(s));
function simplify(src, file) {
  const ast = acorn.parse(src, { ecmaVersion: 'latest', sourceType: 'script', allowReturnOutsideFunction: true }), ed = [];
  const has = (n, re) => re.test(src.slice(n.start, n.end));
  const visit = (n, _s, anc) => {
    const raw = src.slice(n.start, n.end); if (!/[\u3400-\u9fff・]/.test(raw) || JAONLY.test(raw) || KANA.test(raw) || HANG.test(raw)) return;
    let why = '';
    for (let i = anc.length - 2; i >= 0; i--) {
      const p = anc[i], c = anc[i + 1];
      if (p.type === 'Property') { const k = p.key.name || p.key.value; if (k === 'ja' || k === 'ko') return; if (k === 'zh') { why = 'zh'; break; } }
      if (p.type === 'AssignmentExpression' && p.left.type === 'MemberExpression') { const k = p.left.property.name || p.left.property.value; if (k === 'ja' || k === 'ko') return; if (k === 'zh') { why = 'zh'; break; } }
      if (p.type === 'ArrayExpression') { const ix = p.elements.indexOf(c), nx = p.elements[ix + 1]; if (nx && has(nx, HANG) && !has(c, HANG) && ix > 0) return; }   // 後面緊接韓文的是日文
    }
    const out = conv(raw); if (out !== raw) { ed.push([n.start, n.end, out]); if (!why) review.push(file + '\t' + raw + '\t' + out); else ALLZ.push(file + '\t' + raw + '\t' + out); }
  };
  ancestor(ast, { Literal: (n, s, a) => { if (typeof n.value === 'string') visit(n, s, a); }, TemplateElement: visit });
  ed.sort((a, b) => b[0] - a[0]); for (const [a, b, t] of ed) src = src.slice(0, a) + t + src.slice(b); return src;
}
const mini = async (s, loader = 'js') => (await esbuild.transform(s, { loader, minifyWhitespace: true, legalComments: 'none', charset: 'utf8' })).code;

/* ── 啟動器與引擎：打成一個模組 ── */
const V3 = path.join(SW, 'v3'), TH = path.join(SW, 'v2/vendor/three');
let boot = rd(path.join(V3, 'boot.js')); boot = swap(boot, "new URL('../v2/legacy/', import.meta.url)", "new URL('./legacy/', import.meta.url)"); boot = boot.split("new URL('./legacy/', import.meta.url)").join("new URL(window.TOY_HANT ? './legacy-t/' : './legacy/', import.meta.url)");
const files = [...boot.match(/const FILES = \[([^\]]+)\]/)[1].matchAll(/'([^']+)'/g)].map((m) => m[1]), v3set = new Set([...boot.match(/V3_FILES = new Set\(\[([^\]]+)\]/)[1].matchAll(/'([^']+)'/g)].map((m) => m[1]));
const BUILD = +boot.match(/const BUILD = (\d+)/)[1];
await esbuild.build({ stdin: { contents: simplify2(boot), resolveDir: V3, sourcefile: 'boot.js' }, bundle: true, format: 'esm', target: 'es2022', minifyWhitespace: true, legalComments: 'none', charset: 'utf8', outfile: path.join(G, 'boot.js'), plugins: [{ name: 'three', setup(b) {
  const map = { three: 'build/three.webgpu.js', 'three/webgpu': 'build/three.webgpu.js', 'three/tsl': 'build/three.tsl.js' };
  b.onResolve({ filter: /^three($|\/)/ }, (a) => ({ path: path.join(TH, map[a.path] || a.path.replace('three/addons/', 'examples/jsm/')) }));
  b.onLoad({ filter: /v3[\\/]engine[\\/].*\.js$/ }, (a) => ({ contents: rd(a.path).split("'../tex/").join("'./tex/"), loader: 'js' }));
} }] });
function simplify2(s) { return s.replace(/'([^'\n]*[\u3400-\u9fff][^'\n]*)'|`([^`]*[\u3400-\u9fff][^`]*)`/g, (m) => (m === "'開'" || m === "'關'" ? `(window.TOY_HANT ? ${m} : ${conv(m)})` : conv(m))); }
for (const f of fs.readdirSync(path.join(V3, 'tex'))) fs.copyFileSync(path.join(V3, 'tex', f), path.join(G, 'tex', f));

/* ── 遊戲腳本 ── */
const P = [['../assets/space-war/models/pack/', './g/models/'], ['../assets/space-war/voice/', './g/voice/'], ['../assets/space-war/fpv/sfx3/', './g/sfx/'], ['../assets/space-war/models/', './g/models/']];
for (const f of files) {
  let s = rd(path.join(v3set.has(f) ? path.join(V3, 'legacy') : path.join(SW, 'v2/legacy'), f + '.js')); for (const [a, b] of P) s = s.split(a).join(b);
  if (f === 'sw-ax') s = swap(swap(swap(s, "'../assets/space-war/'", "'./g/'"), "'v3/tex/'", "'tex/'"), "'models/pack/", "'models/");   // 聯軍艦共用貼圖與斷面
  if (f === 'battle-main') s = swap(s, "'../assets/space-war/v3/music/eyes-in-the-void.mp3'", BGM ? "'./g/bgm.mp3'" : 'null');   // 蟲群配樂 3.7 MB：Toy 不放（使用者 2026-12-31 指定，空間留給語音），沿用主題曲
  if (f === 'sw-radio') s = swap(s, 'const THV = {', "const THV = { only: 'zh',");   // 主題語音只有中文
  if (f === 'sw-swarm') s = s.replace(/  for \(const l in STR\) if \(STR\[l\]\.legal\) STR\[l\]\.legal \+= .*\n/, '');   // 沒放這首，就不列它的版權說明
  if (f === 'battle-main') s = swap(s, "'../assets/irontomb-bgm.mp3'", BGM ? "'./g/bgm.mp3'" : 'null');   // 官方原聲不放進上傳包
  if (!BGM) s = s.replace(/<b>M<\/b> [^<']*?[　・·]\s*(?=<b>)/g, '')
  if (f === 'sw-settings' && !BGM) s = swap(s, "['music', 'volMusic'], ", '');
  if (f === 'battle-core' && !STORY) s = s.replace(/c\.voice = '[^;]+;/, 'c.voice = null;');   // 只顯示字幕，節奏照舊
  if (f === 'battle-core' && !BGM) s = s.replace(/(<br\/>)?(Music: |配樂：|BGM：|음악: ?)[^'。.]*?HOYO-MiX[。.]\s*/g, '$1');
  const trad = await mini(s); for (const c of trad) charsT.add(c); fs.writeFileSync(path.join(G, 'legacy-t', f + '.js'), trad);   // 繁體版：原文
  if (f === 'battle-ui') s = swap(s, "zh: 'zh-Hant'", "zh: 'zh-Hans'");
  s = simplify(s, f).split('Noto Sans TC').join('Noto Sans SC'); if ((BGM ? /\.\.\/assets/ : /HOYO-MiX|\.\.\/assets/).test(s.replace(/\/\*[\s\S]*?\*\/|\/\/.*$/gm, ''))) throw new Error('殘留官方音樂標註或舊路徑：' + f);
  if (f === 'battle-core' && !STORY && /g\/voice/.test(s)) throw new Error('劇情配音仍被引用');
  const m = await mini(s); for (const c of m) chars.add(c); fs.writeFileSync(path.join(G, 'legacy', f + '.js'), m);
}

/* ── 模型、合併音檔 ── */
if (BGM) fs.copyFileSync(BGM, path.join(G, 'bgm.mp3'));
fs.cpSync(path.join(SW, 'models/pack'), path.join(G, 'models'), { recursive: true });
const idx = {}, pk = (name, list) => { let off = 0; const parts = []; for (const [key, file] of list) { const b = fs.readFileSync(file); idx[key] = [name, off, b.length]; off += b.length; parts.push(b); } fs.writeFileSync(path.join(G, name + '.dat'), Buffer.concat(parts)); };
const ls = (d) => fs.readdirSync(path.join(SW, d)).filter((f) => /\.(mp3|json)$/.test(f)).sort();
/* 主題無線電（build 106）四語共 16 MB 放不下：只放中文、降到 24 kbps；英日韓只有字幕 */
const THEME = /^(sw|tb)_/, TMPV = fs.mkdtempSync(path.join(os.tmpdir(), 'toyv-')), small = (f) => { const o = path.join(TMPV, path.basename(f)); execFileSync('ffmpeg', ['-y', '-v', 'error', '-i', f, '-ac', '1', '-ar', '16000', '-c:a', 'libmp3lame', '-b:a', '24k', o]); return o; };
for (const l of ['zh', 'en', 'ja', 'ko']) pk('voice-' + l, [...(STORY ? ls('voice/' + l) : []).map((f) => [`voice/${l}/${f}`, path.join(SW, 'voice', l, f)]), ...ls('voice/radio/' + l).filter((f) => l === 'zh' || !THEME.test(f)).map((f) => [`voice/radio/${l}/${f}`, THEME.test(f) ? small(path.join(SW, 'voice/radio', l, f)) : path.join(SW, 'voice/radio', l, f)])]);
pk('voice-pilot', ls('voice/pilot').map((f) => ['voice/pilot/' + f, path.join(SW, 'voice/pilot', f)])); pk('sfx', ls('fpv/sfx3').map((f) => ['sfx/' + f, path.join(SW, 'fpv/sfx3', f)]));

/* ── index.html ── */
let h = rd(path.join(ROOT, 'gadget/space-war-battle-v3.html'));
h = h.replace(/<link rel="preconnect"[^>]*>\n?/, '').replace(/<link href="https:\/\/fonts[^>]*>\n?/, '<link rel="stylesheet" href="./g/fonts/fonts.css"/>\n').replace(/<!--[\s\S]*?-->\n?/g, '').replace(/<script type="importmap">[\s\S]*?<\/script>\n?/, '').replace(/<link rel="modulepreload"[^>]*>\n?/g, '');
h = swap(h, '<script type="module" src="../assets/space-war/v3/boot.js"></script>', `<script type="module">await window.TOY_READY; import('./g/boot.js?b=${BUILD}').catch((e) => { BOOT.fail(); throw e; });</script>`);
h = swap(h, '</style>', '  #toy-pc { position: fixed; inset: 0; z-index: 99; background: #05070d; padding: clamp(24px, 7vw, 72px); display: flex; flex-direction: column; justify-content: center; align-items: flex-start; gap: 18px; }\n  #toy-pc h1 { font-size: clamp(26px, 7vw, 44px); line-height: 1.2; } #toy-pc p { font-size: 16px; line-height: 1.7; color: var(--dim); max-width: 32em; } #toy-pc button { min-height: 48px; padding: 0 22px; font: inherit; color: var(--cyan); background: none; border: 1px solid var(--line); }\n</style>');
h = h.replace(/<title>.*?<\/title>/, '<title>翁法罗斯终章 · 会战</title>').replace('<html lang="en">', '<html lang="zh-Hans">').split('Noto Sans TC').join('Noto Sans SC');
h = h.replace(/zh: (\['翁法[^\]]*\])/, (m, a) => `zh: window.TOY_HANT ? ${a} : ${conv(a)}`).replace(/(<script>)([\s\S]*?)(<\/script>)/g, (m, a, b, c) => a + '\n' + b.replace(/\/\*[\s\S]*?\*\//g, '') + c).replace(/\/\*[^*]*[\u3400-\u9fff][^*]*\*\//g, '');
const shim = await mini(rd(path.join(HERE, 'shim.js')).replace('__INDEX__', JSON.stringify(idx))); fs.writeFileSync(path.join(G, 'shim.js'), shim);
h = swap(h, '<div id="b-boot"', '<script src="./g/shim.js"></script>\n<div id="b-boot"'); fs.writeFileSync(path.join(DIR, 'index.html'), h);
for (const c of h + shim + rd(path.join(G, 'boot.js')).replace(/[\x00-\x7f]+/g, '')) { chars.add(c); charsT.add(c); } for (let i = 32; i < 127; i++) { chars.add(String.fromCharCode(i)); charsT.add(String.fromCharCode(i)); }

/* ── 字型：只留用得到的字 ── */
const FC = path.join(OUT, 'fontcache'); fs.mkdirSync(FC, { recursive: true });
const FONT = [['Noto Sans SC', 'notosanssc/NotoSansSC%5Bwght%5D.ttf', '400 700', 1], ['Noto Sans TC', 'notosanstc/NotoSansTC%5Bwght%5D.ttf', '400 700', 1], ['Noto Sans JP', 'notosansjp/NotoSansJP%5Bwght%5D.ttf', '400 700', 1], ['Noto Sans KR', 'notosanskr/NotoSansKR%5Bwght%5D.ttf', '400 700', 1], ['Space Mono', 'spacemono/SpaceMono-Regular.ttf', '400'], ['Space Mono', 'spacemono/SpaceMono-Bold.ttf', '700']];
let css = ''; const text = [...chars].join('');
for (const [fam, url, w, vf] of FONT) {
  const n = path.basename(decodeURIComponent(url)).replace(/\[.*|\.ttf/g, ''), c = path.join(FC, n + '.ttf'); if (!fs.existsSync(c)) { const r = await fetch('https://raw.githubusercontent.com/google/fonts/main/ofl/' + url); if (!r.ok) throw new Error('字型下載失敗 ' + url); fs.writeFileSync(c, Buffer.from(await r.arrayBuffer())); }
  const use = fam === 'Noto Sans KR' ? [...chars].filter((x) => HANG.test(x) || x < '\u3000').join('') : fam === 'Noto Sans JP' ? [...chars].filter((x) => !HANG.test(x)).join('') : fam === 'Noto Sans TC' ? [...charsT].join('') : text;
  fs.writeFileSync(path.join(G, 'fonts', n + '.woff2'), await subsetFont(fs.readFileSync(c), use, { targetFormat: 'woff2', ...(vf ? { variationAxes: { wght: { min: 400, max: 700 } } } : {}) }));
  css += `@font-face{font-family:'${fam}';font-weight:${w};font-display:swap;src:url(./${n}.woff2) format('woff2')}\n`;
}
fs.writeFileSync(path.join(G, 'fonts/fonts.css'), css);
fs.writeFileSync(path.join(G, 'licenses.txt'), 'three.js (MIT)\n' + rd(path.join(TH, 'LICENSE')) + '\n\nmeshoptimizer (MIT) (c) Arseny Kapoulkine\nNoto Sans SC / TC / JP / KR, Space Mono: SIL Open Font License 1.1 https://openfontlicense.org\n');

/* ── 檢查與壓縮 ── */
const all = []; (function w(d) { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); e.isDirectory() ? w(p) : all.push(p); } })(DIR);
const OKX = /\.(html|css|js|json|txt|mp3|webp|png|woff2|glb|dat)$/, bad = all.filter((f) => !OKX.test(f)); if (bad.length) throw new Error('不允許的格式：' + bad);
const z = {}; let raw = 0; for (const f of all) { const b = fs.readFileSync(f); raw += b.length; z[path.relative(DIR, f).split(path.sep).join('/')] = [new Uint8Array(b), { level: /\.(js|html|css|json|txt)$/.test(f) ? 9 : 6 }]; }
const zip = path.join(OUT, `space-war-toy-b${BUILD}${STORY ? '' : '-novoice'}${BGM ? '' : '-nobgm'}.zip`); fs.writeFileSync(zip, zipSync(z)); fs.writeFileSync(path.join(OUT, 'review.txt'), review.concat('=== zh', ALLZ).join('\n'));
const hosts = {}; for (const f of all.filter((f) => /\.(js|html|css)$/.test(f))) for (const m of rd(f).matchAll(/https?:\/\/[\w.-]+/g)) (hosts[m[0]] = hosts[m[0]] || new Set()).add(path.basename(f));
console.log(`檔案 ${all.length}｜解壓 ${(raw / 1048576).toFixed(1)} MB｜zip ${(fs.statSync(zip).size / 1048576).toFixed(1)} MB｜字元 ${chars.size}｜待覆核字串 ${review.length}`); console.log('外部網址', Object.entries(hosts).map(([k, v]) => k + ' ← ' + [...v]).join('; ') || '無');
