#!/bin/bash
# 戰鬥中隨機時刻離開遊戲，看會不會當機（約 3 分鐘）。用法：quit_stress.sh [次數，預設 40]；最後的「異常」要是 0
GODOT=${GODOT:-/tmp/gd/Godot_v4.7-stable_linux.x86_64}; H=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d); N=${1:-40}; bad=0; cd "$H/../../../godot"
one(){ M=q QN=$1 timeout 60 "$GODOT" --headless --path . --fixed-fps 60 -- --dev="$H/quit_stress.gd" --demo-cam --auto-start=${MODE:-clash} > "$T/$1.log" 2>&1; echo $? > "$T/$1.x"; }
for ((i=0;i<N;i+=4)); do for j in 0 1 2 3; do one $((400+(i+j)*37)) & done; wait; done 2>/dev/null
for f in "$T"/*.x; do [ "$(cat "$f")" = 0 ] || { bad=$((bad+1)); echo "$f $(cat "$f")"; }; done; echo "異常 $bad / $N"
