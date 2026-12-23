"""精雕仙舟巡洋艦（網頁 v3 用）：重繪貼圖＋重做細節幾何，不改外形。

  pip install bpy numpy pillow
  python -I refine_cruiser.py ../../../assets/space-war/models/cruiser.glb ../../../assets/space-war/models/cruiser_v3.glb

保留原 UV 與零件名（XZ_Cruiser、XZ_Trim）：爆炸斷片（models/frag）沿用整艘船的材質，換貼圖後自動一致。
錨點（HP_*）原封不動；新增幾何不超出原本的前後範圍（遊戲以 Z 向長度決定縮放）。
座標：下面一律用 Blender 座標（x 右、y 艦尾方向、z 上；艦首朝 -y）。
"""
import sys, math, random
import numpy as np
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
S = 2048
rng = np.random.default_rng(7)
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
objs = bpy.context.scene.objects
hull = next(o for o in objs if o.type == 'MESH' and o.name.startswith('XZ_Cruiser'))
trim = next(o for o in objs if o.type == 'MESH' and o.name.startswith('XZ_Trim'))
bpy.data.objects.remove(trim)
bpy.context.view_layer.update()
me = hull.data
M = hull.matrix_world.copy()
V = np.array([tuple(M @ v.co) for v in me.vertices])
me.calc_loop_triangles()
tri_v = np.array([t.vertices for t in me.loop_triangles])
tri_l = np.array([t.loops for t in me.loop_triangles])
UV = np.array([tuple(l.uv) for l in me.uv_layers[0].data])
src_img = next(n.image for n in me.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE')
w0, h0 = src_img.size
orig = np.array(src_img.pixels[:], np.float32).reshape(h0, w0, 4)[..., :3]   # row 0 = v0

# ── 合併 UV 縫上的重複頂點，算平滑法線、AO、凸緣程度 ──
_, inv = np.unique(np.round(V * 1e4).astype(np.int64), axis=0, return_inverse=True)
inv = inv.reshape(-1)
Vu = np.zeros((inv.max() + 1, 3)); Vu[inv] = V
Fu = inv[tri_v]
fn = np.cross(Vu[Fu[:, 1]] - Vu[Fu[:, 0]], Vu[Fu[:, 2]] - Vu[Fu[:, 0]])
VN = np.zeros_like(Vu)
for k in range(3):
    np.add.at(VN, Fu[:, k], fn)
VN /= np.linalg.norm(VN, axis=1, keepdims=True) + 1e-12
fnn = fn / (np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12)
bvh = BVHTree.FromPolygons([tuple(p) for p in Vu], [tuple(int(i) for i in f) for f in Fu])

dirs = []
for i in range(48):                       # 半球取樣方向
    z = 1 - (i + .5) / 48; r = math.sqrt(1 - z * z); a = i * 2.39996
    dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))
AO = np.ones(len(Vu))
for i, (p, n) in enumerate(zip(Vu, VN)):
    n = Vector(n); p = Vector(p) + n * 0.02
    q = Vector((0, 0, 1)).rotation_difference(n)
    hit = 0.0
    for d in dirs:
        h = bvh.ray_cast(p, q @ d, 1.6)
        if h[0] is not None:
            hit += 1 - h[3] / 1.6
    AO[i] = 1 - min(1.0, hit / len(dirs) * 1.5)

nb_sum = np.zeros_like(Vu); nb_n = np.zeros(len(Vu))
for a, b in ((0, 1), (1, 2), (2, 0)):
    np.add.at(nb_sum, Fu[:, a], Vu[Fu[:, b]]); np.add.at(nb_n, Fu[:, a], 1)
    np.add.at(nb_sum, Fu[:, b], Vu[Fu[:, a]]); np.add.at(nb_n, Fu[:, b], 1)
convex = np.clip(((Vu - nb_sum / np.maximum(nb_n, 1)[:, None]) * VN).sum(1) * 18, 0, 1)

# ── 光柵化 UV：每個貼圖像素的 3D 位置／面法線／AO／凸緣 ──
P = np.zeros((S, S, 3), np.float32); N = np.zeros((S, S, 3), np.float32)
A_ = np.ones((S, S), np.float32); C_ = np.zeros((S, S), np.float32); mask = np.zeros((S, S), bool)
for t in range(len(tri_v)):
    uv = UV[tri_l[t]] * S - 0.5
    x0, y0 = np.floor(uv.min(0)).astype(int) - 1; x1, y1 = np.ceil(uv.max(0)).astype(int) + 1
    x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, S - 1), min(y1, S - 1)
    if x1 < x0 or y1 < y0:
        continue
    xs, ys = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
    (ax, ay), (bx, by), (cx, cy) = uv
    den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if abs(den) < 1e-9:
        continue
    l0 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / den
    l1 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / den
    l2 = 1 - l0 - l1
    ins = (l0 >= -0.02) & (l1 >= -0.02) & (l2 >= -0.02)
    if not ins.any():
        continue
    L = np.stack([l0[ins], l1[ins], l2[ins]], 1)
    ix, iy = xs[ins], ys[ins]
    fv = Fu[t]
    P[iy, ix] = L @ Vu[fv]; N[iy, ix] = fnn[t]; A_[iy, ix] = L @ AO[fv]; C_[iy, ix] = L @ convex[fv]; mask[iy, ix] = True
print('texels', int(mask.sum()))

iy, ix = np.nonzero(mask)
p, n = P[iy, ix].astype(np.float64), N[iy, ix].astype(np.float64)
ao, cv = A_[iy, ix], C_[iy, ix]
K = len(ix)
x, y, z = p[:, 0], p[:, 1], p[:, 2]
ax_ = np.abs(x)


def hsh(a, b=0, c=0):
    h = (np.asarray(a, np.int64) * 73856093) ^ (np.asarray(b, np.int64) * 19349663) ^ (np.asarray(c, np.int64) * 83492791)
    return ((h % 100003) / 100003.0).astype(np.float32)


def smooth(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


# ── 朱漆區域：沿用原圖的紅色分布，但在 3D 空間平均，得到邊界乾淨的塊面 ──
ou = np.clip((UV[tri_l].reshape(-1, 2) * [w0, h0]).astype(int), 0, [w0 - 1, h0 - 1])
samp = orig[np.clip((iy * h0) // S, 0, h0 - 1), np.clip((ix * w0) // S, 0, w0 - 1)]
red_raw = ((samp[:, 0] > 0.55) & (samp[:, 1] < 0.3)).astype(np.float32)
VS = 0.16
lo = p.min(0) - VS * 2
g = ((p - lo) / VS)
dim = (np.ceil(g.max(0)).astype(int) + 3)
acc = np.zeros(dim); cnt = np.zeros(dim)
gi = np.round(g).astype(int)
np.add.at(acc, tuple(gi.T), red_raw); np.add.at(cnt, tuple(gi.T), 1)


def blur(a):
    for ax in range(3):
        a = (np.roll(a, 1, ax) + 2 * a + np.roll(a, -1, ax)) / 4
    return a


acc, cnt = blur(blur(acc)), blur(blur(cnt))
field = acc / np.maximum(cnt, 1e-6)
gf = np.floor(g).astype(int); fr = g - gf
rv = np.zeros(K)
for dx in (0, 1):
    for dy in (0, 1):
        for dz in (0, 1):
            wt = (fr[:, 0] if dx else 1 - fr[:, 0]) * (fr[:, 1] if dy else 1 - fr[:, 1]) * (fr[:, 2] if dz else 1 - fr[:, 2])
            rv += wt * field[gf[:, 0] + dx, gf[:, 1] + dy, gf[:, 2] + dz]
RED_T = 0.30
red = smooth(RED_T - 0.015, RED_T + 0.015, rv)
gold = (1 - smooth(0.009, 0.022, np.abs(rv - RED_T))) * 0.8

# ── 裝甲分塊：沿艦身的長條鋼板（依面向選投影軸） ──
side = np.abs(n[:, 0]) > np.abs(n[:, 2])
v = np.where(side, z, x)


def plates(v, u, vw, uw, seed):
    row = np.floor(v / vw).astype(np.int64)
    uo = u / uw + hsh(row, seed) * 3.0
    col = np.floor(uo).astype(np.int64)
    ev = np.minimum(v / vw - row, 1 - (v / vw - row)) * vw
    eu = np.minimum(uo - col, 1 - (uo - col)) * uw
    return np.minimum(ev, eu), hsh(row, col, seed)


e1, id1 = plates(v, y, 0.56, 1.9, 1)
e2, id2 = plates(v + 0.14, y, 0.28, 0.7, 2)
sub = id1 > 0.72                              # 部分大板再細分
edge = np.where(sub, np.minimum(e1, e2), e1)
tone = 0.82 + 0.34 * np.where(sub, (id1 + id2) / 2, id1)
groove = 1 - smooth(0.006, 0.018, edge)
bevel = smooth(0.006, 0.04, edge)
hatch = ((id2 > 0.93) & (e2 > 0.045)).astype(np.float32)      # 檢修蓋


def vnoise(q, f):
    g = q * f; i = np.floor(g).astype(np.int64); t = g - i; t = t * t * (3 - 2 * t)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[:, 0] if dx else 1 - t[:, 0]) * (t[:, 1] if dy else 1 - t[:, 1]) * (t[:, 2] if dz else 1 - t[:, 2])
                out = out + w * hsh(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz)
    return out


grime = vnoise(p, 2.3) * 0.6 + vnoise(p, 9.0) * 0.4
streak = vnoise(p * np.array([9.0, 0.7, 9.0]), 1.0)          # 沿艦身方向的拖痕

steel = np.array([0.47, 0.55, 0.68]); steel_d = np.array([0.27, 0.33, 0.45]); lacq = np.array([0.80, 0.085, 0.055])
brass = np.array([0.80, 0.60, 0.27])
keel = smooth(0.1, -0.6, z)[:, None]
base = steel * (1 - keel) + steel_d * keel
base = base * tone[:, None] * (0.88 + 0.24 * grime[:, None]) * (0.93 + 0.14 * streak[:, None])
base = base * (1 - red[:, None]) + lacq * (0.85 + 0.3 * id1[:, None]) * (0.85 + 0.3 * grime[:, None]) * red[:, None]
wear = (cv * smooth(0.35, 0.75, vnoise(p, 14.0)))[:, None]
base = base * (1 - wear * 0.7) + np.array([0.62, 0.66, 0.74]) * wear * 0.7
base = base * (1 - gold[:, None]) + brass * gold[:, None]
base *= (1 - 0.62 * groove)[:, None]
base *= (1 - 0.18 * hatch)[:, None]
base *= (0.55 + 0.45 * ao)[:, None]
metal = 0.35 + 0.15 * id1 - 0.2 * red + 0.5 * gold + 0.3 * wear[:, 0]
rough = 0.50 + 0.14 * (grime - 0.5) - 0.16 * red + 0.2 * groove - 0.18 * gold

# ── 發光：舷側飾線、艦首雙叉脊線、舷窗 ──
emis = np.zeros((K, 3))
cyan = np.array([0.16, 0.86, 1.0]); warm = np.array([1.0, 0.72, 0.34])


def line(mask_, dist, w=0.022):
    core = (1 - smooth(w * 0.5, w, dist)) * mask_
    halo = (1 - smooth(w, w * 4.0, dist)) * mask_
    return core, halo


cores = np.zeros(K); halos = np.zeros(K)
sidef = smooth(0.35, 0.65, np.abs(n[:, 0]))
dash = lambda u, per, duty: (((u / per) % 1.0) < duty).astype(np.float32)
for zc, y0, y1, slope, per, duty in ((0.36, -5.6, 7.3, 0.010, 2.6, 0.93), (0.86, -4.6, 1.4, -0.012, 0.9, 0.72), (-0.34, -4.4, 6.8, 0.022, 1.7, 0.86)):
    zz = zc + slope * y + 0.05 * np.sin(y * 0.55)
    c, h = line(sidef * (y > y0) * (y < y1) * dash(y, per, duty), np.abs(z - zz))
    cores = np.maximum(cores, c); halos = np.maximum(halos, h)
# 艦首雙叉（y 越負越靠前）與艦尾翼刃的外緣：每個縱向切片取最外側
bins = np.linspace(y.min(), y.max(), 90)
bi = np.clip(np.digitize(y, bins) - 1, 0, len(bins) - 2)
for sg in (1, -1):
    for zlo, zhi, ylo, yhi in ((-3, 3, -10.9, -4.6), (-2.5, -0.55, -3.0, 10.9)):
        m = (x * sg > 0.3) & (np.abs(n[:, 0]) > 0.45) & (z > zlo) & (z < zhi) & (y > ylo) & (y < yhi)
        xm = np.full(len(bins), np.nan)
        for b in range(len(bins) - 1):
            s_ = m & (bi == b)
            if s_.sum() > 20:
                xm[b] = np.percentile(x[s_] * sg, 97)
        ok = ~np.isnan(xm)
        if ok.sum() < 4:
            continue
        sm = np.interp(np.arange(len(bins)), np.nonzero(ok)[0], xm[ok])
        sm = np.convolve(np.pad(sm, 3, mode='edge'), np.ones(7) / 7, 'valid')
        curve = np.interp(y, (bins[:-1] + bins[1:]) / 2, sm[:-1])
        c, h = line(m.astype(np.float32) * dash(y, 1.6, 0.86), np.abs(x * sg - curve), 0.022)
        cores = np.maximum(cores, c); halos = np.maximum(halos, h)
emis += cyan * cores[:, None] + cyan * (halos * 0.12)[:, None]
base = base * (1 - cores[:, None]) + cyan * 0.25 * cores[:, None]
# 舷窗：側面中段的小燈，成排、部分熄燈
for row, (zz, ylo, yhi) in enumerate(((0.10, -3.6, 5.8), (0.60, -2.6, 3.4), (0.20, -7.8, -4.8), (1.45, -0.6, 3.6), (1.85, 0.0, 2.8))):
    cell = np.floor(y / 0.13).astype(np.int64)
    lit = (hsh(cell, row, 9) > 0.45) & (hsh(cell // 6, row, 11) > 0.3)
    w_ = lit & (np.abs(z - zz - 0.010 * y) < 0.028) & (np.abs(y / 0.13 - cell - 0.5) < 0.24) & (y > ylo) & (y < yhi) & (np.abs(n[:, 0]) > 0.6)
    emis[w_] = warm * (0.55 + 0.45 * hsh(cell[w_], row, 13))[:, None]
    base[w_] = warm * 0.3
    frame = (np.abs(z - zz - 0.010 * y) < 0.05) & (y > ylo) & (y < yhi) & (np.abs(n[:, 0]) > 0.6) & ~w_
    base[frame] *= 0.6

# 高度（做法線貼圖）
height = bevel * 0.6 - groove * 0.4 + hatch * 0.35 + gold * 0.3 - cores * 0.5


def img(vals, fill):
    a = np.zeros((S, S, vals.shape[1]), np.float32) + np.array(fill, np.float32)
    a[iy, ix] = vals
    m = mask.copy()
    for _ in range(8):                        # 向外擴邊，避免 UV 縫露出底色
        for axis, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
            src_m = np.roll(m, sh, axis); new = src_m & ~m
            a[new] = np.roll(a, sh, axis)[new]; m |= new
    return a


hgt = img(height[:, None], [0])[..., 0]
for _ in range(1):
    hgt = (hgt * 2 + np.roll(hgt, 1, 0) + np.roll(hgt, -1, 0) + np.roll(hgt, 1, 1) + np.roll(hgt, -1, 1)) / 6
du = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 0.5
dv = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 0.5
nm = np.dstack([-du * 2.0, -dv * 2.0, np.ones_like(du)])
nm /= np.linalg.norm(nm, axis=2, keepdims=True)
nm = nm * 0.5 + 0.5

B = img(np.clip(base, 0, 1), [0.2, 0.24, 0.3])
E = img(np.clip(emis, 0, 1), [0, 0, 0])
ORM = img(np.stack([ao, np.clip(rough, 0.2, 0.95), np.clip(metal, 0, 1)], 1), [1, 0.55, 0.35])


def bim(name, arr, noncolor=False, size=None):
    im = Image.fromarray((np.clip(arr, 0, 1)[::-1] * 255 + 0.5).astype(np.uint8))
    if size:
        im = im.resize((size, size), Image.LANCZOS)
    ext = 'png' if noncolor == 'png' else 'jpg'
    path = f'{dst}.{name}.{ext}'
    im.save(path, quality=88)
    bi_ = bpy.data.images.load(path)
    if noncolor:
        bi_.colorspace_settings.name = 'Non-Color'
    bi_.pack()
    return bi_, path


tex_b = bim('base', B); tex_e = bim('emis', E, size=1024); tex_orm = bim('orm', ORM, True, 1024); tex_n = bim('normal', nm, True)


def material(name, b, e, orm=None, normal=None, interp='Linear'):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes['Principled BSDF']

    def tn(im):
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; t.interpolation = interp
        return t
    nt.links.new(tn(b).outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(tn(e).outputs['Color'], bsdf.inputs['Emission Color'])
    bsdf.inputs['Emission Strength'].default_value = 1.0
    if orm:
        sep = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(tn(orm).outputs['Color'], sep.inputs['Color'])
        nt.links.new(sep.outputs['Green'], bsdf.inputs['Roughness']); nt.links.new(sep.outputs['Blue'], bsdf.inputs['Metallic'])
    if normal:
        nn = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn(normal).outputs['Color'], nn.inputs['Color'])
        nt.links.new(nn.outputs['Normal'], bsdf.inputs['Normal'])
    return m


me.materials.clear()
me.materials.append(material('XZ_Cruiser_mat', tex_b[0], tex_e[0], tex_orm[0], tex_n[0]))
# 稜線銳利化（外形不變，只改著色法線）
bpy.context.view_layer.objects.active = hull
bm = bmesh.new(); bm.from_mesh(me)
for f in bm.faces:
    f.smooth = True
for e in bm.edges:
    if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(42):
        e.smooth = False
bm.to_mesh(me); bm.free()
if 'custom_normal' in me.attributes:
    me.attributes.remove(me.attributes['custom_normal'])

# ── 細節幾何（零件名仍叫 XZ_Trim）：色票貼圖，一個材質 ──
SW = {'gun': 0, 'plate': 1, 'red': 2, 'gold': 3, 'cyan': 4, 'warm': 5, 'dark': 6}
cols = [(0.13, 0.15, 0.20), (0.33, 0.39, 0.49), (0.46, 0.06, 0.05), (0.82, 0.62, 0.28), (0.05, 0.22, 0.26), (0.3, 0.2, 0.1), (0.05, 0.06, 0.08)]
emi = [(0, 0, 0)] * 4 + [(0.16, 0.86, 1.0), (1.0, 0.7, 0.32), (0, 0, 0)]
pal = np.zeros((8, 64, 3)); pale = np.zeros((8, 64, 3))
for i, (c, e) in enumerate(zip(cols, emi)):
    pal[:, i * 8:(i + 1) * 8] = c; pale[:, i * 8:(i + 1) * 8] = e
pal[:, 56:] = cols[0]
tp = bim('pal', pal, 'png'); tpe = bim('pale', pale, 'png'); tp[0].colorspace_settings.name = 'sRGB'; tpe[0].colorspace_settings.name = 'sRGB'
dm = material('trim', tp[0], tpe[0], interp='Closest')
dm.node_tree.nodes['Principled BSDF'].inputs['Metallic'].default_value = 0.55
dm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.42

D = bmesh.new()
uvl = D.loops.layers.uv.new('UVMap')


def face(vs, col):
    try:
        f = D.faces.new(vs)
    except ValueError:
        return
    for l in f.loops:
        l[uvl].uv = ((SW[col] * 8 + 4) / 64, 0.5)


def frame(nrm, fwd=Vector((0, -1, 0))):
    n_ = Vector(nrm).normalized()
    f = fwd - n_ * fwd.dot(n_)
    if f.length < 1e-3:
        f = Vector((1, 0, 0)) - n_ * n_.x
    f.normalize()
    return f.cross(n_).normalized(), f, n_


def box(c, size, col, ax=None, taper=1.0):
    r, f, u = ax or frame((0, 0, 1))
    c = Vector(c); hx, hy, hz = size[0] / 2, size[1] / 2, size[2]
    vs = []
    for dz, k in ((0, 1.0), (hz, taper)):
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            vs.append(D.verts.new(c + r * sx * hx * k + f * sy * hy * k + u * dz))
    for q in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        face([vs[i] for i in q], col)


def tube(a, b, r0, r1, col, seg=8, cap=True):
    a, b = Vector(a), Vector(b); d = (b - a).normalized()
    s = d.orthogonal().normalized(); t = d.cross(s)
    ra = [D.verts.new(a + (s * math.cos(i / seg * 6.2832) + t * math.sin(i / seg * 6.2832)) * r0) for i in range(seg)]
    rb = [D.verts.new(b + (s * math.cos(i / seg * 6.2832) + t * math.sin(i / seg * 6.2832)) * r1) for i in range(seg)]
    for i in range(seg):
        j = (i + 1) % seg
        face([ra[i], ra[j], rb[j], rb[i]], col)
    if cap:
        face(rb, col); face(ra[::-1], col)


def surf(px, py, down=True):
    o = Vector((px, py, 8 if down else -8))
    return bvh.ray_cast(o, Vector((0, 0, -1 if down else 1)), 20)


def turret(px, py, s=1.0):
    h = surf(px, py)
    if h[0] is None:
        return
    z = h[0].z - 0.05 * s
    tube((px, py, z), (px, py, z + 0.13 * s), 0.34 * s, 0.30 * s, 'dark', 10)
    tube((px, py, z + 0.13 * s), (px, py, z + 0.165 * s), 0.315 * s, 0.315 * s, 'gold', 10)
    box((px, py + 0.02 * s, z + 0.165 * s), (0.46 * s, 0.52 * s, 0.17 * s), 'plate', taper=0.72)
    box((px, py + 0.12 * s, z + 0.335 * s), (0.18 * s, 0.2 * s, 0.045 * s), 'red')
    for sx in (-0.09, 0.09):
        tube((px + sx * s, py - 0.2 * s, z + 0.25 * s), (px + sx * s, py - 0.78 * s, z + 0.26 * s), 0.035 * s, 0.028 * s, 'gun', 6)
        tube((px + sx * s, py - 0.72 * s, z + 0.26 * s), (px + sx * s, py - 0.80 * s, z + 0.26 * s), 0.046 * s, 0.046 * s, 'dark', 6)


for py, s_ in ((-3.5, 1.15), (-1.0, 0.95), (-5.0, 0.8), (5.2, 0.85)):
    turret(0.0, py, s_)
for sg in (-1, 1):
    for py in (-2.2, 0.6, 3.2):
        turret(sg * 0.62, py, 0.55)

# 引擎噴口：外環（銅）＋內圈發光
for ex, er in ((0.0, 0.2), (-0.32, 0.14), (0.32, 0.14)):
    h = bvh.ray_cast(Vector((ex, 12, 0.35)), Vector((0, -1, 0)), 8)
    ey = min(h[0].y if h[0] is not None else 8.3, 9.6)
    tube((ex, ey - 0.25, 0.35), (ex, ey + 0.22, 0.35), er * 0.92, er * 1.12, 'gold' if ex == 0 else 'gun', 12, cap=False)
    tube((ex, ey + 0.02, 0.35), (ex, ey + 0.06, 0.35), er * 0.82, er * 0.82, 'cyan', 12)

# 裝甲凸件：在朝上／朝下的平緩面上散布，沿艦身對齊
placed = []
order = list(range(len(Fu))); random.shuffle(order)
area = np.linalg.norm(fn, axis=1) / 2
for t in order:
    if len(placed) >= 170:
        break
    nn = fnn[t]
    if abs(nn[2]) < 0.75 or area[t] < 0.006:
        continue
    c = Vector(Vu[Fu[t]].mean(0))
    if c.y < -9.5 or c.y > 8.0 or any((c - q).length < 0.34 for q in placed):
        continue
    nv = Vector(nn)
    if bvh.ray_cast(c + nv * 0.03, nv, 0.5)[0] is not None:
        continue
    placed.append(c)
    ax = frame(nn)
    k = random.random()
    base_pt = c - nv * 0.02
    if k < 0.5:
        box(base_pt, (random.uniform(.08, .2), random.uniform(.16, .42), random.uniform(.045, .075)), 'plate' if k < 0.32 else 'gun', ax, 0.8)
    elif k < 0.72:
        for i in range(3):
            box(base_pt + ax[0] * (i - 1) * 0.055, (0.026, random.uniform(.14, .28), 0.05), 'dark', ax)
    elif k < 0.86:
        tube(base_pt, base_pt + nv * 0.07, 0.06, 0.045, 'gun', 8)
        tube(base_pt + nv * 0.07, base_pt + nv * 0.085, 0.025, 0.025, 'warm' if k < 0.78 else 'cyan', 6)
    else:
        tube(base_pt - ax[1] * 0.2 + nv * 0.05, base_pt + ax[1] * 0.2 + nv * 0.05, 0.022, 0.022, 'gold' if k > 0.95 else 'gun', 6)

# 天線桅杆（艦橋後方）
for px, py, L in ((0.0, 2.2, 0.85), (-0.22, 2.55, 0.55), (0.22, 2.55, 0.55)):
    h = surf(px, py)
    if h[0] is None:
        continue
    b0 = h[0] - Vector((0, 0, 0.05)); top = b0 + Vector((0, L * 0.35, L))
    tube(b0, top, 0.028, 0.008, 'gun', 6)
    box(b0.lerp(top, 0.62), (0.2, 0.03, 0.022), 'gun')
    tube(top, top + Vector((0, 0, 0.05)), 0.02, 0.02, 'cyan', 6)

bmesh.ops.recalc_face_normals(D, faces=D.faces)
dme = bpy.data.meshes.new('XZ_Trim'); D.to_mesh(dme); D.free()
dme.materials.append(dm)
det = bpy.data.objects.new('XZ_Trim', dme); bpy.context.scene.collection.objects.link(det)

bpy.context.view_layer.update()
dv_ = np.array([tuple(v.co) for v in dme.vertices])
print('detail tris', sum(len(p_.vertices) - 2 for p_ in dme.polygons), 'hull y', V[:, 1].min().round(3), V[:, 1].max().round(3), 'detail y', dv_[:, 1].min().round(3), dv_[:, 1].max().round(3))
assert dv_[:, 1].min() >= V[:, 1].min() and dv_[:, 1].max() <= V[:, 1].max(), 'detail changes ship length'

bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:
    o.select_set(o.type in ('MESH', 'EMPTY'))
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_materials='EXPORT', export_cameras=False, export_lights=False, export_animations=False, export_image_format='AUTO')
import os
for _, path in (tex_b, tex_e, tex_orm, tex_n, tp, tpe):
    os.remove(path)
print('exported', dst, os.path.getsize(dst))
