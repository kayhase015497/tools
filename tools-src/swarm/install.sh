#!/bin/bash
# 蟲群模型重建並裝進兩個遊戲：install.sh <暫存夾> <有 bpy 的 python> <含 gltf-transform 的 node_modules 上層夾> [small]（small＝只重做小蟲與王蟲活動零件）
set -e; O=$(realpath "$1"); P=$2; N=$(realpath "$3"); D=$(cd "$(dirname "$0")" && pwd); R=$(cd "$D/../.." && pwd); M=$R/assets/space-war/models; mkdir -p "$O" "$R/godot/data/swarm" "$M/pack/guts"
"$P" "$D/small.py" "$R/godot/data/swarm/bugs.bin" | tail -1; cp "$R/godot/data/swarm/bugs.bin" "$M/pack/bugs.bin"; [ "$4" = small ] && exit 0
"$P" "$D/king.py" "$O" full 2>&1 | tail -1; "$P" "$R/tools-src/blender/space-war/build_struct.py" "$O" king="$O/king.glb" 2>&1 | grep 格長
cp "$R/tools-src/pack/pack_glb.mjs" "$R/tools-src/pack/quant_godot.mjs" "$R/tools-src/vgeo/build_vgeo.mjs" "$N/"; cp "$O/king.glb" "$O/king_v3.glb"
(cd "$N"; node pack_glb.mjs "$M/pack" "$O/king_v3.glb" | tail -1; node pack_glb.mjs "$M/pack/frag" "$O"/king_caps_?.glb | tail -1; node pack_glb.mjs "$M/pack/guts" "$O/king_guts.glb" | tail -1; node quant_godot.mjs "$R/godot/assets/models" "$O/king.glb" | tail -1)
cp "$O"/king_caps_?.glb "$R/godot/assets/models/frag/"; cp "$O/king_guts.glb" "$R/godot/assets/models/guts/"
python3 - "$O" "$R" <<'P'
import json,sys
O,R=sys.argv[1:]; F=R+'/assets/space-war/models/pack/'; d=json.load(open(O+'/king_planes.json')); w=lambda o,*fs:[json.dump(o,open(f,'w'),separators=(',',':')) for f in fs]
J=json.load(open(F+'frag/planes.json')); J['king']=dict(len=d['len'],plans=d['plans'],planes=d['planes']); w(J,F+'frag/planes.json',R+'/godot/data/frag_planes.json')
C=json.load(open(F+'frag/cuts.json')); C.update({f'king_frag_{p}':v for p,v in d['cuts'].items()}); w(C,F+'frag/cuts.json',R+'/godot/data/frag_cuts.json')
S=json.load(open(F+'guts/struct.json')); S['king']=json.load(open(O+'/struct.json'))['king']; w(S,F+'guts/struct.json',R+'/godot/data/hull_struct.json')
P
V=$R/godot/data/vgeo/ships.vg; cp "$V" "$O/base.vg"; (cd "$N"; node build_vgeo.mjs "$V" --base="$O/base.vg" king="$R/godot/assets/models/king.glb" | tail -2)
