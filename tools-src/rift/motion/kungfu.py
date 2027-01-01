"""CMU 動作捕捉（mocap.cs.cmu.edu，可免費用於任何作品，不可轉賣資料本身）的武術片段 → 鐵騎骨架的招式（R41）。
用法：
  python kungfu.py find <bvh 夾> <輸出夾>          自動找出每次出擊，畫成人偶圖（挑片段用）
  python kungfu.py bake <bvh 夾> <kungfu.bin> [kungfu_moves.json]   依 PICK 表輸出
BVH 是 120 fps、第 0 幀為 T 字站姿（github.com/una-dinosauria/cmu-mocap，Bruce Hahne 轉檔）。輸出 60 fps，每幀格式與 motion.bin 相同。"""
import sys, os, json, glob, struct, zlib, numpy as np
from scipy.spatial.transform import Rotation as Ro
from scipy.ndimage import gaussian_filter1d as gf
LA, LB, HIPY, HX, AH = .40, .585, 1.12, .12, .105
JN = ['hip', 'torso', 'head', 'l_uarm', 'r_uarm', 'l_farm', 'r_farm', 'l_hand', 'r_hand', 'l_thigh', 'r_thigh', 'l_shin', 'r_shin', 'l_foot', 'r_foot']
LIMB = {'l_foot': 'LeftFoot', 'r_foot': 'RightFoot', 'l_hand': 'LeftHand', 'r_hand': 'RightHand', 'l_knee': 'LeftLeg', 'r_knee': 'RightLeg', 'l_elbow': 'LeftForeArm', 'r_elbow': 'RightForeArm'}
def load(f):
    T = open(f).read().split(); i = 0; N = []; st = []; cur = None
    while T[i] != 'MOTION':
        t = T[i]
        if t in ('ROOT', 'JOINT'): N.append([T[i + 1], st[-1] if st else -1, None, None]); cur = len(N) - 1; i += 2
        elif t == 'End': cur = -2; i += 2
        elif t == '{': st.append(cur); i += 1
        elif t == '}': st.pop(); i += 1
        elif t == 'OFFSET':
            if cur >= 0: N[cur][2] = np.array(T[i + 1:i + 4], float)
            i += 4
        elif t == 'CHANNELS': n = int(T[i + 1]); N[cur][3] = T[i + 2:i + 2 + n]; i += 2 + n
        else: i += 1
    n = int(T[i + 2]); D = np.array(T[i + 6:], float).reshape(n, -1); G, X, c = [], {}, 0
    for nm, p, off, ch in N:
        if len(ch) == 6: X[nm] = D[:, c:c + 3]; c += 3
        q = Ro.from_euler('ZYX', D[:, c:c + 3], degrees=True); c += 3
        if p >= 0: X[nm] = X[N[p][0]] + G[p].apply(off); q = G[p] * q
        G.append(q)
    return {a[0]: g for a, g in zip(N, G)}, X
def prep(f):   # 平滑、換單位（骨盆高 1.12 公尺）；回傳去掉 T 字第 0 幀後的資料
    G, X = load(f); leg = np.linalg.norm(X['LeftLeg'][0] - X['LeftUpLeg'][0]) + np.linalg.norm(X['LeftFoot'][0] - X['LeftLeg'][0]); s = (LA + LB) / leg
    fl = np.percentile(np.minimum(X['LeftFoot'][1:, 1], X['RightFoot'][1:, 1]), 8); X = {k: (v - [0, fl, 0]) * s + [0, AH, 0] for k, v in X.items()}; return G, X
def strikes(X, n, hv=5.0):   # 每個肢端：相對骨盆伸最遠的瞬間，且之前速度夠快
    o = []; H = X['Hips']
    for l, j in LIMB.items():
        if l[2:] in ('knee', 'elbow'): continue
        r = gf(X[j] - H, 2, axis=0); v = np.linalg.norm(np.gradient(r, axis=0), axis=1) * 120; d = np.hypot(r[:, 0], r[:, 2]) + .3 * np.maximum(0, r[:, 1] + .5); foot = 'foot' in l
        for t in range(40, n - 30):
            if d[t] < d[max(0, t - 24):t + 25].max() - 1e-9: continue
            vm = v[max(0, t - 22):t].max(); up = X[j][t, 1]
            if (foot and up > .55 and vm > 5.5 and d[t] > .55) or (not foot and vm > hv and d[t] > .5): o.append((l, t, vm, d[t], up))
    return sorted(o, key=lambda q: q[1])
BN = [('Hips', 'Spine1'), ('Spine1', 'Head'), ('Spine1', 'LeftArm'), ('LeftArm', 'LeftForeArm'), ('LeftForeArm', 'LeftHand'), ('Spine1', 'RightArm'), ('RightArm', 'RightForeArm'), ('RightForeArm', 'RightHand'), ('Hips', 'LeftUpLeg'), ('LeftUpLeg', 'LeftLeg'), ('LeftLeg', 'LeftFoot'), ('LeftFoot', 'LeftToeBase'), ('Hips', 'RightUpLeg'), ('RightUpLeg', 'RightLeg'), ('RightLeg', 'RightFoot'), ('RightFoot', 'RightToeBase')]
def fig(dr, X, t, ox, oy, sc, hot, yaw):
    c, s = np.cos(yaw), np.sin(yaw); H = X['Hips'][t]
    P = lambda j: (ox + ((X[j][t, 0] - H[0]) * s + (X[j][t, 2] - H[2]) * c) * sc + ((X[j][t, 0] - H[0]) * c - (X[j][t, 2] - H[2]) * s) * sc * .35, oy - X[j][t, 1] * sc)
    for a, b in BN: dr.line([P(a), P(b)], fill=(255, 150, 60) if hot and b.startswith(hot) else ((120, 190, 255) if 'Left' in b else (225, 225, 225)), width=3)
    q = P('Head'); dr.ellipse([q[0] - 6, q[1] - 8, q[0] + 6, q[1] + 6], outline=(255, 255, 255))
if __name__ == '__main__' and sys.argv[1] == 'find':
    from PIL import Image, ImageDraw
    os.makedirs(sys.argv[3], exist_ok=True); R = []
    for f in sorted(glob.glob(sys.argv[2] + '/*.bvh')):
        G, X = prep(f); n = len(X['Hips'])
        for l, t, vm, d, up in strikes(X, n): R.append((os.path.basename(f)[:-4], l, t, vm, d, up, X))
    print(len(R), '次出擊'); W, h, K = 1560, 118, 9
    for g, sel in (('foot', [r for r in R if 'foot' in r[1]]), ('hand', [r for r in R if 'hand' in r[1]])):
        sel.sort(key=lambda r: -r[3] * (1 + .3 * r[5] * (g == 'foot')))
        cnt = {}; keep = []
        for r in sel:
            if cnt.get(r[0], 0) < 6: cnt[r[0]] = cnt.get(r[0], 0) + 1; keep.append(r)
        keep = keep[:66]
        for p in range(0, len(keep), 22):
            im = Image.new('RGB', (W, h * 11), (24, 22, 28)); dr = ImageDraw.Draw(im)
            for q, (nm, l, t, vm, d, up, X) in enumerate(keep[p:p + 22]):
                x0, y0 = (q % 2) * W // 2, (q // 2) * h; r = X[LIMB[l]][t] - X['Hips'][t]; yaw = np.arctan2(r[0], r[2]); dr.text((x0 + 4, y0 + 2), f'{nm} {l} t{t} {vm:.0f}m/s', fill=(255, 220, 120)); dr.line([(x0, y0 + h - 5), (x0 + W // 2 - 8, y0 + h - 5)], fill=(70, 70, 80))
                for k in range(K): fig(dr, X, min(len(X['Hips']) - 1, max(1, t + int((k - 5) * 9.6))), x0 + 46 + k * 84, y0 + h - 5, 52, LIMB[l][:5] + ('Foot' if g == 'foot' else 'Hand') if k == 5 else None, yaw)
            im.save(f'{sys.argv[3]}/{g}{p // 22}.png')

# 名稱: (檔, [(肢端, 擊中幀, 威力, 擊飛)…], 前置幀, 收招幀, 播放倍率)。幀數＝120 fps；機甲比人快，所以倍率 > 1
PICK = {
    'k_mawashi': ('135_07', [('r_foot', 772, 1.4, 0)], 50, 52, 1.35),          # 迴旋踢
    'k_mae': ('135_04', [('r_foot', 812, 1.3, 0)], 48, 46, 1.35),              # 前踢
    'k_yoko': ('135_11', [('r_foot', 884, 1.4, 0)], 48, 46, 1.35),             # 側踢
    'k_bassai': ('135_01', [('r_foot', 3759, 1.2, 0)], 48, 46, 1.3),           # 拔塞：帶格擋的前踢
    'k_high': ('144_09', [('l_foot', 1967, 1.3, 1)], 46, 46, 1.3),             # 高踢
    'k_low': ('143_24', [('r_foot', 621, 1.1, 0)], 42, 44, 1.35),              # 低掃踢
    'k_punt': ('74_04', [('r_foot', 170, 1.5, 1)], 52, 46, 1.45),              # 助跑抽射
    'k_punt2': ('74_06', [('r_foot', 178, 1.4, 1)], 50, 46, 1.45),
    'k_fly': ('75_16', [('r_foot', 243, 1.5, 0)], 62, 50, 1.45),               # 助跑飛踢
    'k_crescent': ('90_05', [('l_foot', 280, 1.4, 0)], 62, 58, 1.5),           # 騰空外擺
    'k_crescent2': ('90_07', [('l_foot', 697, 1.4, 0)], 60, 58, 1.5),
    'k_butterfly': ('88_06', [('r_foot', 72, 1.0, 0), ('l_foot', 84, 1.3, 1)], 46, 56, 1.35),   # 蝶旋踢
    'k_butterfly2': ('87_01', [('r_foot', 256, 1.4, 1)], 58, 62, 1.45),
    'k_flash': ('87_03', [('r_foot', 158, 1.5, 1)], 46, 56, 1.35),             # 後空翻踢
    'k_cross': ('13_17', [('r_hand', 2621, 1.2, 0)], 44, 44, 1.35),            # 後手重拳
    'k_lunge': ('13_17', [('r_hand', 1321, 1.3, 0)], 50, 46, 1.35),            # 弓步直拳
    'k_hook': ('14_01', [('r_hand', 4486, 1.2, 0)], 44, 44, 1.35),             # 擺拳
    'k_smash': ('86_06', [('r_hand', 6014, 1.7, -1)], 56, 50, 1.45),           # 雙拳過頭下砸
    'k_oiduki': ('135_09', [('r_hand', 0, 1.3, 0)], 52, 44, 1.35),             # 追擊拳（0＝自動找最快的一下）
    'k_shuto': ('135_10', [('r_hand', 0, 1.1, 0)], 50, 44, 1.35),              # 手刀
    'k_combo': ('141_14', [('r_hand', 116, .7, 0), ('l_hand', 158, .7, 0), ('r_hand', 198, .8, 0), ('r_foot', 258, 1.4, 0)], 34, 46, 1.55),   # 三拳一踢
    'k_onetwo': ('13_17', [('l_hand', 0, .8, 0), ('r_hand', 3367, 1.3, 0)], 30, 44, 1.45),      # 左右連擊
    'k_kicks': ('141_14', [('l_foot', 359, 1.1, 0), ('r_foot', 424, 1.3, 0)], 44, 46, 1.5),     # 左右連踢
}
def qalign(b): a = np.array([0, -1., 0]); b = b / np.linalg.norm(b); c = np.cross(a, b); return Ro.from_rotvec(c / (np.linalg.norm(c) + 1e-12) * np.arctan2(np.linalg.norm(c), a @ b))
def unit(v): return v / np.linalg.norm(v, axis=-1, keepdims=True)
def bake(f, hits, pre, post, rate):
    G, X = prep(f); H = X['Hips']; n = len(H); S_ = strikes(X, n, 2.5); hits = [list(h) for h in hits]
    for i, h in enumerate(hits):
        c = [s for s in S_ if s[0] == h[0] and (i + 1 >= len(hits) or not hits[i + 1][1] or 14 < hits[i + 1][1] - s[1] < 70)]
        if not h[1]: h[1] = max(c, key=lambda s: s[2] * s[3])[1]
    main = max(hits, key=lambda h: h[2]); tip = lambda h: X[LIMB[h[0]]][h[1]] - H[h[1]]
    d = tip(main); Y = Ro.from_euler('y', -np.arctan2(d[0], d[2])); t0, t1 = max(1, hits[0][1] - pre), min(n - 1, hits[-1][1] + post); T = (t1 - t0) / 120 / rate; m = int(np.ceil(T * 60)) + 1; fr = np.minimum(t0 + np.arange(m) * 2 * rate, t1)
    lo = np.floor(fr).astype(int); hi = np.minimum(lo + 1, n - 1); u = fr - lo
    P = {k: Y.apply(gf(v, 1.2, axis=0)[lo] * (1 - u)[:, None] + gf(v, 1.2, axis=0)[hi] * u[:, None]) for k, v in X.items()}
    def W(j): a = G[j][lo]; r = (a.inv() * G[j][hi]).as_rotvec() * u[:, None]; return Y * (a * Ro.from_rotvec(r)) * G[j][0].inv()   # 相對 T 字站姿的世界旋轉
    g = {'hip': W('Hips'), 'torso': W('Spine1'), 'head': W('Head')}
    for s, o in (('l_', 'Left'), ('r_', 'Right')):
        for q, a, b in (('uarm', 'Arm', 'ForeArm'), ('farm', 'ForeArm', 'Hand')): g[s + q] = W(o + a) * qalign(X[o + b][0] - X[o + a][0])
        g[s + 'hand'] = W(o + 'Hand') * qalign(X[o + 'Hand'][0] - X[o + 'ForeArm'][0]); g[s + 'foot'] = W(o + 'Foot')
    pel = (P['LeftUpLeg'] + P['RightUpLeg']) / 2 + g['hip'].apply([0, .03, 0])
    for s, o in (('l_', 'Left'), ('r_', 'Right')):   # 腿長和機甲一致，伸展程度照原動作；膝的方向沿用原動作
        v = P[o + 'Foot'] - P[o + 'UpLeg']; L = np.clip(np.linalg.norm(v, axis=1), .25, LA + LB - .003); u_ = unit(v); kv = P[o + 'Leg'] - P[o + 'UpLeg']; fw = kv - u_ * (kv * u_).sum(1)[:, None]; ax0 = W(o + 'UpLeg').apply([1., 0, 0]); ax0 = unit(ax0 - u_ * (ax0 * u_).sum(1)[:, None]); k = np.clip((np.linalg.norm(fw, axis=1) - .06) / .10, 0, 1)[:, None]; ax = np.cross(-u_, unit(fw + 1e-9)); ax = unit(gf(unit(ax * k * np.sign((ax * ax0).sum(1))[:, None] + ax0 * (1 - k)), 2.0, axis=0)); ax = unit(ax - u_ * (ax * u_).sum(1)[:, None])   # 腿打直時膝的方向不可靠，改看大腿的轉向，再平滑
        kn = np.pi - np.arccos(np.clip((LA ** 2 + LB ** 2 - L ** 2) / (2 * LA * LB), -1, 1)); ha = np.arccos(np.clip((LA ** 2 + L ** 2 - LB ** 2) / (2 * LA * L), -1, 1)); base = Ro.from_matrix(np.stack([ax, -u_, np.cross(ax, -u_)], 2)); g[s + 'thigh'] = base * Ro.from_euler('x', -ha[:, None]); g[s + 'shin'] = g[s + 'thigh'] * Ro.from_euler('x', kn[:, None])
    for s in ('l_', 'r_'):   # 腳踝、手腕的標記點常被擋住而翻轉：限制在人做得到的角度再平滑
        for b, q, lim in (('shin', 'foot', 55), ('farm', 'hand', 60)):
            v = (g[s + b].inv() * g[s + q]).as_rotvec(degrees=True); l = np.linalg.norm(v, axis=1)[:, None]; v = v * np.minimum(1, lim / np.maximum(l, 1e-6)); g[s + q] = g[s + b] * Ro.from_rotvec(gf(v, 2.2, axis=0), degrees=True)
    PA = {'torso': 'hip', 'head': 'torso', **{s + a: s + b if b in ('uarm', 'farm', 'thigh', 'shin') else b for s in ('l_', 'r_') for a, b in (('uarm', 'torso'), ('farm', 'uarm'), ('hand', 'farm'), ('thigh', 'hip'), ('shin', 'thigh'), ('foot', 'shin'))}}
    ih = (main[1] - t0) / 120 / rate * 60; i0 = min(m - 1, int(round(ih))); za = gf(np.maximum(0, np.minimum(P['LeftFoot'][:, 1], P['RightFoot'][:, 1]) - AH - .05), 1.5); O = np.zeros((m, 64)); O[:, 0] = (pel[:, 1] - HIPY - za) * 1000; O[:, 1] = (pel[:, 0] - pel[i0, 0]) * 1000 / 3; O[:, 2] = (pel[:, 2] - pel[i0, 2]) * 1000 / 3; O[:, 3] = za * 1000
    for i, j in enumerate(JN):
        q = (g[PA[j]].inv() * g[j] if j in PA else g[j]).as_quat(); [q.__setitem__(k, -q[k]) for k in range(1, m) if q[k] @ q[k - 1] < 0]; sg = 1.0
        while np.degrees(2 * np.arccos(np.clip(np.abs((q[1:] * q[:-1]).sum(1)), 0, 1))).max() * 60 > 3600 and sg < 6: q = unit(gf(q, sg, axis=0, mode='nearest')); sg += .5   # 轉得比人還快的關節（標記點誤差）：平滑到合理為止
        O[:, 4 + i * 4:8 + i * 4] = q * 32767
    NM = {'foot': 'shin', 'hand': 'farm'}; H_ = [[round((h[1] - t0) / 120 / rate, 3), h[0][:2] + NM[h[0][2:]], h[2], h[3]] for h in hits]; h0 = H_[0][0]
    J = [['back', round(max(0, h0 - .2), 3), round(h0 + .06, 3)]] + [[h[1], round(max(0, h[0] - .15), 3), round(h[0] + .05, 3)] for h in H_] + ([['l_shin' if H_[0][1] != 'l_shin' else 'r_shin', round(max(0, h0 - .2), 3), round(h0, 3)]] if za.max() > .2 else [])
    return O, dict(w=round(max(.06, h0 - .15), 3), end=round(T, 3), hit=H_, jet=J), za.max(), pel[0, 2] - pel[i0, 2]
if __name__ == '__main__' and sys.argv[1] == 'bake':
    D, L, at = [], {}, 0
    for k, (f, hits, pre, post, rate) in PICK.items():
        O, meta, za, z0 = bake(f'{sys.argv[2]}/{f}.bvh', hits, pre, post, rate); assert np.abs(O[:, :4]).max() < 32767, k; D.append(np.clip(np.round(O), -32767, 32767).astype('<i2')); L[k] = dict(at=at, n=len(O), **meta); at += len(O); print('%-13s %d 幀 %.2f 秒 蓄勢 %.2f 擊中 %s 離地 %.2f 起步 %.2f' % (k, len(O), meta['end'], meta['w'], [h[0] for h in meta['hit']], za, z0))
    z = zlib.compress(np.concatenate(D).tobytes(), 9); h = json.dumps(dict(moves=L, frames=at, z=len(z))).encode(); open(sys.argv[3], 'wb').write(struct.pack('<I', len(h)) + h + z); print(len(L), '招', at, '幀 %d KB' % (len(z) // 1024))
