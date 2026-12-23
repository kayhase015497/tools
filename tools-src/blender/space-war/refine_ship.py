"""精雕其餘艦艇（網頁 v3 與 Godot 共用）：保留原配色與外形，疊加分件／凹槽／磨損／接觸陰影／舷窗／法線貼圖，部分艦加砲塔與凸件。

  pip install bpy==5.3.1 numpy pillow
  python -I refine_ship.py <模型資料夾> ipc hss ...      → <名稱>_v3.glb（原檔不動；巡洋艦另見 refine_cruiser.py）

保留原 UV 與零件名：爆炸斷片沿用整艘船的材質。新增幾何獨立成 V3_Detail 零件，不超出原本的前後範圍，錨點不動。
星槎（fighter）與軍團母艦（whale）沿用原模型（使用者指定原本的質感較好）。
空間站尾部圓環換成正圓光滑的生活圈；仙舟無畏艦甲板的圓盤換成玻璃穹頂城市（見 extras()）。
護衛艦的 UV 大量重疊（多為左右鏡射）：花紋一律用 |x| 計算；位置仍衝突的像素只保留原貼圖。
"""
import sys, os, math, random
import numpy as np
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image

#        貼圖邊長  分件長(佔艦長) 溝槽 舷窗密度 砲塔 凸件 天線  albedo  style
CFG = {
    'frigate':     dict(tex=2048, plate=0.060, groove=0.35, win=0.25, turret=0, greeb=0,   mast=0, alb=0.86, style='panel', wear=0.5),
    'ipc':         dict(tex=2048, plate=0.095, groove=0.40, win=0.60, turret=3, greeb=150, mast=3, alb=1.00, style='panel', wear=0.8),
    'hss':         dict(tex=2048, plate=0.062, groove=0.14, win=0.55, turret=0, greeb=180, mast=8, alb=1.00, style='ceramic', wear=0.06),
    'xzd':         dict(tex=2048, plate=0.038, groove=0.36, win=0.70, turret=4, greeb=150, mast=2, alb=0.92, style='panel', wear=0.6),
    'ipc_sid':     dict(tex=2048, plate=0.075, groove=0.40, win=0.45, turret=0, greeb=90,  mast=4, alb=1.00, style='panel', wear=0.7),
    'ipc_fighter': dict(tex=1024, plate=0.260, groove=0.28, win=0.0,  turret=0, greeb=0,   mast=0, alb=0.86, style='panel', wear=0.7),
}


def hsh(a, b=0, c=0):
    h = (np.asarray(a, np.int64) * 73856093) ^ (np.asarray(b, np.int64) * 19349663) ^ (np.asarray(c, np.int64) * 83492791)
    return ((h % 100003) / 100003.0).astype(np.float32)


def smooth(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def vnoise(q, f):
    g = q * f; i = np.floor(g).astype(np.int64); t = g - i; t = t * t * (3 - 2 * t)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[:, 0] if dx else 1 - t[:, 0]) * (t[:, 1] if dy else 1 - t[:, 1]) * (t[:, 2] if dz else 1 - t[:, 2])
                out = out + w * hsh(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz)
    return out


def node_image(mat, socket):
    b = mat.node_tree.nodes.get('Principled BSDF')
    s = b.inputs[socket]
    if not s.is_linked:
        return None
    n = s.links[0].from_node
    while n.type != 'TEX_IMAGE':
        lk = next((i.links[0] for i in n.inputs if i.is_linked), None)
        if not lk:
            return None
        n = lk.from_node
    return n.image


def pixels(img, S):
    w, h = img.size
    a = np.array(img.pixels[:], np.float32).reshape(h, w, 4)[..., :3]      # row 0 = v0
    if (w, h) != (S, S):
        a = np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).resize((S, S), Image.LANCZOS), np.float32) / 255
    return a.copy()


# 尺寸由原模型量測（Blender 座標：y 正向＝艦尾）
RING = dict(cz=3.47, y=28.6, rin=8.6, rout=11.8, t=2.3)                       # 空間站尾部圓環（軸＝艦身長軸）
DOMES = [(0.0, 16.77, 5.83, -0.25, 4.05), (-6.64, 2.28, 3.64, -0.15, 1.95), (5.34, -1.45, 4.21, 0.05, 2.35), (0.0, -12.30, 2.51, 1.0, 1.40),
         (-8.26, 8.35, 1.70, -0.23, 0.95), (8.25, 7.94, 1.70, -0.23, 0.95), (-0.17, 26.48, 1.78, 0.15, 1.05)]   # (x, y, 半徑, 甲板高, 穹頂高)


def cut_faces(hull, inside):
    bm = bmesh.new(); bm.from_mesh(hull.data); M = hull.matrix_world
    kill = [f for f in bm.faces if inside(M @ f.calc_center_median())]
    bmesh.ops.delete(bm, geom=kill, context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.to_mesh(hull.data); bm.free(); print('cut faces', len(kill))


def plain(name, color, rough=0.5, metal=0.2, emit=(0.008, 0.008, 0.01), alpha=1.0):
    """純色材質。emit 一律給一點點：網頁版會替完全不發光的材質加程序化面板格紋。"""
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    b.inputs['Emission Color'].default_value = (*emit, 1); b.inputs['Emission Strength'].default_value = 1.0
    if alpha < 1:
        b.inputs['Alpha'].default_value = alpha; m.surface_render_method = 'BLENDED'; m.use_backface_culling = True
    return m


class Builder:
    def __init__(self, name, mats):
        self.name, self.mats, self.bm = name, mats, bmesh.new()

    def face(self, pts, mi, smooth=False):
        f = self.bm.faces.new([self.bm.verts.new(Vector(p)) for p in pts]); f.material_index = mi; f.smooth = smooth

    def box(self, x, y, z, w, d, h, mi, yaw=0.0, top=1.0):
        c, s_ = math.cos(yaw), math.sin(yaw)
        def P(sx, sy, sz, k): return (x + c * sx * w / 2 * k - s_ * sy * d / 2 * k, y + s_ * sx * w / 2 * k + c * sy * d / 2 * k, z + sz)
        lo = [P(a, b, 0, 1) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; hi = [P(a, b, h, top) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for i in range(4):
            j = (i + 1) % 4; self.face([lo[i], lo[j], hi[j], hi[i]], mi)
        self.face(hi, mi); self.face(lo[::-1], mi)

    def revolve(self, prof, seg, P, mi, smooth=True):
        """prof：[(a, b), …] 剖面；P(a, b, 角度) → 3D 點；相鄰剖面點之間繞一圈。"""
        rings = [[self.bm.verts.new(Vector(P(a, b, i / seg * 6.283185))) for i in range(seg)] for a, b in prof]
        for k in range(len(prof) - 1):
            for i in range(seg):
                j = (i + 1) % seg
                f = self.bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i])); f.material_index = mi; f.smooth = smooth

    def finish(self, recalc=True):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-4)
        if recalc:
            bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.name); self.bm.to_mesh(me); self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        o = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(o)
        print(self.name, 'tris', sum(len(p.vertices) - 2 for p in me.polygons))
        return o


def build_ring():
    g = RING; rm = (g['rin'] + g['rout']) / 2; hw = (g['rout'] - g['rin']) / 2; ht = 0.95; cr = 0.45
    mats = [plain('v3_ring_hull', (0.55, 0.57, 0.62), 0.34, 0.12), plain('v3_ring_trim', (0.09, 0.11, 0.15), 0.4, 0.5),
            plain('v3_ring_light', (0.3, 0.2, 0.1), 0.5, 0.0, (0.95, 0.70, 0.34)), plain('v3_ring_gold', (0.72, 0.52, 0.17), 0.35, 0.65),
            plain('v3_ring_beacon', (0.3, 0.02, 0.02), 0.5, 0.0, (1.0, 0.10, 0.06))]
    B = Builder('V3_Ring', mats)
    def P(r, a, th): return (r * math.cos(th), g['y'] + a, g['cz'] + r * math.sin(th))     # r 半徑、a 軸向偏移
    prof = []                                                                             # 寬扁的圓角剖面
    for cx, cy, a0 in ((rm + hw - cr, ht - cr, 0), (rm - hw + cr, ht - cr, 90), (rm - hw + cr, -ht + cr, 180), (rm + hw - cr, -ht + cr, 270)):
        for k in range(6):
            t = math.radians(a0 + 90 * k / 5); prof.append((cx + cr * math.cos(t), cy + cr * math.sin(t)))
    prof.append(prof[0])
    B.revolve(prof, 180, P, 0)
    def arc(r0, r1, a, th0, th1, mi, n=2):
        for k in range(n):
            t0 = th0 + (th1 - th0) * k / n; t1 = th0 + (th1 - th0) * (k + 1) / n
            B.face([P(r0, a, t0), P(r1, a, t0), P(r1, a, t1), P(r0, a, t1)], mi)
    for side in (-1, 1):                                                                  # 兩個盤面
        a = side * (ht + 0.006)
        B.revolve([(rm - hw * 0.52, a), (rm - hw * 0.52 + 0.06, a)], 180, P, 1)          # 同心細溝
        for i in range(20):                                                               # 放射狀分板線
            th = i / 20 * 6.283185
            arc(rm - hw * 0.46, rm + hw - cr, a, th, th + 0.004, 1, 1)
        for i in range(180):                                                              # 小舷窗
            if i % 9 in (6, 7, 8):
                continue
            th = i / 180 * 6.283185 + 0.012
            arc(rm - hw * 0.74, rm - hw * 0.66, side * (ht + 0.012), th, th + 0.006, 2, 1)
        for k in range(4):                                                                # 金色嵌板
            th = k * math.pi / 2 + 0.55
            arc(rm + 0.15, rm + 0.55, side * (ht + 0.014), th, th + 0.09, 3, 3)
    for i in range(220):                                                                  # 外緣小窗
        if i % 11 in (8, 9, 10):
            continue
        th = i / 220 * 6.283185
        B.face([P(g['rout'] + 0.008, da, th + dt) for da, dt in ((-0.055, -0.003), (-0.055, 0.003), (0.055, 0.003), (0.055, -0.003))], 2)
    rail = g['rin'] - 0.55                                                                # 細內軌與小支架
    B.revolve([(rail + 0.11 * math.cos(t), 0.11 * math.sin(t)) for t in (k / 8 * 6.283185 for k in range(9))], 160, P, 0)
    def rod(th, r0, r1, rad, mi):
        d = Vector((math.cos(th), 0, math.sin(th))); s1 = Vector((-math.sin(th), 0, math.cos(th))); s2 = Vector((0, 1, 0))
        c0 = Vector((0, g['y'], g['cz']))
        ends = [[c0 + d * r + (s1 * math.cos(t) + s2 * math.sin(t)) * rad for t in (k / 6 * 6.283185 for k in range(6))] for r in (r0, r1)]
        for k in range(6):
            k2 = (k + 1) % 6
            B.face([ends[0][k], ends[0][k2], ends[1][k2], ends[1][k]], mi, True)
    for i in range(24):
        rod(i / 24 * 6.283185, rail, g['rin'] + 0.05, 0.05, 1)
    for th in (0.0, math.pi, math.pi / 2):                                                # 三支細輻條（左、右、上）
        rod(th, 3.6, rail, 0.17, 0)
        rod(th, 3.6, rail * 0.55, 0.28, 1)
    for k in range(8):                                                                    # 外緣的針狀天線與紅燈
        th = k / 8 * 6.283185 + 0.32
        ln = 1.9 if k % 2 == 0 else 0.9
        rod(th, g['rout'] - 0.1, g['rout'] + ln, 0.035, 1)
        rod(th, g['rout'] + ln, g['rout'] + ln + 0.09, 0.055, 4)
    B.finish(recalc=False)


def build_domes():
    rnd = random.Random(23)
    mats = [plain('v3_city_ground', (0.05, 0.10, 0.09), 0.8, 0.1), plain('v3_city_wall', (0.55, 0.56, 0.58), 0.6, 0.1),
            plain('v3_city_wall2', (0.30, 0.34, 0.42), 0.5, 0.3), plain('v3_city_roof', (0.42, 0.07, 0.05), 0.45, 0.1),
            plain('v3_city_jade', (0.07, 0.30, 0.26), 0.45, 0.2), plain('v3_city_warm', (0.3, 0.2, 0.1), 0.5, 0.0, (1.0, 0.70, 0.30)),
            plain('v3_city_cool', (0.1, 0.2, 0.25), 0.5, 0.0, (0.45, 0.85, 1.0)), plain('v3_city_rim', (0.20, 0.17, 0.10), 0.35, 0.8)]
    C = Builder('V3_City', mats)
    G = Builder('V3_Glass', [plain('v3_glass', (0.45, 0.75, 0.85), 0.06, 0.1, (0.012, 0.03, 0.04), alpha=0.16)])
    for cx, cy, r, base, h in DOMES:
        z0 = base + 0.06
        def P(rr, zz, th): return (cx + rr * math.cos(th), cy + rr * math.sin(th), zz)
        C.revolve([(0.001, z0), (r * 1.04, z0)], 56, P, 0, False)                          # 地面
        C.revolve([(r * 1.10, base - 0.15), (r * 1.10, z0 + 0.16), (r * 1.02, z0 + 0.20), (r * 1.0, z0)], 56, P, 7, False)   # 基座環
        for k in (0.34, 0.66, 0.93):                                                      # 環狀街道燈
            C.revolve([(r * k - 0.035, z0 + 0.008), (r * k + 0.035, z0 + 0.008)], 48, P, 5, False)
        cell = max(0.30, r / 8.5); n = int(r / cell) + 1
        for i in range(-n, n + 1):
            for j in range(-n, n + 1):
                x = i * cell + rnd.uniform(-.15, .15) * cell; y = j * cell + rnd.uniform(-.15, .15) * cell; d = math.hypot(x, y)
                if d > r * 0.88 or d < cell * 1.3 or rnd.random() < 0.18 or any(abs(d - r * k) < cell * 0.32 for k in (0.34, 0.66)):
                    continue
                roof = math.sqrt(max(0.0, 1 - (d / r) ** 2)) * h
                hh = max(0.12, roof * rnd.uniform(0.22, 0.70) * (1.15 - 0.5 * d / r))
                w = cell * rnd.uniform(0.45, 0.72); yaw = math.atan2(y, x)
                wall = 1 if rnd.random() < 0.6 else 2
                C.box(cx + x, cy + y, z0, w, w * rnd.uniform(.7, 1.2), hh, wall, yaw)
                for k in range(1, min(6, int(hh / 0.16) + 1)):                              # 樓層燈帶
                    if rnd.random() < 0.55:
                        C.box(cx + x, cy + y, z0 + k * 0.15, w * 1.03, w * 0.55, 0.035, 5 if rnd.random() < 0.82 else 6, yaw)
                if rnd.random() < 0.55:                                                     # 中式屋頂
                    col = 3 if rnd.random() < 0.65 else 4
                    C.box(cx + x, cy + y, z0 + hh, w * 1.3, w * 1.3, w * 0.34, col, yaw, 0.12)
        z = z0; w = r * 0.24                                                               # 中央樓閣（層層飛簷）
        for k in range(4):
            th_ = h * 0.14
            C.box(cx, cy, z, w * 0.72, w * 0.72, th_, 1, 0.785)
            C.box(cx, cy, z + th_ * 0.35, w * 0.75, w * 0.75, th_ * 0.28, 5, 0.785)
            C.box(cx, cy, z + th_, w * 1.15, w * 1.15, th_ * 0.38, 3 if k % 2 == 0 else 4, 0.785, 0.45)
            z += th_ * 1.3; w *= 0.78
        C.box(cx, cy, z, 0.05, 0.05, h * 0.12, 7)
        prof = [(r * math.cos(t) * 1.02, z0 + h * math.sin(t)) for t in (math.pi / 2 * k / 12 for k in range(12))] + [(0.001, z0 + h)]
        G.revolve(prof, 56, P, 0)
    C.finish(); G.finish(recalc=False)


def refine(folder, name):
    c = CFG[name]; S = c['tex']; random.seed(11)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f'{folder}/{name}.glb')
    bpy.context.view_layer.update()
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    hull = max(meshes, key=lambda o: len(o.data.polygons))
    mat = hull.data.materials[0]
    if name == 'hss':
        g = RING
        cut_faces(hull, lambda p: g['y'] - 2.0 < p.y < g['y'] + 1.8 and g['rin'] - 0.7 < math.hypot(p.x, p.z - g['cz']) < g['rout'] + 0.5)
    if name == 'xzd':
        cut_faces(hull, lambda p: any(math.hypot(p.x - cx, p.y - cy) < r * 1.05 and p.z > base + 0.10 for cx, cy, r, base, h in DOMES))
    def blocked(px, py):                                         # 細節幾何避開穹頂與圓環
        if name == 'xzd':
            return any(math.hypot(px - cx, py - cy) < r * 1.3 for cx, cy, r, base, h in DOMES)
        return name == 'hss' and py > RING['y'] - 3.0
    img_base = node_image(mat, 'Base Color'); img_em = node_image(mat, 'Emission Color'); img_nm = node_image(mat, 'Normal')

    # ── 所有用到同一材質的網格一起光柵化 ──
    verts, tris, uvs = [], [], []
    off = 0
    for o in meshes:
        me = o.data
        if not me.uv_layers or mat not in list(me.materials):
            continue
        slot = list(me.materials).index(mat)
        me.calc_loop_triangles()
        M = o.matrix_world
        verts.extend(tuple(M @ v.co) for v in me.vertices)
        uv = me.uv_layers[0].data
        for t in me.loop_triangles:
            if t.material_index != slot:
                continue
            tris.append([i + off for i in t.vertices]); uvs.append([tuple(uv[l].uv) for l in t.loops])
        off = len(verts)
    V = np.array(verts); T = np.array(tris); UV = np.array(uvs)
    L = float(V[:, 1].max() - V[:, 1].min())

    _, inv = np.unique(np.round(V / L * 1e5).astype(np.int64), axis=0, return_inverse=True); inv = inv.reshape(-1)
    Vu = np.zeros((inv.max() + 1, 3)); Vu[inv] = V; Fu = inv[T]
    fn = np.cross(Vu[Fu[:, 1]] - Vu[Fu[:, 0]], Vu[Fu[:, 2]] - Vu[Fu[:, 0]])
    fnn = fn / (np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12)
    VN = np.zeros_like(Vu)
    for k in range(3):
        np.add.at(VN, Fu[:, k], fn)
    VN /= np.linalg.norm(VN, axis=1, keepdims=True) + 1e-12
    bvh = BVHTree.FromPolygons([tuple(p) for p in Vu], [tuple(int(i) for i in f) for f in Fu])

    dirs = []
    for i in range(40):
        z = 1 - (i + .5) / 40; r = math.sqrt(1 - z * z); a = i * 2.39996
        dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))
    AO = np.ones(len(Vu)); reach = L * 0.07
    for i, (p, n) in enumerate(zip(Vu, VN)):
        n = Vector(n); p = Vector(p) + n * L * 0.001
        q = Vector((0, 0, 1)).rotation_difference(n); hit = 0.0
        for d in dirs:
            h = bvh.ray_cast(p, q @ d, reach)
            if h[0] is not None:
                hit += 1 - h[3] / reach
        AO[i] = 1 - min(1.0, hit / len(dirs) * 1.4)
    nb = np.zeros_like(Vu); nn_ = np.zeros(len(Vu))
    for a, b in ((0, 1), (1, 2), (2, 0)):
        for s_, d_ in ((a, b), (b, a)):
            np.add.at(nb, Fu[:, s_], Vu[Fu[:, d_]]); np.add.at(nn_, Fu[:, s_], 1)
    convex = np.clip(((Vu - nb / np.maximum(nn_, 1)[:, None]) * VN).sum(1) / L * 400, 0, 1)

    P = np.zeros((S, S, 3), np.float32); N = np.zeros((S, S, 3), np.float32)
    A_ = np.ones((S, S), np.float32); C_ = np.zeros((S, S), np.float32)
    mask = np.zeros((S, S), bool); bad = np.zeros((S, S), bool)
    for t in range(len(T)):
        uv = UV[t] * S - 0.5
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
        Lm = np.stack([l0[ins], l1[ins], l2[ins]], 1); ix, iy = xs[ins], ys[ins]; fv = Fu[t]
        p = Lm @ Vu[fv]
        inner = Lm.min(1) > 0.05
        clash = mask[iy, ix] & inner & (np.linalg.norm(np.abs(P[iy, ix]) * [1, 1, 1] - np.abs(p), axis=1) > L * 0.01)
        bad[iy[clash], ix[clash]] = True
        P[iy, ix] = p; N[iy, ix] = fnn[t]; A_[iy, ix] = Lm @ AO[fv]; C_[iy, ix] = Lm @ convex[fv]; mask[iy, ix] = True

    iy, ix = np.nonzero(mask)
    p = P[iy, ix].astype(np.float64); n = N[iy, ix].astype(np.float64); ao = A_[iy, ix]; cv = C_[iy, ix]
    K = len(ix); k_ok = (~bad[iy, ix]).astype(np.float32)
    q = p.copy(); q[:, 0] = np.abs(q[:, 0])                      # 左右對稱
    y, z = q[:, 1], q[:, 2]
    base_full = pixels(img_base, S); base = base_full[iy, ix].astype(np.float64)
    side = np.abs(n[:, 0]) > np.abs(n[:, 2])
    v = np.where(side, z, q[:, 0])
    pl = c['plate'] * L

    if c['style'] in ('panel', 'ceramic'):
        def plates(v_, u_, vw, uw, seed):
            row = np.floor(v_ / vw).astype(np.int64)
            uo = u_ / uw + hsh(row, seed) * 3.0; col = np.floor(uo).astype(np.int64)
            ev = np.minimum(v_ / vw - row, 1 - (v_ / vw - row)) * vw
            eu = np.minimum(uo - col, 1 - (uo - col)) * uw
            return np.minimum(ev, eu), hsh(row, col, seed)
        e1, id1 = plates(v, y, pl * 0.42, pl * 1.5, 1)
        e2, id2 = plates(v + pl * 0.11, y, pl * 0.21, pl * 0.55, 2)
        sub = id1 > 0.70
        edge = np.where(sub, np.minimum(e1, e2), e1)
        hatch = ((id2 > 0.94) & (e2 > pl * 0.035)).astype(np.float32)
    else:                                                        # 生物甲殼：3D Voronoi 的鱗片
        g = q / (pl * 0.55); gi = np.floor(g).astype(np.int64)
        d1 = np.full(K, 9.0); d2 = np.full(K, 9.0); id1 = np.zeros(K, np.float32)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    cx_, cy_, cz_ = gi[:, 0] + dx, gi[:, 1] + dy, gi[:, 2] + dz
                    jit = np.stack([hsh(cx_, cy_, cz_), hsh(cy_, cz_, cx_ + 7), hsh(cz_, cx_, cy_ + 13)], 1)
                    d = np.linalg.norm(g - (np.stack([cx_, cy_, cz_], 1) + jit), axis=1)
                    near = d < d1
                    d2 = np.where(near, d1, np.minimum(d2, d)); id1 = np.where(near, hsh(cx_, cz_, cy_ + 3), id1); d1 = np.where(near, d, d1)
        edge = (d2 - d1) * pl * 0.28
        hatch = np.zeros(K, np.float32)
    gw = L * 0.0007 if S >= 2048 else L * 0.0022
    if c['style'] == 'ceramic':
        gw *= 0.6                                              # 細而俐落的分線
    groove = (1 - smooth(gw * 0.6, gw * 1.7, edge)) * k_ok
    bevel = smooth(gw, gw * 6, edge)
    grime = vnoise(q, 55 / L) * 0.6 + vnoise(q, 210 / L) * 0.4
    streak = vnoise(q * np.array([200 / L, 16 / L, 200 / L]), 1.0)
    tone = 1 + (id1 - 0.5) * 0.30 * k_ok
    col = base * tone[:, None] * (0.90 + 0.20 * grime[:, None]) * (0.95 + 0.10 * streak[:, None])
    wear = (cv * smooth(0.35, 0.75, vnoise(q, 320 / L)) * c['wear'] * k_ok)[:, None]
    col = col * (1 - wear * 0.6) + np.array([0.70, 0.73, 0.80]) * wear * 0.6
    col *= (1 - c['groove'] * groove)[:, None]
    col *= (1 - 0.16 * hatch * k_ok)[:, None]
    aoe = 1 - (1 - ao) * k_ok
    col *= (0.58 + 0.42 * aoe)[:, None]
    col *= c['alb']

    ceramic = c['style'] == 'ceramic'
    if ceramic:
        lum0 = base @ [0.3, 0.55, 0.15]
        white = smooth(0.46, 0.58, lum0)
        w3 = white[:, None]
        col = np.array([0.105, 0.125, 0.170]) * (1 - w3) + np.array([0.68, 0.70, 0.75]) * w3
        col = col * (1 + (id1 - 0.5) * 0.08 * k_ok)[:, None] * (0.975 + 0.05 * grime)[:, None]
        col *= (1 - (0.30 + 0.12 * w3[:, 0]) * groove)[:, None]
        col *= (0.70 + 0.30 * aoe)[:, None]
        gold = np.array([0.86, 0.62, 0.20])
        inset = ((id2 > 0.972) & (e2 > pl * 0.02)).astype(np.float32) * k_ok      # 零星金色嵌板
        sidef = np.abs(n[:, 0]) > 0.55
        tri = np.zeros(K, np.float32)
        for zc, y0, y1, hh in ((3.4, -14.0, 14.0, 0.34), (-1.2, -27.0, -6.0, 0.36), (8.2, 2.0, 18.0, 0.26)):   # 側樑上的三角桁架嵌條
            t = (z - zc + hh) / (2 * hh)
            u = np.abs(((y / (hh * 2.6)) % 1.0) - 0.5) * 2
            m = sidef & (t > 0.08) & (t < 0.92) & (y > y0) & (y < y1) & (u * 1.25 < 1 - t)
            tri = np.maximum(tri, m.astype(np.float32) * k_ok)
        g3 = np.maximum(tri, inset * 0.9)[:, None]
        col = col * (1 - g3) + gold * g3 * (0.75 + 0.25 * aoe)[:, None]

    emis_full = pixels(img_em, S) if img_em else None
    emis = emis_full[iy, ix].astype(np.float64) if img_em else np.zeros((K, 3))
    if img_em:
        f = mat.node_tree.nodes.get('Principled BSDF').inputs['Emission Strength'].default_value
        emis *= min(1.0, f) if f > 0 else 1.0
    if c['win'] > 0:                                             # 舷窗：側面成排小燈
        cw = L * 0.0062; rh = L * 0.024; wh = L * 0.0014
        cell = np.floor(y / cw).astype(np.int64); row = np.floor(z / rh).astype(np.int64)
        zc = (row + 0.5) * rh
        lit = (hsh(cell, row, 9) > 0.5) & (hsh(cell // 7, row, 11) > 1 - c['win'] * 0.55)
        w_ = lit & (np.abs(z - zc) < wh) & (np.abs(y / cw - cell - 0.5) < 0.24) & (np.abs(n[:, 0]) > 0.7) & (k_ok > 0)
        warm = np.array([1.0, 0.74, 0.36]); cool = np.array([0.55, 0.85, 1.0])
        wc = np.where((hsh(row, cell // 7, 15) > 0.75)[:, None], cool, warm)
        emis[w_] = wc[w_] * (0.5 + 0.5 * hsh(cell[w_], row[w_], 13))[:, None]
        col[w_] = wc[w_] * 0.3
    if ceramic:
        emis[white > 0.5] *= 0.15
        emis = np.maximum(emis, np.array([0.85, 0.58, 0.16]) * (tri * (1 - white) * 0.55)[:, None])
    if c['style'] == 'organic':                                  # 軍團母艦：鱗片縫裡的紫色脈光
        vein = (1 - smooth(gw, gw * 2.6, edge)) * smooth(0.66, 0.82, vnoise(q, 16 / L)) * k_ok
        emis = np.maximum(emis, np.array([0.62, 0.20, 1.0]) * vein[:, None] * 0.65)
    lum = col @ [0.3, 0.55, 0.15]
    metal = 0.30 + 0.18 * id1 + 0.3 * wear[:, 0]
    rough = 0.50 + 0.16 * (grime - 0.5) + 0.2 * groove - 0.14 * smooth(0.4, 0.8, lum)
    height = (bevel * 0.6 - groove * 0.5 + hatch * 0.35) * k_ok
    if ceramic:
        metal = 0.10 + 0.38 * (1 - white)
        rough = 0.36 + 0.08 * (1 - white) + 0.18 * groove
        height = height * 0.55

    def img(vals, fill):
        a = np.array(fill, np.float32) if isinstance(fill, np.ndarray) and fill.ndim == 3 else np.zeros((S, S, vals.shape[1]), np.float32) + np.array(fill, np.float32)
        a = a.copy(); a[iy, ix] = vals; m = mask.copy()
        for _ in range(6):
            for axis, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
                new = np.roll(m, sh, axis) & ~m
                a[new] = np.roll(a, sh, axis)[new]; m |= new
        return a

    hgt = img(height[:, None], [0])[..., 0]
    hgt = (hgt * 2 + np.roll(hgt, 1, 0) + np.roll(hgt, -1, 0) + np.roll(hgt, 1, 1) + np.roll(hgt, -1, 1)) / 6
    du = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 0.5; dv = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 0.5
    nx, ny = -du * 1.4, -dv * 1.4
    nz = np.ones_like(du)
    if img_nm:                                                   # 疊上原本的法線貼圖
        o_ = pixels(img_nm, S) * 2 - 1
        k_o = 0.3 if c['style'] == 'ceramic' else 1.0           # 陶瓷裝甲要平整俐落
        nx = nx + o_[..., 0] * k_o; ny = ny + o_[..., 1] * k_o; nz = np.maximum(o_[..., 2], 0.2)
    nm = np.dstack([nx, ny, nz]); nm /= np.linalg.norm(nm, axis=2, keepdims=True) + 1e-9
    nm = nm * 0.5 + 0.5

    B = img(np.clip(col, 0, 1), base_full)
    has_em = img_em is not None or c['win'] > 0 or c['style'] == 'organic'
    E = img(np.clip(emis, 0, 1), emis_full if emis_full is not None else [0, 0, 0]) if has_em else None
    ORM = img(np.stack([aoe, np.clip(rough, 0.22, 0.95), np.clip(metal, 0, 1)], 1), [1, 0.55, 0.35])

    tmp = []

    def bim(tag, arr, noncolor=False, size=None):
        im = Image.fromarray((np.clip(arr, 0, 1)[::-1] * 255 + 0.5).astype(np.uint8))
        if size and size < im.width:
            im = im.resize((size, size), Image.LANCZOS)
        path = f'{folder}/{name}_v3.{tag}.' + ('png' if tag.startswith('pal') else 'jpg')
        im.save(path, **({} if path.endswith('png') else {'quality': 86})); tmp.append(path)
        b = bpy.data.images.load(path)
        if noncolor:
            b.colorspace_settings.name = 'Non-Color'
        b.pack()
        return b

    half = min(S, 1024)
    tb = bim('base', B); te = bim('emis', E, size=half) if has_em else None
    torm = bim('orm', ORM, True, 512 if S < 2048 else 1024); tn = bim('normal', nm, True, None if S < 2048 else 1536)

    def fill_material(m, b, e, orm=None, normal=None, interp='Linear'):
        nt = m.node_tree; nt.nodes.clear()
        out = nt.nodes.new('ShaderNodeOutputMaterial'); bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])

        def tn_(im):
            t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; t.interpolation = interp
            return t
        nt.links.new(tn_(b).outputs['Color'], bsdf.inputs['Base Color'])
        if e:
            nt.links.new(tn_(e).outputs['Color'], bsdf.inputs['Emission Color']); bsdf.inputs['Emission Strength'].default_value = 1.0
        if orm:
            sep = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(tn_(orm).outputs['Color'], sep.inputs['Color'])
            nt.links.new(sep.outputs['Green'], bsdf.inputs['Roughness']); nt.links.new(sep.outputs['Blue'], bsdf.inputs['Metallic'])
        if normal:
            nn2 = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn_(normal).outputs['Color'], nn2.inputs['Color'])
            nt.links.new(nn2.outputs['Normal'], bsdf.inputs['Normal'])
        return bsdf

    fill_material(mat, tb, te, torm, tn)
    if ceramic:
        bm = bmesh.new(); bm.from_mesh(hull.data)
        for f in bm.faces:
            f.smooth = True
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(34):
                e.smooth = False
        bm.to_mesh(hull.data); bm.free()
        if 'custom_normal' in hull.data.attributes:
            hull.data.attributes.remove(hull.data.attributes['custom_normal'])

    # ── 細節幾何 ──
    if c['greeb'] or c['turret'] or c['mast']:
        cols = [tuple(np.clip(np.median(col[::17], axis=0) * k, 0, 1)) for k in (0.55, 1.15)]
        cols = [cols[0], cols[1], (0.50, 0.07, 0.06), (0.78, 0.60, 0.28), (0.05, 0.2, 0.26), (0.3, 0.2, 0.1), (0.05, 0.06, 0.08)]
        emi = [(0, 0, 0)] * 4 + [(0.3, 0.85, 1.0), (1.0, 0.7, 0.32), (0, 0, 0)]
        SW = {'gun': 0, 'plate': 1, 'red': 2, 'gold': 3, 'cyan': 4, 'warm': 5, 'dark': 6, 'beacon': 7}
        pal = np.zeros((8, 64, 3)); pale = np.zeros((8, 64, 3))
        for i, (a, b) in enumerate(zip(cols, emi)):
            pal[:, i * 8:(i + 1) * 8] = a; pale[:, i * 8:(i + 1) * 8] = b
        if ceramic:
            cols[0], cols[1] = (0.11, 0.13, 0.18), (0.66, 0.68, 0.73)
            for i, a in enumerate(cols[:2]):
                pal[:, i * 8:(i + 1) * 8] = a
        pal[:, 56:] = (0.35, 0.03, 0.02); pale[:, 56:] = (1.0, 0.10, 0.06)
        dm = bpy.data.materials.new('v3_detail'); dm.use_nodes = True
        bsdf = fill_material(dm, bim('pal', pal), bim('pale', pale), interp='Closest')
        bsdf.inputs['Metallic'].default_value = 0.5; bsdf.inputs['Roughness'].default_value = 0.45

        D = bmesh.new(); uvl = D.loops.layers.uv.new('UVMap')

        def face(vs, k):
            try:
                f = D.faces.new(vs)
            except ValueError:
                return
            for lp in f.loops:
                lp[uvl].uv = ((SW[k] * 8 + 4) / 64, 0.5)

        def frame(nrm):
            n_ = Vector(nrm).normalized(); f = Vector((0, -1, 0)); f = f - n_ * f.dot(n_)
            if f.length < 1e-3:
                f = Vector((1, 0, 0))
            f.normalize()
            return f.cross(n_).normalized(), f, n_

        def box(ctr, size, k, ax=None, taper=1.0):
            r, f, u = ax or frame((0, 0, 1)); ctr = Vector(ctr); hx, hy, hz = size[0] / 2, size[1] / 2, size[2]
            vs = []
            for dz, s_ in ((0, 1.0), (hz, taper)):
                for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    vs.append(D.verts.new(ctr + r * sx * hx * s_ + f * sy * hy * s_ + u * dz))
            for qd in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
                face([vs[i] for i in qd], k)

        def tube(a, b, r0, r1, k, seg=8, cap=True):
            a, b = Vector(a), Vector(b); d = (b - a).normalized(); s_ = d.orthogonal().normalized(); t_ = d.cross(s_)
            ra = [D.verts.new(a + (s_ * math.cos(i / seg * 6.2832) + t_ * math.sin(i / seg * 6.2832)) * r0) for i in range(seg)]
            rb = [D.verts.new(b + (s_ * math.cos(i / seg * 6.2832) + t_ * math.sin(i / seg * 6.2832)) * r1) for i in range(seg)]
            for i in range(seg):
                j = (i + 1) % seg
                face([ra[i], ra[j], rb[j], rb[i]], k)
            if cap:
                face(rb, k); face(ra[::-1], k)

        U = L / 22.0                                             # 與巡洋艦同一套尺寸比例
        ymin, ymax = V[:, 1].min() + U * 1.6, V[:, 1].max() - U * 1.6
        top = V[:, 2].max() + L

        def surf(px, py):
            return bvh.ray_cast(Vector((px, py, top)), Vector((0, 0, -1)), L * 3)

        # 砲塔：朝上、夠平、上方淨空的位置，左右成對
        cands = []
        for py in np.arange(ymin, ymax, U * 0.5):
            for px in np.arange(0, V[:, 0].max(), U * 0.35):
                h = surf(px, py)
                if h[0] is None or h[1].z < 0.9 or blocked(px, py):
                    continue
                zs = [surf(px + dx, py + dy)[0] for dx, dy in ((U * .5, 0), (-U * .5, 0), (0, U * .5), (0, -U * .5))]
                if any(q_ is None or abs(q_.z - h[0].z) > U * 0.3 for q_ in zs):
                    continue
                cands.append((h[0].z, float(px), float(py)))
        cands.sort(reverse=True)
        chosen = []
        for zz, px, py in cands:
            if len(chosen) >= c['turret']:
                break
            if all(math.hypot(px - a, py - b) > U * 2.4 for _, a, b in chosen):
                chosen.append((zz, px, py))
        for zz, px, py in chosen:
            sides = [0.0] if px < U * 0.4 else [-1.0, 1.0]
            for sg in sides:
                x_ = sg * px; h = surf(x_, py)
                if h[0] is None:
                    continue
                s_ = U * 1.05; z0 = h[0].z - 0.05 * s_
                tube((x_, py, z0), (x_, py, z0 + .13 * s_), .34 * s_, .30 * s_, 'dark', 10)
                box((x_, py + .02 * s_, z0 + .13 * s_), (.46 * s_, .52 * s_, .19 * s_), 'plate', taper=0.72)
                for bx_ in (-.09, .09):
                    tube((x_ + bx_ * s_, py - .2 * s_, z0 + .23 * s_), (x_ + bx_ * s_, py - .8 * s_, z0 + .24 * s_), .035 * s_, .028 * s_, 'gun', 6)
        # 凸件
        placed = []; order = list(range(len(Fu))); random.shuffle(order)
        area = np.linalg.norm(fn, axis=1) / 2
        for t in order:
            if len(placed) >= c['greeb']:
                break
            nn3 = fnn[t]
            if abs(nn3[2]) < 0.75 or area[t] < 0.006 * U * U:
                continue
            ctr = Vector(Vu[Fu[t]].mean(0))
            if blocked(ctr.x, ctr.y) or ctr.y < ymin or ctr.y > ymax or any((ctr - q_).length < 0.36 * U for q_ in placed):
                continue
            nv = Vector(nn3)
            if bvh.ray_cast(ctr + nv * 0.03 * U, nv, 0.5 * U)[0] is not None:
                continue
            placed.append(ctr); ax = frame(nn3); k = random.random(); bp = ctr - nv * .02 * U
            if k < 0.55:
                box(bp, (random.uniform(.08, .2) * U, random.uniform(.16, .42) * U, random.uniform(.045, .08) * U), 'plate' if k < .35 else 'gun', ax, 0.8)
            elif k < 0.75:
                for i in range(3):
                    box(bp + ax[0] * (i - 1) * .055 * U, (.026 * U, random.uniform(.14, .28) * U, .05 * U), 'dark', ax)
            elif k < 0.88:
                tube(bp, bp + nv * .07 * U, .06 * U, .045 * U, 'gun', 8)
                tube(bp + nv * .07 * U, bp + nv * .085 * U, .025 * U, .025 * U, ('beacon' if ceramic else 'warm') if k < .82 else ('warm' if ceramic else 'cyan'), 6)
            else:
                tube(bp - ax[1] * .22 * U + nv * .05 * U, bp + ax[1] * .22 * U + nv * .05 * U, .022 * U, .022 * U, 'gun', 6)
        # 天線
        got = 0
        for t in order:
            if got >= c['mast']:
                break
            ctr = Vector(Vu[Fu[t]].mean(0))
            if fnn[t][2] < 0.85 or blocked(ctr.x, ctr.y) or ctr.y < ymin or ctr.y > ymax - U or bvh.ray_cast(ctr + Vector((0, 0, .03 * U)), Vector((0, 0, 1)), L)[0] is not None:
                continue
            got += 1; ln = random.uniform(.5, 1.0) * U * (2.2 if ceramic else 1.0)
            b0 = ctr - Vector((0, 0, .05 * U)); tp_ = b0 + Vector((0, ln * .3, ln))
            tube(b0, tp_, .028 * U, .008 * U, 'gun', 6); box(b0.lerp(tp_, .62), (.2 * U, .03 * U, .022 * U), 'gun')
            tube(tp_, tp_ + Vector((0, 0, .045 * U)), .018 * U, .018 * U, 'beacon' if ceramic else 'cyan', 6)

        bmesh.ops.recalc_face_normals(D, faces=D.faces)
        dme = bpy.data.meshes.new('V3_Detail'); D.to_mesh(dme); D.free(); dme.materials.append(dm)
        det = bpy.data.objects.new('V3_Detail', dme); bpy.context.scene.collection.objects.link(det)
        dv_ = np.array([tuple(v_.co) for v_ in dme.vertices])
        assert dv_[:, 1].min() >= V[:, 1].min() and dv_[:, 1].max() <= V[:, 1].max(), 'detail changes ship length'
        print(name, 'detail tris', sum(len(pp.vertices) - 2 for pp in dme.polygons), 'turrets', len(chosen))

    if name == 'hss':
        build_ring()
        e = bpy.data.objects.new('HP_GUIDE_1', None); bpy.context.scene.collection.objects.link(e); e.location = (0.0, -35.5, -1.35)   # 艦首導引光束起點（遊戲端畫光束）
    if name == 'xzd':
        build_domes()

    bpy.ops.object.select_all(action='DESELECT')
    for o in bpy.context.scene.objects:
        o.select_set(o.type in ('MESH', 'EMPTY'))
    dst = f'{folder}/{name}_v3.glb'
    bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_materials='EXPORT', export_cameras=False, export_lights=False, export_animations=False, export_image_format='AUTO')
    for path in tmp:
        os.remove(path)
    print(name, 'exported', os.path.getsize(dst) // 1024, 'KB  clash', round(float(bad.sum()) / max(mask.sum(), 1), 3))


folder = os.path.abspath(sys.argv[1])
for nm_ in sys.argv[2:]:
    refine(folder, nm_)
