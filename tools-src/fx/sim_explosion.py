"""爆炸序列圖：在 3D 網格上實際模擬高溫氣體（半拉格朗日平流＋FFT 壓力投影＋渦度補強），再做體積算圖。

  python3 sim_explosion.py <輸出.webp> [--seed 1] [--kind fire|smoke] [--n 112]
輸出 6×6 格、每格 256 px。R＝左方來光的受光量、G＝上方來光的受光量、B＝熱度（自發光）、A＝不透明度。
"""
import argparse, sys, time
import numpy as np
import scipy.fft as fft
from scipy.ndimage import map_coordinates, zoom, gaussian_filter
from PIL import Image
ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--kind', default='fire'); ap.add_argument('--n', type=int, default=112); ap.add_argument('--px', type=int, default=256); a = ap.parse_args()
N, rng = a.n, np.random.default_rng(a.seed); F = 36; SUB = 3; f32 = np.float32
ax = np.linspace(-1, 1, N, dtype=f32); X, Y, Z = np.meshgrid(ax, ax, ax, indexing='ij'); I = np.stack(np.meshgrid(*[np.arange(N, dtype=f32)] * 3, indexing='ij'))
k = fft.fftfreq(N).astype(f32) * 2 * np.pi; kr = fft.rfftfreq(N).astype(f32) * 2 * np.pi; KX, KY, KZ = np.meshgrid(k, k, kr, indexing='ij'); K2 = KX ** 2 + KY ** 2 + KZ ** 2; K2[0, 0, 0] = 1
W = dict(workers=4)
def noise(scale, seed):   # 固定在 64³ 產生再放大：改解析度不會改變形狀，可先用低解析度挑種子
    M = 64; r = np.random.default_rng(seed); x = fft.rfftn(r.standard_normal((M, M, M)), **W); q = np.fft.fftfreq(M) * M; kk = np.sqrt(q[:, None, None] ** 2 + q[None, :, None] ** 2 + np.arange(M // 2 + 1)[None, None, :] ** 2)
    x *= np.exp(-((kk - scale) / (scale * .45)) ** 2); y = fft.irfftn(x, s=(M,) * 3, **W); y = zoom(np.pad(y, 2, mode='wrap'), N / M, order=2)[int(2 * N / M):][:N, int(2 * N / M):][:, :N, int(2 * N / M):][:, :, :N].astype(f32); return y / y.std()
def project(v, div):
    V = [fft.rfftn(c, **W) for c in v]; d = 1j * (KX * V[0] + KY * V[1] + KZ * V[2]) - fft.rfftn(div, **W); p = -d / K2; return np.stack([fft.irfftn(V[i] - 1j * K * p, s=(N,) * 3, **W).astype(f32) for i, K in enumerate((KX, KY, KZ))])
def adv(q, c, o=1): return map_coordinates(q, c, order=o, mode='constant', cval=0, prefilter=False).astype(f32)
vel = np.zeros((3, N, N, N), f32); den = np.zeros((N, N, N), f32); heat = np.zeros_like(den); R = np.sqrt(X * X + Y * Y + Z * Z)
# 點火：數個錯時爆開的熱核
nb = 7 if a.kind == 'fire' else 10; src = []
for i in range(nb):
    d = rng.standard_normal(3); d /= np.linalg.norm(d); src.append((d * rng.uniform(.04, .20), rng.uniform(.10, .15), int(rng.integers(0, 9)) if i else 0, rng.uniform(.7, 1.2)))
n1, n2, n3 = noise(4, a.seed * 7 + 1), noise(10, a.seed * 7 + 2), noise(20, a.seed * 7 + 3); frames = []; SC = N / 64
turb = np.stack([noise(3.2, a.seed * 7 + 10 + i) * .55 + noise(7, a.seed * 7 + 20 + i) * .6 + noise(15, a.seed * 7 + 30 + i) * .45 for i in range(3)])   # 多尺度亂流（投影後無散度）; t0 = time.time()
t0 = time.time()
def render(den, heat):
    ab = 9.0 / N; T = np.exp(-ab * 8 * np.cumsum(den, 2)); T0 = np.concatenate([np.ones((N, N, 1), f32), T[..., :-1]], 2); al = 1 - np.exp(-ab * 8 * den); w = T0 * al
    sh = lambda d, axis: np.exp(-ab * 3.4 * (np.cumsum(d, axis) - d))
    L = sh(den, 0); U = sh(den[:, ::-1], 1)[:, ::-1]     # 光從 -X（左）與 +Y（上）來
    amb = .10; A = w.sum(2); r = (w * (L * (1 - amb) + amb)).sum(2) / np.maximum(A, 1e-4); g = (w * (U * (1 - amb) + amb)).sum(2) / np.maximum(A, 1e-4)
    e = (T0 * heat ** 1.7 * (den + .15) * ab * 11).sum(2); return np.stack([r, g, e, A], 0)
for f in range(F):
    dt = 1.0 * (1.35 if f < 8 else 1.0)
    for s in range(SUB):
        st = f * SUB + s; div = np.zeros_like(den)
        for (c, r, born, amp) in src:
            q = st - born
            if 0 <= q < 8:
                rr = r * (1 + q * .16); g = np.exp(-(((X - c[0]) ** 2 + (Y - c[1]) ** 2 + (Z - c[2]) ** 2) / rr ** 2)) * (1 + .75 * n1 + .60 * n2 + .45 * n3).clip(0); div += g * amp * (.40 if a.kind == 'fire' else .40) * (1 - q / 8) ** .7; vel += turb * (g * amp * (.62 if a.kind == 'fire' else .45) * SC * (1 - q / 9)); den = np.maximum(den, (g * 1.5).clip(0, 1.4)); heat = np.maximum(heat, (g * 1.8).clip(0, 1.25))
        vel = project(vel, div)
        w = [np.gradient(vel[i], axis=j) for i, j in ((2, 1), (1, 2), (0, 2), (2, 0), (1, 0), (0, 1))]; om = np.stack([w[0] - w[1], w[2] - w[3], w[4] - w[5]]); m = np.sqrt((om ** 2).sum(0)) + 1e-6; gm = np.stack(np.gradient(m)); gm /= np.sqrt((gm ** 2).sum(0)) + 1e-6
        eps = .42 * SC; vel += eps * dt * np.stack([gm[1] * om[2] - gm[2] * om[1], gm[2] * om[0] - gm[0] * om[2], gm[0] * om[1] - gm[1] * om[0]])
        vel *= .968 if st < 40 else .955; vel[1] += heat * .012 * SC; c = I - vel * dt; vel = np.stack([adv(v, c) for v in vel]); den = adv(den, c); heat = adv(heat, c); edge = np.clip((.985 - R) * 9, 0, 1); den *= edge; vel *= edge
        cool = .966 if a.kind == 'fire' else .93; heat = (heat * cool - .0035).clip(0); den *= .9945 if f < 16 else .986; den = (den - (0 if f < 16 else .0022) * (1 + .8 * n2)).clip(0)
    frames.append(render(den, heat)); print(f, 'v %.2f den %.0f heat %.0f  %.0fs' % (np.abs(vel).max(), den.sum(), heat.sum(), time.time() - t0), flush=True)
E = np.stack(frames); E[:, 2] /= np.percentile(E[:3, 2], 99.7); PX = a.px; sheet = np.zeros((PX * 6, PX * 6, 4), f32); E[:, 3] = np.where(E[:, 3] < .012, 0, E[:, 3]); E[:, 2] *= np.clip(E[:, 3] * 12, 0, 1)
for i, fr in enumerate(E):
    im = [np.clip(zoom(c.T[::-1], PX / N, order=3), 0, 1) for c in fr]; r0, c0 = divmod(i, 6); sheet[r0 * PX:r0 * PX + PX, c0 * PX:c0 * PX + PX] = np.stack(im, -1)
Image.fromarray((np.clip(sheet, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(a.out, quality=88, method=6, exact=True, alpha_quality=90) if a.out.endswith('webp') else Image.fromarray((sheet * 255).astype(np.uint8), 'RGBA').save(a.out)
print('saved', a.out)
