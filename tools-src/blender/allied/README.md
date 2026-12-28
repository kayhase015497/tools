# 聯軍大艦（程序硬表面建模）

取代 TRIPO 模型。構型與錨點依舊模型量測，外觀依官方圖。只需要 `bpy`（pip 版）與 numpy、Pillow。

1. `python textures.py tex [hull|ceram|trim]`：共用貼圖（鋼板、陶瓷、細節圖集）。改了要轉成 webp 放進 `assets/space-war/v3/tex/`
2. `python ship_X.py <舊模型_v3.glb> tex out/X.glb all`：完整艦、`_lod`、斷面 `_caps_A/B/C`、`_planes.json`。舊模型只拿錨點（無畏艦另沿用穹頂城市）
3. `./install.sh out <含 node_modules 的夾> ipc=ipc cruiser=cruiser ipc_sid=sid hss=hss xzd=xzd frigate=frigate`：壓縮後裝進網頁與 Godot，重建 `ships.vg`（需要 Node 22.15 以上）
4. `godot/` 跑一次 `--import`；若曾匯入失敗，先刪掉 `.import` 裡的 `valid=false`

材質只有名稱，貼圖由遊戲端掛上：網頁 `legacy/sw-ax.js`、Godot `scripts/ax_mat.gd`。
模型預先切成 6 段（名稱結尾 `_0`～`_5`），炸斷時依 `planes.json` 的方案分組。
- `kit.py`：建模工具（裝甲板、弧面蒙皮、刀翼、掃掠、屋頂、砲塔、天線…）。`mat=3` 是白陶瓷，自動改成大片少縫。
- `city.py`：仙舟無畏級的穹頂城市。先跑一般版，再跑 `AX_HI=1 python ship_xzd.py … out/xzd_hi.glb`（約 2 分鐘），`install.sh` 會自動把高細節版放進 `ships.vg`。
