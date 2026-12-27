#!/bin/sh
# 把網頁版的 GLB 艦艇模型同步到 Godot 專案（assets/space-war/models → godot/assets/models）。用法：sh tools-src/godot/sync_models.sh
for m in butterfly irontomb fighter whale; do cp "assets/space-war/models/$m.glb" "godot/assets/models/$m.glb"; done
# 聯軍六艘（cruiser ipc hss frigate ipc_sid xzd）改由 tools-src/blender/allied/install.sh 直接裝進 Godot，不從這裡複製
for m in ipc_fighter moon; do cp "assets/space-war/models/${m}_v3.glb" "godot/assets/models/$m.glb"; done
# 近身場景（build 52 起）
for m in cockpit hands body hangar aft tug; do cp "assets/space-war/models/${m}_v3.glb" "godot/assets/models/$m.glb"; done
