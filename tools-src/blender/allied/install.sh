#!/bin/bash
# 把 ship_*.py 的成品裝進兩個遊戲：install.sh <輸出夾> <含 gltf-transform 的 node_modules 上層夾> 名稱=輸出名 …（例：ipc=ipc）
set -e; O=$(realpath "$1"); N=$(realpath "$2"); shift 2; R=$(cd "$(dirname "$0")/../../.." && pwd); M=$R/assets/space-war/models; cp "$R/tools-src/pack/pack_glb.mjs" "$N/pack_glb.mjs"; T=$(mktemp -d); mkdir -p "$T/a" "$T/b"
for kv in "$@"; do k=${kv%%=*}; o=${kv##*=}; cp "$O/$o.glb" "$T/a/${k}_v3.glb"; [ -f "$M/${k}_lod.glb" ] && cp "$O/${o}_lod.glb" "$T/a/${k}_lod.glb"; for p in A B C; do [ -f "$O/${o}_caps_$p.glb" ] && cp "$O/${o}_caps_$p.glb" "$T/b/${k}_caps_$p.glb"; done; rm -f $M/pack/frag/${k}_frag_*.glb; done
(cd "$N" && node pack_glb.mjs "$M/pack" "$T"/a/*.glb | tail -1; node pack_glb.mjs "$M/pack/frag" "$T"/b/*.glb | tail -1)
python3 - "$O" "$M/pack/frag" "$R/godot/data" "$@" <<'P'
import json,sys,os
O,F,G=sys.argv[1:4]; pj=F+'/planes.json'; cj=F+'/cuts.json'; J=json.load(open(pj)) if os.path.exists(pj) else {}; C=json.load(open(cj))
for kv in sys.argv[4:]:
    k,o=kv.split('=')
    if not os.path.exists(f'{O}/{o}_planes.json'): continue
    d=json.load(open(f'{O}/{o}_planes.json')); J[k]=dict(len=d['len'],plans=d['plans'],planes=d['planes'])
    for p,v in d['cuts'].items(): C[f'{k}_frag_{p}']=v
for f in (pj,G+'/frag_planes.json'): json.dump(J,open(f,'w'),separators=(',',':'))
for f in (cj,G+'/frag_cuts.json'): json.dump(C,open(f,'w'),separators=(',',':'))
P
# 有 <名稱>_hi.glb（AX_HI=1 產生，目前只有 xzd 的城市）時，虛擬幾何用高細節版
# Godot：只量化（讀不了 meshopt），斷面照舊，並重建虛擬幾何 ships.vg；裝完在 godot/ 跑一次 --import
cp "$R/tools-src/pack/quant_godot.mjs" "$N/quant_godot.mjs"; mkdir -p "$T/c" "$T/d"; GM=$R/godot/assets/models
for kv in "$@"; do k=${kv%%=*}; cp "$T/a/${k}_v3.glb" "$T/c/$k.glb"; done
(cd "$N" && node quant_godot.mjs "$GM" "$T"/c/*.glb >/dev/null 2>&1); ls "$T"/b/*.glb >/dev/null 2>&1 && cp "$T"/b/*.glb "$GM/frag/"
cp "$R"/assets/space-war/v3/tex/ax_*.webp "$R/godot/assets/tex/"
cp "$R/tools-src/vgeo/build_vgeo.mjs" "$N/build_vgeo.mjs"; (cd "$N" && node build_vgeo.mjs "$R/godot/data/vgeo/ships.vg" $(for k in cruiser frigate hss ipc ipc_sid xzd moon whale fighter ipc_fighter butterfly; do f=$GM/$k.glb; [ -f "$O/${k}_hi.glb" ] && f=$O/${k}_hi.glb; echo $k=$f; done) | tail -1)
rm -rf "$T"
