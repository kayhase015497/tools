"""把 Ajian Motion 6.5 的 200 段動作（MIT，github.com/Ajian-Motion/ajian-motion）轉到鐵騎骨架（R33）。
人和機甲比例不同：骨盆與腳踝軌跡放大 1.2 倍，腿用兩骨 IK 依機甲的腿長重算，腳底才不會滑；手臂、軀幹用方向對齊（原骨架是 A 字站姿，我們是垂臂）。
用法：python bake.py <ajian-motion 夾> <godot-rift/data/rift/motion.bin>
格式：uint32 標頭長、JSON、zlib(int16)。每幀 64 個：離地 y（毫米）、位移 x、z（3 毫米）、朝向（0.02 度），其後 15 個關節的四元數（×32767）。30 fps"""
import sys, json, glob, struct, zlib, numpy as np
from scipy.spatial.transform import Rotation as Ro, Slerp
from scipy.ndimage import gaussian_filter1d as gf
SRC, OUT = sys.argv[1:3]; R = json.load(open(SRC + '/rig.json')); ids, par, rest, nm = R['ids'], R['parent'], np.array(R['rest']), R['names']; idx = {i: k for k, i in enumerate(ids)}; K = {n: i for i, n in enumerate(nm)}
S = 1.2; LA, LB, HIPY, HX, AH, FPS = .40, .585, 1.12, .12, .105, 30
JN = ['hip', 'torso', 'head', 'l_uarm', 'r_uarm', 'l_farm', 'r_farm', 'l_hand', 'r_hand', 'l_thigh', 'r_thigh', 'l_shin', 'r_shin', 'l_foot', 'r_foot']
# 原資料的 left 在 −X（面向 +Z），我們的 l_ 在 +X：依左右位置對應
SIDE = {'l_': 'right', 'r_': 'left'}
def align(a, b): a = a / np.linalg.norm(a); b = b / np.linalg.norm(b); c = np.cross(a, b); return Ro.from_rotvec(c / (np.linalg.norm(c) + 1e-12) * np.arctan2(np.linalg.norm(c), a @ b))
def bake(P, dur):
    n = max(2, int(round(dur * FPS)) + 1); t0 = np.linspace(0, dur, len(P)); t = np.linspace(0, dur, n); pos = np.stack([np.interp(t, t0, P[:, k]) for k in range(3)], 1); G = []; X = np.zeros((n, 51, 3))
    for k, i in enumerate(ids):
        q = Slerp(t0, Ro.from_quat(P[:, 3 + 4 * k:7 + 4 * k]))(t); p = par[i]
        if p not in idx: G.append(q); X[:, k] = pos
        else: j = idx[p]; G.append(G[j] * q); X[:, k] = X[:, j] + G[j].apply(rest[i] - rest[p])
    f = G[0].apply([0, 0, 1.]); yaw = gf(np.unwrap(np.arctan2(f[:, 0], f[:, 2])), 6, mode='nearest'); Y = Ro.from_euler('y', yaw[:, None]); Yi = Y.inv(); g = {}
    g['hip'] = Yi * G[K['hips']]; g['torso'] = Yi * G[K['chest']]; g['head'] = Yi * G[K['head']]
    for s, o in SIDE.items():
        a = lambda b, c: align(np.array([0, -1., 0]), rest[ids[K[o + c]]] - rest[ids[K[o + b]]]); g[s + 'uarm'] = Yi * G[K[o + 'UpperArm']] * a('UpperArm', 'LowerArm'); g[s + 'farm'] = Yi * G[K[o + 'LowerArm']] * a('LowerArm', 'Hand'); g[s + 'hand'] = Yi * G[K[o + 'Hand']] * a('Hand', 'MiddleProximal'); g[s + 'foot'] = Yi * G[K[o + 'Foot']]
    py = pos[:, 1] * S + HIPY - .91 * S; root = np.stack([pos[:, 0] * S, pos[:, 2] * S], 1); hipo = np.stack([0 * py, py, 0 * py], 1)
    for s, o in SIDE.items():   # 腿：目標踝 → 兩骨 IK；膝的方向沿用原動作
        sx = 1. if s == 'l_' else -1.; A = X[:, K[o + 'Foot']]; d = Yi.apply((A - pos) * [1, 0, 1]) * S; tg = np.stack([d[:, 0] + sx * (HX - .078 * S), AH + (A[:, 1] - .075) * S, d[:, 2]], 1); hp = hipo + g['hip'].apply([sx * HX, -.03, 0]); v = tg - hp; L = np.clip(np.linalg.norm(v, axis=1), .25, LA + LB - .004); u = v / np.linalg.norm(v, axis=1)[:, None]
        kx = (Yi * G[K[o + 'UpperLeg']]).apply([1., 0, 0]); ax = kx - u * (kx * u).sum(1)[:, None]; ax /= np.linalg.norm(ax, axis=1)[:, None]; kn = np.pi - np.arccos(np.clip((LA ** 2 + LB ** 2 - L ** 2) / (2 * LA * LB), -1, 1)); ha = np.arccos(np.clip((LA ** 2 + L ** 2 - LB ** 2) / (2 * LA * L), -1, 1))
        y_ = -u; z_ = np.cross(ax, y_); base = Ro.from_matrix(np.stack([ax, y_, z_], 2)); g[s + 'thigh'] = base * Ro.from_euler('x', -ha[:, None]); g[s + 'shin'] = g[s + 'thigh'] * Ro.from_euler('x', kn[:, None])
    PA = {'torso': 'hip', 'head': 'torso', **{s + a: s + b if b in ('uarm', 'farm', 'thigh', 'shin') else b for s in ('l_', 'r_') for a, b in (('uarm', 'torso'), ('farm', 'uarm'), ('hand', 'farm'), ('thigh', 'hip'), ('shin', 'thigh'), ('foot', 'shin'))}}
    O = np.zeros((n, 64)); O[:, 0] = (py - HIPY) * 1000; O[:, 1:3] = (root - root[0]) * 1000 / 3; O[:, 3] = np.degrees(yaw) * 50
    for i, j in enumerate(JN): q = (g[PA[j]].inv() * g[j] if j in PA else g[j]).as_quat(); [q.__setitem__(k, -q[k]) for k in range(1, n) if q[k] @ q[k - 1] < 0]; O[:, 4 + i * 4:8 + i * 4] = q * 32767
    return O, X, yaw
def cycle(O, lo, hi, tmin, tmax):   # 找最能首尾相接的一段當循環
    Q = O[:, 4:] / 32767; b = (9e9, 0, 0)
    for i in range(int(lo * FPS), int(hi * FPS)):
        for k in range(int(tmin * FPS), int(tmax * FPS) + 1):
            if i + k < len(O) - 1: e = ((Q[i] - Q[i + k]) ** 2).sum() + ((Q[i + 1] - Q[i] - Q[i + k + 1] + Q[i + k]) ** 2).sum() * 4 + ((O[i, 0] - O[i + k, 0]) / 200) ** 2; b = min(b, (e, i, i + k))
    return b
if __name__ == '__main__':
    D, L, at = [], [], 0; raw, fz = {}, {}
    for f in sorted(glob.glob(SRC + '/Motions/JSON/*/*.json')):
        J = json.load(open(f)); n = '/'.join(f[:-5].split('/')[-2:]); O, X, yaw = bake(np.array([p[:207] for p in J['poses']], float), J['duration']); raw[n] = O; fz[n] = (Ro.from_euler('y', yaw[:, None]).inv().apply(X[:, K['rightFoot']] - X[:, K['hips']]))[:, 2]; D.append(np.clip(np.round(O), -32767, 32767).astype('<i2')); L.append([n, at, len(O)]); at += len(O)
        assert np.abs(O[:, :4]).max() < 32767, n
    cyc = {}
    for k, (n, lo, hi, a, b) in {'walk': ('move/firstwalk', 1.2, 2.6, .8, 1.3), 'burst': ('move/LowBurst', .9, 2.2, .35, .75)   # 百米起跑的低姿態（使用者 2027-01-02 指定：穿甲的人都是極限體能，跑起來要低、要大開大合）
       }.items():
        e, i, j = cycle(raw[n], lo, hi, a, b); O = raw[n]; s = np.hypot(*(O[j, 1:3] - O[i, 1:3])) * 3 / 1000; cyc[k] = [n, i, j, round(float(s), 3), round(float(np.argmax(fz[n][i:j])) / (j - i), 3)]; print(k, n, i, j, '步幅 %.2f 公尺 速度 %.1f 接縫 %.4f' % (s, s / (j - i) * FPS, e))
    z = zlib.compress(np.concatenate(D).tobytes(), 9); h = json.dumps(dict(clips=L, cyc=cyc, frames=at, z=len(z))).encode(); open(OUT, 'wb').write(struct.pack('<I', len(h)) + h + z); print(len(L), '段', at, '幀 %.1f MB' % (len(z) / 1e6))
