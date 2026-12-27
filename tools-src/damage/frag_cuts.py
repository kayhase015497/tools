#!/usr/bin/env python3
"""找出每個斷片檔的斷口位置（相鄰兩塊共用的 break_face 頂點），給艦體損傷著色器在斷口附近畫焦黑與餘燼。
輸出 {檔名: [[中心 xyz, 法線 xyz, 半徑], …]}，模型原始座標；網頁與 Godot 共用同一份。
用法：python3 tools-src/damage/frag_cuts.py"""
import json, struct, glob, os, math, collections
import numpy as np
TOL = .035   # 佔斷面分布長度的比例
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
def read(f):
    d = open(f, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); return j, d[28 + n:]
def vec3(j, b, i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); s = v.get('byteStride', 12)
    return [struct.unpack_from('<3f', b, o + k * s) for k in range(a['count'])]
out = {}
for f in sorted(glob.glob(R + '/godot/assets/models/frag/*.glb')):
    j, b = read(f); F = collections.defaultdict(dict)
    par = {c: i for i, n in enumerate(j['nodes']) for c in n.get('children', [])}
    for i, n in enumerate(j['nodes']):
        if 'mesh' not in n: continue
        T = [0, 0, 0]; k = i
        while k is not None:
            nd = j['nodes'][k]; assert 'rotation' not in nd and 'scale' not in nd; T = [a + c for a, c in zip(T, nd.get('translation', [0, 0, 0]))]; k = par.get(k)
        key = n['name'].split('_')[0]
        for p in j['meshes'][n['mesh']]['primitives']:
            if j['materials'][p['material']]['name'] != 'break_face': continue
            for P, N in zip(vec3(j, b, p['attributes']['POSITION']), vec3(j, b, p['attributes']['NORMAL'])):
                q = tuple(a + c for a, c in zip(P, T)); F[key][q] = N
    L = []; ks = sorted(F); zs = [q[2] for k in ks for q in F[k]]; P = {k: np.array(list(F[k])) for k in ks}; ln = max(zs) - min(zs)
    for x in range(len(ks)):
        for y in range(x + 1, len(ks)):   # 相鄰的兩塊：斷面頂點彼此很近（兩側各自有起伏，不會完全重合）
            A, B = P[ks[x]], P[ks[y]]; dA = np.concatenate([np.sqrt(((c[:, None] - B[None]) ** 2).sum(2)).min(1) for c in np.array_split(A, 8)]); m = A[dA < TOL * ln]
            if len(m) < 60: continue
            c = m.mean(0); u, sv, vt = np.linalg.svd(m - c, full_matrices=False); r = np.percentile(np.linalg.norm(m - c, axis=1), 95)   # 最扁的方向＝切面法線
            L.append((len(m), [round(float(v), 3) for v in (*c, *vt[2], r)]))
    L.sort(key=lambda e: -e[0]); out[os.path.basename(f)[:-4]] = [e[1] for e in L[:4]]; print(os.path.basename(f), len(ks), [e[0] for e in L], out[os.path.basename(f)[:-4]][:1])
for o in ('godot/data/frag_cuts.json', 'assets/space-war/models/pack/frag/cuts.json'): json.dump(out, open(os.path.join(R, o), 'w'), separators=(',', ':'))
