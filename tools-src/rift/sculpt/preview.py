"""雕刻預覽：python preview.py <glb 夾> <輸出.jpg> 名稱,…  （純 CPU 光柵，方位 35°）"""
import sys, json, struct, numpy as np, numba as nb; from PIL import Image
@nb.njit(fastmath=True, cache=True)
def ras(X, F, C, W, H):
    Z = np.full((H, W), 1e9); I = np.zeros((H, W, 3))
    for f in range(len(F)):
        a, b, c = F[f]; x0, y0, x1, y1, x2, y2 = X[a, 0], X[a, 1], X[b, 0], X[b, 1], X[c, 0], X[c, 1]; A = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(A) < 1e-9: continue
        for y in range(max(0, int(min(y0, y1, y2))), min(H - 1, int(max(y0, y1, y2)) + 1) + 1):
            for x in range(max(0, int(min(x0, x1, x2))), min(W - 1, int(max(x0, x1, x2)) + 1) + 1):
                u = ((x1 - x) * (y2 - y) - (x2 - x) * (y1 - y)) / A; v = ((x2 - x) * (y0 - y) - (x0 - x) * (y2 - y)) / A; w = 1 - u - v
                if u < 0 or v < 0 or w < 0: continue
                z = u * X[a, 2] + v * X[b, 2] + w * X[c, 2]
                if z < Z[y, x]: Z[y, x] = z; I[y, x] = u * C[a] + v * C[b] + w * C[c]
    return I, Z
PAL = np.array([[.45, .38, .34], [.55, .53, .50], [.28, .30, .33], [.62, .45, .18], [.3, 1, .9], [.75, .70, .58], [.35, .16, .20], [1, .5, .15], [.36, .27, .20], [.45, .25, .15], [.8, .15, .25]] + [[1, 0, 1]] * 5)
T = []
for n in sys.argv[3].split(','):
    b = open(f'{sys.argv[1]}/{n}.glb', 'rb').read(); l = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + l]); D = b[28 + l:]; g = lambda i, t, k: np.frombuffer(D, t, J['accessors'][i]['count'] * k, J['bufferViews'][i]['byteOffset']).reshape(-1, k); V, N, C = g(0, '<f4', 3).astype(float), g(1, '<f4', 3).astype(float), g(3, '<f4', 4).astype(float); F = g(4, '<u4', 1).reshape(-1, 3).astype(np.int64)
    a, e = np.radians(35), np.radians(14); R = np.array([[np.cos(a), 0, -np.sin(a)], [np.sin(a) * np.sin(e), np.cos(e), np.cos(a) * np.sin(e)], [np.sin(a) * np.cos(e), -np.sin(e), np.cos(a) * np.cos(e)]]); Q = V @ R.T; W, H = 900, 760; lo, hi = Q.min(0), Q.max(0); s = .94 * min(W / (hi[0] - lo[0]), H / (hi[1] - lo[1])); X = np.stack([(Q[:, 0] - (lo[0] + hi[0]) / 2) * s + W / 2, H / 2 - (Q[:, 1] - (lo[1] + hi[1]) / 2) * s, -Q[:, 2]], 1)
    L = np.array([.25, .75, .6]); L /= np.linalg.norm(L); d = np.clip(N @ R.T @ L, 0, 1); c = PAL[(C[:, 0] * 16).astype(int)] * (d[:, None] * .95 + .28) * C[:, 3:4] + PAL[(C[:, 0] * 16).astype(int)] * C[:, 1:2]; I, Z = ras(X, F, c, W, H); I[Z > 1e8] = [.55, .60, .68]; T.append((np.clip(I, 0, 1) ** .8 * 255).astype(np.uint8))
k = 3 if len(T) > 4 else 2; k = min(k, len(T)); T += [np.zeros_like(T[0])] * (-len(T) % k); Image.fromarray(np.vstack([np.hstack(T[i:i + k]) for i in range(0, len(T), k)])).save(sys.argv[2], quality=88)
