#!/bin/bash
# 關閉／切換壓力測試：在不同時間點直接離開，異常（崩潰碼）要是 0。用法：quit_stress.sh <godot> [次數]
cd "$(dirname "$0")/.."; n=${2:-24}; bad=0
cat > /tmp/rift_quit.gd <<'G'
extends SceneTree
var n := 0
var at := 0
func _initialize() -> void:
	at = int(OS.get_environment("AT"))
	RiftGame.mode = "field"
	RiftGame.level = ["plains", "forest"][at % 2]
	change_scene_to_file("res://rift.tscn")
func _process(_d: float) -> bool:
	n += 1
	if n == at and at % 3 == 0:
		change_scene_to_file("res://menu.tscn")
	return n >= at + (12 if at % 3 == 0 else 0)
G
for i in $(seq 1 $n); do
  ( AT=$((i * 7 % 160 + 3)) timeout 60 "$1" --headless --path . --audio-driver Dummy -s /tmp/rift_quit.gd -- --rift-auto </dev/null >/tmp/rq_$i.log 2>&1; c=$?; [ $c -ne 0 ] && echo "異常 $i 代碼 $c"; grep -a "SCRIPT ERROR" -A1 /tmp/rq_$i.log | head -2 ) &
  [ $((i % 4)) -eq 0 ] && wait
done; wait; echo "QUIT 測試 $n 次完"
