#!/bin/sh
# 把網頁版的 GLB 艦艇模型同步到 Godot 專案（assets/space-war/models → godot/assets/models）。用法：sh tools-src/godot/sync_models.sh
for m in butterfly irontomb moon; do cp "assets/space-war/models/$m.glb" "godot/assets/models/$m.glb"; done
# 這九艘用網頁 v3 的精雕版（refine_*.py 產生）
for m in cruiser ipc hss frigate fighter ipc_fighter ipc_sid whale xzd; do cp "assets/space-war/models/${m}_v3.glb" "godot/assets/models/$m.glb"; done
