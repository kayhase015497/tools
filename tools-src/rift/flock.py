"""天上的蟲用的虛擬幾何來源：flock.py <bugs.bin> <輸出夾> → gnaw.glb、true.glb、juvenile.glb（地面近看的細模原樣輸出）
頂點色 r＝(色票+.5)/16、g＝發光、b＝明暗、a＝(部位+.5)/8。再跑 tools-src/vgeo/build_vgeo.mjs 轉成 godot-rift/data/rift/flock.vg。"""
import sys, json, struct, numpy as np
b = open(sys.argv[1], 'rb').read(); hl, vl, il = struct.unpack('<III', b[4:16]); J = json.loads(b[16:16 + hl]); vb = b[16 + hl:16 + hl + vl]; ib = b[16 + hl + vl:]
D = np.dtype([('p', '<i2', 3), ('n', 'i1', 3), ('z', 'u1'), ('a', 'u1', 6)])
def glb(path, V, N, C, F):
    uv = np.zeros((len(V), 2), '<f4'); B = [V.astype('<f4'), N.astype('<f4'), uv, C.astype('<f4'), F.astype('<u4').ravel()]; off = 0; bv, ac = [], []
    for q, (x, ty, ct) in enumerate(zip(B, ('VEC3', 'VEC3', 'VEC2', 'VEC4', 'SCALAR'), (5126,) * 4 + (5125,))): bv.append(dict(buffer=0, byteOffset=off, byteLength=x.nbytes, target=34963 if q == 4 else 34962)); a = dict(bufferView=q, componentType=ct, count=len(x), type=ty); q == 0 and a.update(min=x.min(0).tolist(), max=x.max(0).tolist()); ac.append(a); off += x.nbytes
    H = json.dumps(dict(asset=dict(version='2.0'), buffers=[dict(byteLength=off)], bufferViews=bv, accessors=ac, materials=[dict(name='bug')], meshes=[dict(primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, TEXCOORD_0=2, COLOR_0=3), indices=4, material=0)])], nodes=[dict(mesh=0)], scenes=[dict(nodes=[0])], scene=0)).encode(); H += b' ' * (-len(H) % 4); R = b''.join(x.tobytes() for x in B)
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(H) + len(R)) + struct.pack('<II', len(H), 0x4E4F534A) + H + struct.pack('<II', len(R), 0x4E4942) + R)
for m in J['models']:
    if m['name'] not in ('gnaw', 'true', 'juvenile'): continue
    q = m['lods'][0]; v = np.frombuffer(vb, D, q['v'], q['v0'] * 16); I = np.frombuffer(ib, '<u2', q['i'], q['i0'] * 2).reshape(-1, 3); a = v['a'].astype(float)
    C = np.stack([(a[:, 0] + .5) / 16, a[:, 2] / 255, np.clip(a[:, 1] / 255, 0, 1), (a[:, 3] + .5) / 8], 1); N = v['n'] / 127.; N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
    glb(f"{sys.argv[2]}/{m['name']}.glb", v['p'] * (J['scale'] / 32767), N, C, I); print(m['name'], len(v), len(I))
