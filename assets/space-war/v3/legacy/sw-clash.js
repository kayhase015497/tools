/* sw-clash.js — v3 build 11：會戰模式（沒有鐵墓的艦隊對決，有勝負；規則同 Godot 版）
 * 開場 3 波，之後每 42 秒增派一波，共 CLASH_WAVES 波；敵軍全滅即勝，黑塔空間站陷落即敗。 */
'use strict';
const CLASH_WAVES = 8;
const CLASH = { result: '', t: 0 };
// 平衡（只影響會戰）：敵軍耐久／傷害／每波數量倍率、聯軍增援間隔（秒）。目標：放著不管會輸或險勝，玩家的指揮與戰果有影響
const CLASH_BAL = { hp: 2.22, dmg: 2.63, count: 1.5, reinf: 45, strike: 2 };
const CLASH_HELLO = ['Fleet clash — destroy the Antimatter Legion fleet. Protect the HSS.', '艦隊會戰——殲滅反物質軍團艦隊，保護黑塔空間站。'];
const CLASH_LAST = ['Final Legion wave inbound!', '反物質軍團最後一波來襲！'];
const CLASH_STR = {
  en: { clash: 'Fleet clash · 8 waves', hssBar: 'HERTA STATION', objClash: 'Destroy the Legion fleet · protect the HSS', hintClash: 'No Irontomb. Eight enemy waves — wipe them out to win; lose the Herta Space Station and it is over.', win: 'VICTORY — the Legion fleet is destroyed', lose: 'DEFEAT — the Herta Space Station has fallen', stats: (k, p, t, f) => `Kills ${k} · yours ${p} · time ${t} · ships left ${f}`, again: 'Play again' },
  zh: { clash: '會戰 · 8 波', hssBar: '黑塔空間站耐久', objClash: '殲滅軍團艦隊・保護黑塔空間站', hintClash: '沒有鐵墓。敵軍共八波，全數殲滅即勝；黑塔空間站陷落即敗。', win: '勝利——反物質軍團艦隊已被殲滅', lose: '敗北——黑塔空間站陷落', stats: (k, p, t, f) => `擊毀 ${k} · 你的戰果 ${p} · 耗時 ${t} · 殘存艦艇 ${f}`, again: '再打一場' },
  ja: { clash: '会戦 · 8波', hssBar: 'ステーション耐久', objClash: '軍団艦隊を殲滅・ヘルタ宇宙ステーションを守れ', hintClash: '鉄墓なし。敵は全8波。殲滅すれば勝利、ステーションが陥落すれば敗北。', win: '勝利——反物質軍団の艦隊を殲滅', lose: '敗北——ヘルタ宇宙ステーション陥落', stats: (k, p, t, f) => `撃破 ${k} · あなた ${p} · 時間 ${t} · 残存艦 ${f}`, again: 'もう一度' },
  ko: { clash: '회전 · 8웨이브', hssBar: '정거장 내구도', objClash: '군단 함대를 섬멸하고 헤르타 우주 정거장을 지켜라', hintClash: '아이언툼 없음. 적 8웨이브를 섬멸하면 승리, 정거장이 함락되면 패배.', win: '승리——반물질 군단 함대 섬멸', lose: '패배——헤르타 우주 정거장 함락', stats: (k, p, t, f) => `격파 ${k} · 당신 ${p} · 시간 ${t} · 남은 함선 ${f}`, again: '다시 하기' }
};
for (const l in CLASH_STR) Object.assign(STR[l], CLASH_STR[l]);
STATIC_TR[CLASH_HELLO[0]] = ['艦隊会戦——反物質軍団の艦隊を殲滅せよ。ステーションを守れ。', '함대 회전——반물질 군단 함대를 섬멸하라. 정거장을 지켜라.'];
STATIC_TR[CLASH_LAST[0]] = ['軍団の最終波が接近！', '군단의 마지막 웨이브 접근!'];

/* 突擊隊：第 2 波起，每波另有母艦直接虛空躍遷到空間站旁——逼你回防 */
const CLASH_STRIKE = ['Legion strike group jumping in on the Space Station!', '反物質軍團突擊隊躍遷至空間站旁！回防！'];
STATIC_TR[CLASH_STRIKE[0]] = ['軍団の強襲部隊がステーション近傍にワープ！', '군단 기습부대가 정거장 근처로 도약!'];
function clashStrike() {
  const hss = allies.find((a) => a.kind === 'hss' && !a.dead); if (!hss || G.wave < 2) return;
  const n = Math.round((1 + Math.floor(G.wave / 3)) * (1 + (FSC() - 1) * 0.8) * CLASH_BAL.strike);
  const base = Math.random() * TAU;
  for (let i = 0; i < n; i++) {
    const a = base + i * 0.5, r = rnd(1900, 2600), x = hss.x + Math.cos(a) * r, y = hss.y + rnd(-700, 700), z = hss.z + Math.sin(a) * r, h = Math.atan2(hss.x - x, hss.z - z);
    voidIn(() => { const s = mkShip('whale', x, y, z, h, { k: rnd(0.9, 1.4) }); s.hp = s.hpMax = s.d.hp * (s.scale / s.d.sc) * G.enemyHp; s.striker = true; return s; }, x, y, z, true);
  }
  if (n) say(CLASH_STRIKE[0], CLASH_STRIKE[1], true);
}
/* 上方血條在會戰模式改顯示空間站（護盾＋船體） */
function clashBar() {
  const name = document.querySelector('#b-boss .b-boss-name span'); if (name && name.textContent !== L().hssBar) name.textContent = L().hssBar;
  const h = allies.find((a) => a.kind === 'hss' && !a.dead); return h ? Math.max(0, (h.hp + (h.sh || 0)) / (h.hpMax + (h.shMax || 0))) : 0;
}
/* v3 build 24：結局鏡頭——先繞著空間站（或它爆炸的位置）運鏡，再淡入結算 */
const CINE_SEC = 7;
function clashCamera() {
  const c = CLASH.cine; if (!c) return false;
  const s = (performance.now() - c.t0) / 1000; if (s >= CINE_SEC) { CLASH.cine = null; return false; }
  const az = c.az + s * 0.13, dist = c.dist + s * 240;
  camera.position.set(c.x + dist * Math.sin(az), c.y + 450 + s * 110, c.z + dist * Math.cos(az)); camera.up.set(0, 1, 0); camera.lookAt(c.x, c.y, c.z);
  return true;
}
function clashTick(dt) {
  { const h = allies.find((a) => a.kind === 'hss' && !a.dead); if (h) CLASH.hssAt = { x: h.x, y: h.y, z: h.z }; }
  if (CLASH.result) return;
  CLASH.t += dt;
  if (G.wave < CLASH_WAVES && G.t >= nextWave) { nextWave = G.t + 42; spawnWave(); clashStrike(); if (G.wave === CLASH_WAVES) say(CLASH_LAST[0], CLASH_LAST[1], true); }
  if (CLASH.t < 3) return;
  if (!allies.some((a) => a.kind === 'hss' && !a.dead)) endClash('lose');
  else if (G.wave >= CLASH_WAVES && !G.voidN && !enemies.some((e) => !e.dead)) endClash('win');
}
function endClash(r) {
  CLASH.result = r;
  const t = Math.floor(G.t / 60) + ':' + String(Math.floor(G.t % 60)).padStart(2, '0'), left = allies.filter((a) => !a.dead && a.d.hp > 1000).length;
  const stats = [G.kills, player.kills, t, left];
  say(CLASH_STR.en[r], CLASH_STR.zh[r], r === 'lose');
  if (document.pointerLockElement) document.exitPointerLock();
  const box = document.createElement('div'); box.id = 'b-clash-end';
  box.style.cssText = 'position:absolute;left:0;right:0;top:22%;z-index:23;text-align:center;pointer-events:none;text-shadow:0 0 18px #000,0 0 6px #000';
  const paint = () => { const S = L(); box.innerHTML = `<div style="font-size:clamp(20px,3.6vw,38px);font-weight:700;letter-spacing:.06em;color:${r === 'win' ? '#ffd98a' : '#ff5a6e'}">${S[r]}</div><div style="margin:12px 0 18px;font:14px 'Space Mono',monospace;color:#cfe9ff">${S.stats(...stats)}</div><button class="b-btn" type="button" style="pointer-events:auto">${S.again}</button>`;
    box.querySelector('button').addEventListener('click', () => $('#b-restart').click()); };
  paint(); document.getElementById('b-hud').parentElement.appendChild(box);
  const at = allies.find((a) => a.kind === 'hss' && !a.dead) || CLASH.hssAt || { x: 0, y: TOMB_POS.y, z: 0 };
  CLASH.cine = { t0: performance.now(), x: at.x, y: at.y, z: at.z, az: Math.atan2(camera.position.x - at.x, camera.position.z - at.z), dist: r === 'win' ? 2600 : 2100 };
  box.style.visibility = 'hidden'; box.style.opacity = '0'; box.style.transition = 'opacity 1.4s'; hudShow(false);
  setTimeout(() => { CLASH.cine = null; hudShow(true); box.style.visibility = 'visible'; box.style.opacity = '1'; }, CINE_SEC * 1000);
}

// 標題選單加「會戰」模式鈕
(function () {
  const row = document.getElementById('b-mode'); if (!row) return;
  const b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.dataset.v = 'clash'; b.dataset.i = 'clash'; row.appendChild(b);
  b.addEventListener('click', () => { selMode = 'clash'; setSel('#b-mode', selMode); $('#b-hint-t').textContent = L().hintClash; });
  applyLang(G.lang); setSel('#b-mode', selMode);
})();
