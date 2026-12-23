"""螺絲咕姆的星球級母艦「螺絲星」（依官方美術重做；網頁 v3 與 Godot 共用）。

  pip install bpy
  python -I moon_build.py ../../../assets/space-war/models/moon_v3.glb

Blender 座標：艦首（正面）朝 -y、上為 +z；半徑 17（遊戲內依 Z 向長度 34 縮放）。
構成：五／六角窗格球殼（正面與上方透光、其餘深藍裝甲＋燈點）、內部金色光核與環架、
七道匯聚到前下方樞紐的大弧肋、下半部層疊藍白外殼、錨點 HP_GUN_1..12。
所有材質都帶一點自發光：網頁版會替完全不發光的材質加程序化面板格紋。
"""
import sys, math, random
import bpy, bmesh
from mathutils import Vector

dst = sys.argv[1]
rnd = random.Random(42)
bpy.ops.wm.read_factory_settings(use_empty=True)
R = 17.0


def mat(name, color, rough=0.4, metal=0.6, emit=(0.006, 0.008, 0.014), alpha=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    b.inputs['Emission Color'].default_value = (*emit, 1); b.inputs['Emission Strength'].default_value = 1.0
    if alpha < 1:
        b.inputs['Alpha'].default_value = alpha; m.surface_render_method = 'BLENDED'; m.use_backface_culling = True
    return m


MATS = [
    mat('moon_shell', (0.035, 0.055, 0.14), 0.28, 0.75),            # 0 深藍裝甲
    mat('moon_frame', (0.13, 0.17, 0.30), 0.30, 0.75),              # 1 窗框
    mat('moon_rib', (0.20, 0.24, 0.36), 0.32, 0.70),                # 2 大弧肋
    mat('moon_pale', (0.48, 0.60, 0.88), 0.32, 0.5, (0.05, 0.08, 0.17)),   # 3 下半部藍白外殼
    mat('moon_gold', (0.45, 0.28, 0.08), 0.35, 0.8, (0.55, 0.30, 0.07)),    # 4 金色光邊
    mat('moon_core', (0.5, 0.28, 0.08), 0.6, 0.0, (0.85, 0.46, 0.12)),        # 5 光核
    mat('moon_warm', (0.3, 0.2, 0.1), 0.5, 0.0, (1.0, 0.78, 0.45)),         # 6 暖色燈
    mat('moon_white', (0.3, 0.32, 0.36), 0.5, 0.0, (0.75, 0.88, 1.0)),      # 7 冷白燈
    mat('moon_inner', (0.16, 0.10, 0.06), 0.5, 0.5, (0.16, 0.085, 0.022)),   # 8 內部結構
    mat('moon_lit', (0.4, 0.22, 0.08), 0.6, 0.1, (0.55, 0.30, 0.08)),      # 9 內層亮板
    mat('moon_ray', (0.5, 0.4, 0.25), 0.6, 0.0, (1.0, 0.80, 0.48)),         # 10 光芒
]
GLASS = mat('v3_glass', (0.35, 0.55, 0.9), 0.06, 0.2, (0.01, 0.02, 0.05), alpha=0.14)


class B:
    def __init__(self, name, mats):
        self.name, self.mats, self.bm = name, mats, bmesh.new()

    def face(self, pts, mi, smooth=False):
        try:
            f = self.bm.faces.new([self.bm.verts.new(Vector(p)) for p in pts])
        except ValueError:
            return
        f.material_index = mi; f.smooth = smooth

    def box(self, c, ax, size, mi):
        u, v, n = ax; c = Vector(c); hx, hy, hz = (s / 2 for s in size)
        P = [c + u * sx * hx + v * sy * hy + n * sz * hz for sz in (-1, 1) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for q in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            self.face([P[i] for i in q], mi)

    def torus(self, c, axis, r, tr, mi, seg=96, side=8):
        axis = Vector(axis).normalized(); a = axis.orthogonal().normalized(); b = axis.cross(a); c = Vector(c)
        rings = []
        for i in range(seg):
            t = i / seg * math.tau; d = a * math.cos(t) + b * math.sin(t)
            rings.append([self.bm.verts.new(c + d * (r + tr * math.cos(k / side * math.tau)) + axis * tr * math.sin(k / side * math.tau)) for k in range(side)])
        for i in range(seg):
            for k in range(side):
                f = self.bm.faces.new((rings[i][k], rings[(i + 1) % seg][k], rings[(i + 1) % seg][(k + 1) % side], rings[i][(k + 1) % side])); f.material_index = mi; f.smooth = True

    def strip(self, pts, side_dirs, w, mi):
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]; sa, sb = side_dirs[i] * w / 2, side_dirs[i + 1] * w / 2
            self.face([a - sa, a + sa, b + sb, b - sb], mi)

    def finish(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.name); self.bm.to_mesh(me); self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        o = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(o)
        print(self.name, 'tris', sum(len(p.vertices) - 2 for p in me.polygons))


hull = B('Moon_Hull', MATS)
glass = B('Moon_Glass', [GLASS])


def frame_of(n):
    n = n.normalized(); u = n.orthogonal().normalized()
    return u, n.cross(u), n


def slerp_dir(d, r):
    return d.normalized() * r


# ── 球殼：二十面體的對偶（12 個五角形＋30 個六角形） ──
ico = bmesh.new(); bmesh.ops.create_icosphere(ico, subdivisions=2, radius=1.0)
ico.verts.ensure_lookup_table(); ico.faces.ensure_lookup_table()
FRONT = Vector((0.0, -0.80, 0.35)).normalized()
HUB = Vector((0.0, -0.52, -0.85)).normalized()
cells = []
for v in ico.verts:
    c = v.co.normalized(); u, w, _ = frame_of(c)
    pts = [f.calc_center_median().normalized() for f in v.link_faces]
    pts.sort(key=lambda p: math.atan2((p - c).dot(w), (p - c).dot(u)))
    window = c.dot(FRONT) > 0.30 or (c.z > 0.15 and rnd.random() < 0.35)
    cells.append((c, pts, window))
ico.free()


def toward(c, p, k):                     # 從窗格中心往角點走 k（0~1），回傳單位向量
    return (c.lerp(p, k)).normalized()


def poly_ring(c, pts, k0, r0, k1, r1, mi, b=hull, sub=4):
    n = len(pts)
    for i in range(n):
        p, q = pts[i], pts[(i + 1) % n]
        for s in range(sub):
            a0 = p.lerp(q, s / sub).normalized(); a1 = p.lerp(q, (s + 1) / sub).normalized()
            b.face([toward(c, a0, k0) * r0, toward(c, a1, k0) * r0, toward(c, a1, k1) * r1, toward(c, a0, k1) * r1], mi, True)


def fill(c, pts, k, r, mi, b=hull, rings=4, sub=4):
    for j in range(rings):
        k0 = k * (1 - j / rings); k1 = k * (1 - (j + 1) / rings)
        poly_ring(c, pts, k0, r, max(k1, 0.001), r, mi, b, sub)


lights = 0
for c, pts, window in cells:
    poly_ring(c, pts, 1.0, R, 0.94, R + 0.42, 1)                       # 凸起的框
    poly_ring(c, pts, 0.94, R + 0.42, 0.86, R + 0.30, 1)
    poly_ring(c, pts, 0.86, R + 0.30, 0.83, R - 0.10, 0)
    if window:
        poly_ring(c, pts, 0.845, R + 0.12, 0.80, R + 0.12, 4)           # 金色光邊
        fill(c, pts, 0.83, R - 0.12, 0, glass, rings=4)
        for i in range(len(pts)):                                        # 中心放射的窗櫺
            if len(pts) == 6 and i % 2:
                continue
            path = [toward(c, pts[i], 0.83 * s / 8) * (R - 0.02) for s in range(1, 9)]
            sd = [(toward(c, pts[i], 0.5)).cross(c).normalized()] * len(path)
            hull.strip(path, sd, 0.16, 1)
        hull.torus(c * (R - 0.02), c, 0.75, 0.10, 1, 24, 6)
        hull.torus(c * (R + 0.02), c, 0.50, 0.04, 4, 20, 5)
    else:
        fill(c, pts, 0.83, R - 0.05, 0)
        poly_ring(c, pts, 0.62, R + 0.02, 0.58, R + 0.16, 1)             # 內層凸緣
        poly_ring(c, pts, 0.58, R + 0.16, 0.54, R + 0.02, 0)
        for i in range(len(pts)):
            if rnd.random() < 0.6:
                p, q = pts[i], pts[(i + 1) % len(pts)]
                m = p.lerp(q, 0.5).normalized()
                for s in range(rnd.randint(4, 10)):                        # 成排的燈
                    d = toward(c, p.lerp(q, 0.25 + 0.05 * s).normalized(), 0.70)
                    ax = frame_of(d); hull.box(d * (R + 0.02), ax, (0.085, 0.085, 0.03), 6 if rnd.random() < 0.45 else 7); lights += 1
    for p in pts:                                                        # 角點節點燈
        if rnd.random() < 0.4:
            ax = frame_of(p); hull.box(p * (R + 0.48), ax, (0.22, 0.22, 0.1), 7 if rnd.random() < 0.6 else 6)

# 散落的微小燈火
while lights < 3600:
    d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
    best = max(cells, key=lambda cc: cc[0].dot(d))
    if best[2]:
        continue
    u, w, n = frame_of(d)
    hull.face([d * (R + 0.04) + u * sx * 0.032 + w * sy * 0.032 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], 6 if rnd.random() < 0.4 else 7)
    lights += 1

# ── 大弧肋：由前下方樞紐出發的七道大圓弧 ──
e1, e2, _ = frame_of(HUB)
for k in range(7):
    a = k / 7 * math.tau + 0.22
    side = e1 * math.cos(a) + e2 * math.sin(a)
    normal = HUB.cross(side).normalized()
    pts = [HUB * math.cos(t) + side * math.sin(t) for t in (0.08 + (math.pi - 0.20) * i / 70 for i in range(71))]
    for i in range(70):
        d0, d1 = pts[i], pts[i + 1]
        w0 = 0.62 * (0.55 + 0.45 * math.sin(math.pi * i / 70)); w1 = 0.62 * (0.55 + 0.45 * math.sin(math.pi * (i + 1) / 70))
        lo0, lo1 = R + 0.5, R + 0.5; hi = R + 1.15
        q = lambda d, off, r: d * r + normal * off
        hull.face([q(d0, -w0, hi), q(d0, w0, hi), q(d1, w1, hi), q(d1, -w1, hi)], 2, True)
        hull.face([q(d0, -w0, lo0), q(d0, -w0, hi), q(d1, -w1, hi), q(d1, -w1, lo1)], 0)
        hull.face([q(d0, w0, hi), q(d0, w0, lo0), q(d1, w1, lo1), q(d1, w1, hi)], 0)
        for sgn in (-1, 1):                                               # 肋緣光條
            hull.face([q(d0, sgn * w0 * 0.82, hi + 0.02), q(d0, sgn * w0 * 0.92, hi + 0.02), q(d1, sgn * w1 * 0.92, hi + 0.02), q(d1, sgn * w1 * 0.82, hi + 0.02)], 7 if sgn > 0 else 4)

# 樞紐
for rr, tr, mi, off in ((2.5, 0.42, 2, 1.0), (1.75, 0.16, 4, 1.45), (0.95, 0.30, 1, 1.5), (3.3, 0.10, 7, 0.7)):
    hull.torus(HUB * (R + off), HUB, rr, tr, mi, 48, 8)
for i in range(16):
    a = i / 16 * math.tau; d = e1 * math.cos(a) + e2 * math.sin(a)
    hull.box(HUB * (R + 1.25) + d * 1.6, (d, HUB.cross(d), HUB), (1.6, 0.18, 0.22), 2)

# ── 下半部：層疊的藍白外殼 ──
for lat, half, rr, gaps in ((-34, 4.5, R + 0.75, 9), (-47, 5.0, R + 1.05, 7), (-61, 5.0, R + 0.85, 6), (-74, 4.0, R + 0.6, 5)):
    N = 120
    for i in range(N):
        if (i % (N // gaps)) < 2:
            continue
        a0, a1 = i / N * math.tau, (i + 1) / N * math.tau
        def P(a, la, r):
            la = math.radians(la); return Vector((math.cos(a) * math.cos(la), math.sin(a) * math.cos(la), math.sin(la))) * r
        mid = P((a0 + a1) / 2, lat, 1).normalized()
        if mid.dot(HUB) > 0.93:
            continue
        hull.face([P(a0, lat + half, rr), P(a1, lat + half, rr), P(a1, lat - half, rr + 0.25), P(a0, lat - half, rr + 0.25)], 3, True)
        hull.face([P(a0, lat + half, rr), P(a0, lat + half, R + 0.2), P(a1, lat + half, R + 0.2), P(a1, lat + half, rr)], 0)
        hull.face([P(a0, lat - half, rr + 0.25), P(a1, lat - half, rr + 0.25), P(a1, lat - half, R + 0.2), P(a0, lat - half, R + 0.2)], 0)
        if i % 3 == 0:
            d = P((a0 + a1) / 2, lat, 1); ax = frame_of(d); hull.box(d * (rr + 0.2), ax, (0.12, 0.12, 0.05), 6)

# 齒輪（樞紐兩側）
for sx in (-1, 1):
    d = Vector((sx * 0.55, -0.45, -0.70)).normalized(); c = d * (R + 1.3)
    hull.torus(c, d, 1.9, 0.28, 2, 40, 6); hull.torus(c, d, 0.55, 0.22, 1, 24, 6)
    u, w, n = frame_of(d)
    for i in range(20):
        a = i / 20 * math.tau; dd = u * math.cos(a) + w * math.sin(a)
        hull.box(c + dd * 2.25, (dd, n.cross(dd), n), (0.55, 0.34, 0.45), 2)
    for i in range(6):
        a = i / 6 * math.tau; dd = u * math.cos(a) + w * math.sin(a)
        hull.box(c + dd * 1.1, (dd, n.cross(dd), n), (1.6, 0.18, 0.2), 1)

# ── 內部：光核、環架、內城燈火 ──
core = bmesh.new(); bmesh.ops.create_icosphere(core, subdivisions=4, radius=5.2)
for f in core.faces:
    hull.face([v.co.copy() for v in f.verts], 5, True)
core.free()
for k in range(9):                                                        # 包住光核的細環架
    d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
    hull.torus((0, 0, 0), d, 5.55 + 0.17 * k, 0.09 if k % 3 else 0.16, 8 if k % 3 else 1, 72, 5)
for axis, rr, tr in (((0, 0, 1), 8.6, 0.30), ((1, 0.2, 0), 10.2, 0.26), ((0.2, 1, 0.4), 11.8, 0.22), ((0, 0, 1), 14.0, 0.30)):
    hull.torus((0, 0, 0), axis, rr, tr, 8, 96, 8)
    hull.torus((0, 0, 0), axis, rr + tr, 0.05, 4, 96, 4)
for i in range(520):                                                      # 朝外生長的內部樓體
    d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
    u, w, n = frame_of(d); h = rnd.uniform(0.6, 3.0); base = rnd.uniform(12.2, 13.0)
    hull.box(d * (base + h / 2), (u, w, n), (rnd.uniform(.25, .7), rnd.uniform(.25, .7), h), 8)
    if rnd.random() < 0.7:
        hull.box(d * (base + h + 0.03), (u, w, n), (0.14, 0.14, 0.06), 6)
for i in range(1400):
    d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
    u, w, n = frame_of(d); r = rnd.uniform(12.0, 12.4)
    hull.face([d * r + u * sx * 0.07 + w * sy * 0.07 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], 6)
for i in range(18):                                                       # 由光核撐向外殼的支柱
    d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
    u, w, n = frame_of(d); hull.box(d * 10.8, (u, w, n), (0.22, 0.22, 11.4), 8)

# 內層亮板：朝外的弧形樓板，隔著窗看進去是一片片暖光
for i in range(150):
    d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
    u, w, n = frame_of(d); r = rnd.uniform(9.0, 11.4); sx, sy = rnd.uniform(0.3, 1.3), rnd.uniform(0.1, 0.45)
    hull.face([d * r + u * a * sx + w * b * sy for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], 9)
# 光芒：由光核射向正面窗格的細長錐（官方圖中央的星芒）
rays = sorted((c for c, pts, window in cells if window and c.dot(FRONT) > 0.45), key=lambda c: -c.dot(FRONT))
for k, c in enumerate(rays):
    for j in range(3 if k < 4 else 1):
        d = (c + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * (0.04 + 0.12 * (j > 0))).normalized()
        u, w, n = frame_of(d); base = 0.34 if j == 0 else 0.16; tip = d * (R - 0.4 - (0 if j == 0 else rnd.uniform(1, 4)))
        ring = [d * 5.3 + (u * math.cos(t) + w * math.sin(t)) * base for t in (0, math.tau / 3, 2 * math.tau / 3)]
        for q in range(3):
            hull.face([ring[q], ring[(q + 1) % 3], tip], 10)

hull.finish(); glass.finish()


def anchor(name, p):
    e = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(e); e.location = p


for i in range(12):
    a = i / 12 * math.tau
    d = Vector((math.cos(a) * 0.62, -0.72, math.sin(a) * 0.62)).normalized()
    anchor('HP_GUN_%d' % (i + 1), d * (R + 1.3))
anchor('HP_ENGINE_1', Vector((0, R + 0.5, 0)))
anchor('HP_COCKPIT', Vector((0, -R - 2, 3)))

bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT', export_cameras=False, export_lights=False, export_animations=False)
import os
print('exported', dst, os.path.getsize(dst) // 1024, 'KB')
