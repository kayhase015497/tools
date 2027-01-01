"""掃描材質打包：pack.py <get.py 下載的 tex 夾> <godot-rift/assets/pbr>。每層兩張 1024：a＝顏色＋高度、b＝法線 xy＋粗糙度＋凹陷。
素材全部 CC0（MatSynth 資料集中標示 CC0 的 Poly Haven 與 ambientCG），來源表寫到 docs/rift/TEX-CREDITS.md。層序＝著色器的編號，只往後加"""
import sys, os, numpy as np
from PIL import Image, ImageFilter
L = [('th_red_laterite_soil_stones', '紅土'), ('th_rock_boulder_dry', '風化巨岩'), ('th_gravel_stones', '碎石'), ('th_brown_mud_leaves_001', '落葉泥地'), ('acg_bark_012', '樹皮'), ('th_pine_bark', '松樹皮（蟲的甲殼）'), ('acg_metal_038', '磨損金屬'), ('acg_rust_004', '鏽蝕'), ('acg_leather_034_d', '皮革（蟲的軟組織）'), ('acg_rocks_023', '卵石')]
T, O = sys.argv[1:3]; G = lambda n, s, m: Image.open(f'{T}/{n}_{s}.png').convert(m).resize((1024, 1024), Image.LANCZOS)
for i, (n, d) in enumerate(L):
    c = np.asarray(G(n, 'col', 'RGB')).astype(float); nr = np.asarray(G(n, 'nrm', 'RGB')).astype(float); r = np.asarray(G(n, 'rgh', 'L')).astype(float); h = np.asarray(G(n, 'hgt', 'L')).astype(float) if os.path.exists(f'{T}/{n}_hgt.png') else c.mean(2)
    lo, hi = np.percentile(h, (1, 99)); h = np.clip((h - lo) / max(hi - lo, 4) * 255, 0, 255); hi_ = Image.fromarray(h.astype('uint8')); cav = np.clip(128 + (h - np.asarray(hi_.filter(ImageFilter.GaussianBlur(14))).astype(float)) * 1.1, 0, 255)
    Image.fromarray(np.dstack([c, np.maximum(h, 1)]).astype('uint8'), 'RGBA').save(f'{O}/{i}_a.webp', quality=86, exact=True); Image.fromarray(np.dstack([nr[..., 0], nr[..., 1], r, np.maximum(cav, 1)]).astype('uint8'), 'RGBA').save(f'{O}/{i}_b.webp', quality=90, exact=True); print(i, n, c.mean((0, 1)).round(), round(r.mean()))
    open(f'{O}/.gdignore', 'a').close()
if len(sys.argv) > 3:
    w = lambda n: f'https://polyhaven.com/a/{n[3:]}' if n.startswith('th_') else 'https://ambientcg.com/'
    open(sys.argv[3], 'w').write('# 陸戰材質來源\n\n全部 CC0 1.0，取自 [MatSynth](https://huggingface.co/datasets/gvecchio/MatSynth) 中標示 CC0 的項目（不使用其中 CC-BY、CC BY-NC-ND 的部分）。\n\n| 層 | 材質 | 用途 | 原始來源 |\n|---|---|---|---|\n' + ''.join(f'| {i} | {n} | {d} | {w(n)} |\n' for i, (n, d) in enumerate(L)))
