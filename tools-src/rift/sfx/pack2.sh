#!/usr/bin/env bash
# build2.py 的成品 → 遊戲用檔。循環聲一定用 ogg（mp3 頭尾會補空白，接縫會斷）。用法：pack2.sh <成品 wav 夾> <godot-rift/assets/sfx>
set -e
for f in "$1"/*.wav; do n=$(basename "$f" .wav); case $n in
  w_small*|w_big*|w_near*|w_far*|s_loop*|g_charge_hold*) ffmpeg -y -v error -i "$f" -c:a libvorbis -q:a 4 -map_metadata -1 "$2/$n.ogg";;
  s_drone*|s_heart*|s_suck*|s_whoosh*|a_shotgun*|a_pierce*) ;;   # 目前沒用到
  *) ffmpeg -y -v error -i "$f" -c:a libmp3lame -b:a 160k -map_metadata -1 "$2/$n.mp3";; esac; done
