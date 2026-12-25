# Godot 移植清單（網頁 v3 build 31～49 的內容）

> **已於 2026-12-25 全部完成（Godot build 50～58，見 `GODOT-AAA-PLAN.md`）**，以下保留作對照。依「效果 ÷ 工作量」排序。模型原始檔在 `assets/space-war/models/`（未壓縮的 GLB，Godot 可直接匯入；`models/pack/` 是網頁專用的壓縮版，不要用）。

| 順序 | 項目 | 資產 | 要做的事 | 規模 |
|---|---|---|---|---|
| 1 | 流體模擬爆炸 | `v3/tex/boom_a.webp`、`boom_b.webp` | 著色器照 `engine/boom-mat.js`：36 格插值、兩方向受光、熱度上色 | 小 |
| 2 | 座艙、手套、身體 | `cockpit_v3`、`hands_v3`、`body_v3` | 三平面漆面著色器（`engine/cabin-mat.js`）、手部 IK（`sw-hands.js`，剛性綁骨） | 大 |
| 3 | 機庫與彈射 | `hangar_v3` | 光照已烘在頂點色 A；狀態機照 `sw-launch.js` | 大 |
| 4 | 頭部慣性、環顧、擊毀 PoV | — | `sw-pov.js`、`sw-cockfx.js` | 中 |
| 5 | 艦體受損與瀕死 | — | `nodes.js` 的 `damageize`、`battle-sim.js` 的 `doomShip` | 中 |
| 6 | 降落整補、補給無人機 | `aft_v3`（Drone） | `sw-dock.js` | 中 |
| 7 | 離座走動、後艙、戰況桌 | `aft_v3` | `sw-walk.js` | 中 |
| 8 | 電影鏡頭、會戰開場、拍照模式 | — | `sw-director.js` | 中 |
| 9 | 空間站交通艇 | `tug_v3` | `sw-traffic.js` | 小 |
| 10 | 新音效 | `fpv/sfx3/` | 引擎三層、艙內外分流、HRTF 用 Godot 內建 3D 音效取代 | 小 |

Godot 可以做得比網頁好的地方：座艙與機庫即時陰影、體積霧、GPU 粒子、真正的景深。
