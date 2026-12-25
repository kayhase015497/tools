#!/bin/bash
# 雲端測試：dev_run.sh <測試腳本.gd> [遊戲參數...]。腳本自己拍照並 quit。環境變數 RES=960x540、OUT=輸出資料夾
GODOT=${GODOT:-/tmp/gd/Godot_v4.7-stable_linux.x86_64}; ROOT=$(cd "$(dirname "$0")/.." && pwd); s=$(realpath "$1"); shift; cd "$ROOT"; R=${RES:-960x540}
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver vulkan --resolution $R --fixed-fps 30 --audio-driver Dummy -- --dev="$s" --demo-cam "$@" 2>&1 | grep --line-buffered -vE "^Godot Engine|^Vulkan|^$|resources still in use|WARNING: .*leaked|at: (cleanup|clear|_process|flush)"
