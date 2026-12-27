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
rm -rf "$T"
