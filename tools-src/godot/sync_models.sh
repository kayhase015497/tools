#!/bin/sh
# 把網頁版的 GLB 艦艇模型同步到 Godot 專案（assets/space-war/models → godot/assets/models）。用法：sh tools-src/godot/sync_models.sh
for m in butterfly fighter whale; do cp "assets/space-war/models/$m.glb" "godot/assets/models/$m.glb"; done
# 這八艘用網頁 v3 的精雕版（refine_*.py 產生）
for m in cruiser ipc hss frigate ipc_fighter ipc_sid xzd moon; do cp "assets/space-war/models/${m}_v3.glb" "godot/assets/models/$m.glb"; done
# 鐵墓精雕版（build_irontomb.py；帶骨架與動畫）
cp assets/space-war/models/irontomb_v3.glb godot/assets/models/irontomb.glb
# 近身場景（build 52 起）
for m in cockpit hands body hangar aft tug; do cp "assets/space-war/models/${m}_v3.glb" "godot/assets/models/$m.glb"; done
