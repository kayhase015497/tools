"""招式銜接表（R95）：links.py <godot-rift/data/rift> → links.json
每一招的收尾幀 × 每一招（左右兩面）的起手幀，兩兩比對關節位置，挑最接近、而且腳已經落地的接點。連段照這張表換招，不再插入飛撲姿勢。
格式：{招: [[下一招, 鏡像 0/1, 收尾幀, 起手幀, 距離(公尺), 收尾朝向, 起手朝向(度)]…]}；自己是鏡像時，鏡像反過來、角度變號。幀＝60 fps。需要 numpy。"""
import sys, json, struct, zlib, numpy as np
D = sys.argv[1]; b = open(D + '/kungfu.bin', 'rb').read(); n = struct.unpack('<I', b[:4])[0]; J = json.loads(b[4:4 + n]); M = J['moves']; F = np.frombuffer(zlib.decompress(b[4 + n:4 + n + int(J['z'])]), '<i2').reshape(-1, 64)
JN = ['hip', 'torso', 'head', 'l_uarm', 'r_uarm', 'l_farm', 'r_farm', 'l_hand', 'r_hand', 'l_thigh', 'r_thigh', 'l_shin', 'r_shin', 'l_foot', 'r_foot']
def qv(q, v): u = q[..., :3]; t = 2 * np.cross(u, np.broadcast_to(v, u.shape)); return v + q[..., 3:] * t + np.cross(u, t)
def qm(a, b): x1, y1, z1, w1 = np.moveaxis(a, -1, 0); x2, y2, z2, w2 = np.moveaxis(b, -1, 0); return np.stack([w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2, w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2, w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2, w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2], -1)
def fk(F):   # 骨架尺寸同 rift_sam.gd 的 REST；骨盆放原點、離地高度保留
    n = len(F); F = F.astype(float); Q = F[:, 4:].reshape(n, 15, 4); Q /= np.linalg.norm(Q, axis=-1, keepdims=True); G, P = {}, {}; P['hip'] = np.stack([0 * F[:, 0], 1.12 + F[:, 0] * .001 + F[:, 3] * .001, 0 * F[:, 0]], -1); G['hip'] = Q[:, 0]
    def ch(c, p, o): G[c] = qm(G[p], Q[:, JN.index(c)]); P[c] = P[p] + qv(G[p], np.array(o, float))
    ch('torso', 'hip', (0, .08, 0)); ch('head', 'torso', (0, .43, 0))
    for s, x in (('l_', 1), ('r_', -1)):
        ch(s + 'uarm', 'torso', (.215 * x, .32, 0)); ch(s + 'farm', s + 'uarm', (0, -.30, 0)); ch(s + 'hand', s + 'farm', (0, -.225, 0)); ch(s + 'thigh', 'hip', (.12 * x, -.03, 0)); ch(s + 'shin', s + 'thigh', (0, -.40, 0)); ch(s + 'foot', s + 'shin', (0, -.585, 0)); P[s + 'toe'] = P[s + 'foot'] + qv(G[s + 'foot'], np.array([0, -.105, .15]))
    f = qv(G['hip'], np.array([0, 0, 1.])); return P, np.degrees(np.unwrap(np.arctan2(f[:, 0], f[:, 2])))
NN = ['torso', 'head', 'l_uarm', 'r_uarm', 'l_farm', 'r_farm', 'l_hand', 'r_hand', 'l_shin', 'r_shin', 'l_foot', 'r_foot', 'l_toe', 'r_toe']; W = np.array([1, 1, .5, .5, .5, .5, .4, .4, 1.5, 1.5, 1.5, 1.5, 2, 2.]); W /= W.sum(); fl = lambda s: ('r_' + s[2:]) if s[:2] == 'l_' else ('l_' + s[2:]) if s[:2] == 'r_' else s
X, Y, T = {}, {}, {}
for k, m in M.items():
    P, y = fk(F[m['at']:m['at'] + m['n']]); a = np.radians(-y)   # 先把朝向轉到同一邊再比：差多少角度由遊戲裡的轉身補
    rot = lambda p, a: np.stack([p[:, 0] * np.cos(a) + p[:, 2] * np.sin(a), p[:, 1], -p[:, 0] * np.sin(a) + p[:, 2] * np.cos(a)], -1); A = np.stack([rot(P[j] - P['hip'] * [1, 0, 1], a) for j in NN], 1)
    X[k, 0] = A; X[k, 1] = np.stack([A[:, NN.index(fl(j))] * [-1, 1, 1] for j in NN], 1); Y[k, 0] = y; Y[k, 1] = -y; T[k] = np.maximum(P['l_toe'][:, 1], P['r_toe'][:, 1])
out = {}
for k, m in M.items():
    c = round((m['hit'][-1][0] + .07) * 60); r = []
    for (q, mi), B in X.items():
        if q == k: continue
        s1 = max(1, round(M[q]['w'] * 60) - 2); D_ = np.linalg.norm(X[k, 0][c:, None] - B[None, :s1], axis=-1) @ W; n = len(D_); cost = D_ + .004 * np.arange(n)[:, None] + .25 * np.clip(T[k][c:] - .25, 0, .4)[:, None] + .003 * np.arange(s1)[None]; i, j = np.unravel_index(cost.argmin(), cost.shape)
        r.append([q, mi, int(c + i), int(j), round(float(D_[i, j]), 3), round(float(Y[k, 0][c + i]), 1), round(float(Y[q, mi][j]), 1)])
    r.sort(key=lambda e: e[4]); out[k] = r; print(f"{k:13s}", ' '.join(f"{e[0]}{'~' if e[1] else ''}@{e[2]}>{e[3]}:{e[4]:.2f}" for e in r[:5]))
json.dump(out, open(D + '/links.json', 'w'), separators=(',', ':')); print('最佳平均 %.2f，第八名平均 %.2f' % (np.mean([r[0][4] for r in out.values()]), np.mean([r[7][4] for r in out.values()])))
