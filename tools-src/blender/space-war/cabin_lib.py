"""近身場景（座艙、手套、機庫）共用的硬表面建模函式庫。

座標一律用「機身座標」：+X 左、+Y 上、+Z 前（公尺）；匯出時才換成 Blender 座標 (x, -z, y)。
每個圖元加進 (節點, 材質) 群組；最後每組輸出一個網格，頂點色存：R＝環境遮蔽、G＝磨損邊、B＝每件隨機值。
遊戲端的材質（v3/engine/cabin-mat.js）依材質名稱與頂點色即時計算漆面、刮痕、布紋，所以模型不用貼圖。
"""
import math, random
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree

R = random.Random(11)
def rot(rx=0, ry=0, rz=0):
    return Euler((math.radians(rx), math.radians(ry), math.radians(rz)), 'YXZ').to_matrix()

class Kit:
    def __init__(self, sub=0.09):
        self.g = {}; self.nodes = {'Root': (None, Vector((0, 0, 0)))}; self.node = 'Root'; self.sub = sub
        self.X = Matrix.Identity(4); self.stack = []; self.mirror = False; self.lit = False
    # ── 節點與座標框 ──
    def part(self, name, pivot=(0, 0, 0), parent='Root'):
        self.nodes[name] = (parent, Vector(pivot)); self.node = name; return self
    def use(self, name): self.node = name; return self
    def push(self, loc=(0, 0, 0), r=None):
        self.stack.append(self.X.copy()); self.X = self.X @ Matrix.Translation(Vector(loc)) @ (r.to_4x4() if r else Matrix.Identity(4))
    def pop(self): self.X = self.stack.pop()
    # ── 收集 ──
    def _add(self, bm, mat, uv=None, bevel_faces=None):
        key = (self.node, mat); G = self.g.setdefault(key, dict(v=[], f=[], w=[], r=[], uv=[]))
        base = len(G['v']); rv = R.random(); bm.verts.ensure_lookup_table(); bm.verts.index_update()
        for v in bm.verts:
            p = self.X @ v.co
            if self.mirror: p = Vector((-p.x, p.y, p.z))
            G['v'].append(p)
        for f in bm.faces:
            idx = [base + v.index for v in f.verts]; uvs = [uv(v.co) if uv else (0, 0) for v in f.verts]
            if self.mirror: idx.reverse(); uvs.reverse()
            G['f'].append(idx); G['w'].append(1.0 if bevel_faces and f in bevel_faces else 0.0); G['r'].append(rv); G['uv'].append(uvs)
        bm.free()
    def _finish(self, bm, mat, bevel, seg=1, ang=25, sub=None, uv=None):
        bf = set()
        if bevel > 0:
            es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(ang)]
            if es: bf = set(bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=seg, affect='EDGES', profile=0.6, clamp_overlap=True)['faces'])
        s = self.sub if sub is None else sub
        if s:
            for _ in range(5):
                es = [e for e in bm.edges if e.calc_length() > s * 1.5 and not any(f in bf and min(x.calc_length() for x in f.edges) < 1e-4 for f in e.link_faces)]
                if not es: break
                before = {f: f in bf for f in bm.faces}
                bm.faces.ensure_lookup_table(); lay = bm.faces.layers.int.get('bv') or bm.faces.layers.int.new('bv')
                for f in bm.faces: f[lay] = 1 if f in bf else 0
                bmesh.ops.subdivide_edges(bm, edges=es, cuts=1, use_grid_fill=True); bf = {f for f in bm.faces if f[lay] == 1}
        self._add(bm, mat, uv, bf)
    # ── 圖元 ──
    def box(self, c, s, mat, bevel=0.004, r=None, taper=(1, 1), shear=(0, 0), seg=1, sub=None):
        """taper：頂面(+Y)的 x、z 縮放；shear：頂面的 x、z 位移"""
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            if v.co.y > 0: v.co.x = v.co.x * taper[0] + shear[0] / s[0]; v.co.z = v.co.z * taper[1] + shear[1] / s[2]
            v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
        m = Matrix.Translation(Vector(c)) @ (r.to_4x4() if r else Matrix.Identity(4)); bm.transform(m)
        self._finish(bm, mat, min(bevel, min(s) * 0.42), seg, sub=sub)
    def prism(self, pts, depth, mat, c=(0, 0, 0), r=None, bevel=0.003, seg=1, sub=None):
        """XY 平面的多邊形（逆時針）沿 Z 擠出 depth（置中）"""
        bm = bmesh.new(); a = [bm.verts.new((x, y, -depth / 2)) for x, y in pts]; b = [bm.verts.new((x, y, depth / 2)) for x, y in pts]; n = len(pts)
        bm.faces.new(a[::-1]); bm.faces.new(b)
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.transform(Matrix.Translation(Vector(c)) @ (r.to_4x4() if r else Matrix.Identity(4))); self._finish(bm, mat, bevel, seg, sub=sub if sub is not None else 0)
    def cyl(self, p0, p1, r0, mat, r1=None, n=12, bevel=0.0, cap=True):
        p0, p1 = Vector(p0), Vector(p1); d = p1 - p0; L = d.length; r1 = r0 if r1 is None else r1
        bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=cap, segments=n, radius1=r0, radius2=r1, depth=L)
        q = Vector((0, 0, 1)).rotation_difference(d.normalized()); bm.transform(Matrix.Translation((p0 + p1) / 2) @ q.to_matrix().to_4x4())
        bf = 0; self._finish(bm, mat, bevel, 1, ang=50, sub=0)
    def lathe(self, prof, mat, c=(0, 0, 0), axis=(0, 1, 0), n=16):
        """prof：[(半徑, 高度)…] 沿 axis 旋轉"""
        bm = bmesh.new(); rings = []
        for rad, h in prof: rings.append([bm.verts.new((math.cos(i / n * math.tau) * rad, math.sin(i / n * math.tau) * rad, h)) for i in range(n)] if rad > 1e-5 else [bm.verts.new((0, 0, h))])
        for A, B in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n; q = [A[i % len(A)], A[j % len(A)], B[j % len(B)], B[i % len(B)]]; q2 = []
                for v in q:
                    if v not in q2: q2.append(v)
                if len(q2) > 2: bm.faces.new(q2)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); q = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized()); bm.transform(Matrix.Translation(Vector(c)) @ q.to_matrix().to_4x4()); self._add(bm, mat)
    def tube(self, pts, rad, mat, n=8, smooth=3, closed=False, flat=1.0):
        P = [Vector(p) for p in pts]
        if smooth and len(P) > 2:   # Catmull-Rom
            Q = []; m = len(P)
            for i in range(m if closed else m - 1):
                a, b, c, d = (P[(i - 1) % m], P[i], P[(i + 1) % m], P[(i + 2) % m]) if closed else (P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, m - 1)])
                for k in range(smooth): t = k / smooth; Q.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3))
            if not closed: Q.append(P[-1])
            P = Q
        bm = bmesh.new(); rings = []; up = Vector((0, 1, 0)); m = len(P)
        for i, p in enumerate(P):
            t = (P[(i + 1) % m] - P[i - 1]) if closed else (P[min(i + 1, m - 1)] - P[max(i - 1, 0)]); t.normalize(); u = up - t * up.dot(t)
            if u.length < 0.1: u = Vector((1, 0, 0)) - t * t.x
            u.normalize(); w = t.cross(u); up = u
            rings.append([bm.verts.new(p + u * math.cos(k / n * math.tau) * rad * flat + w * math.sin(k / n * math.tau) * rad) for k in range(n)])
        for i in range(m if closed else m - 1):
            A, B = rings[i], rings[(i + 1) % m]
            for k in range(n): bm.faces.new((A[k], A[(k + 1) % n], B[(k + 1) % n], B[k]))
        if not closed: bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); self._add(bm, mat)
    def quad(self, c, w, h, mat, r=None, uv=(0, 0, 1, 1), nx=1, ny=1):
        """面向 -Z（朝駕駛員）的平面；uv＝(u0,v0,u1,v1)，v 往上"""
        bm = bmesh.new(); vs = [[bm.verts.new(((0.5 - i / nx) * w, (j / ny - 0.5) * h, 0)) for i in range(nx + 1)] for j in range(ny + 1)]; loc = {}
        for j in range(ny):
            for i in range(nx): bm.faces.new((vs[j][i], vs[j][i + 1], vs[j + 1][i + 1], vs[j + 1][i]))
        # 從 -Z 側看過去：機身 +X 在畫面左邊
        for f in bm.faces:
            f.normal_update()
            if f.normal.z > 0: f.normal_flip()
        M4 = Matrix.Translation(Vector(c)) @ (r.to_4x4() if r else Matrix.Identity(4)); inv = M4.inverted(); bm.transform(M4)
        def uvf(p): q = inv @ p; return (uv[0] + (uv[2] - uv[0]) * (0.5 - q.x / w), uv[1] + (uv[3] - uv[1]) * (q.y / h + 0.5))
        self._add(bm, mat, uvf)
    def bolt(self, c, nrm=(0, 1, 0), rad=0.004, mat='c_metal'):
        self.lathe([(rad * 1.25, 0), (rad * 1.25, rad * 0.3), (rad * 0.8, rad * 0.75), (0, rad * 0.75)], mat, c, nrm, 6)
    # ── 輸出 ──
    def bake_ao(self, dist=0.35, rays=28, strength=1.25, skip=('c_glass', 'c_decal'), repeat=(), lamps=None):
        """repeat：環境遮蔽時另外加入的平移複本（模組化走道的鄰居）；lamps：[(位置, 強度)…]，烘成頂點色 A（含陰影）"""
        V, F = [], []
        for (n, m), G in self.g.items():
            if m in skip: continue
            b = len(V); V += [tuple(p) for p in G['v']]; F += [[b + i for i in f] for f in G['f']]
        if repeat:
            V0, F0 = list(V), list(F)
            for off in repeat: b = len(V); V += [(v[0] + off[0], v[1] + off[1], v[2] + off[2]) for v in V0]; F += [[b + i for i in f] for f in F0]
        bvh = BVHTree.FromPolygons(V, F); dirs = []
        for i in range(rays):
            z = 1 - (i + .5) / rays; rr = math.sqrt(1 - z * z); a = i * 2.39996; dirs.append(Vector((rr * math.cos(a), rr * math.sin(a), z)))
        for G in self.g.values():
            G['ao'] = []; G['lt'] = []; G['tn'] = []; cache = {}
            for f in G['f']:
                p = [G['v'][i] for i in f]; nr = Vector((0, 0, 0))
                for i in range(len(p)): a, b = p[i], p[(i + 1) % len(p)]; nr += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
                if nr.length < 1e-14: G['ao'].append([1.0] * len(f)); G['lt'].append([0.0] * len(f)); G['tn'].append([.5] * len(f)); continue
                nr.normalize(); q = Vector((0, 0, 1)).rotation_difference(nr); cen = sum(p, Vector()) / len(p); out = []; lo = []; to = []
                for i, v in zip(f, p):
                    k = (i, round(nr.x, 1), round(nr.y, 1), round(nr.z, 1))
                    if k not in cache:
                        o = v.lerp(cen, 0.12) + nr * dist * 0.012; h = 0.0
                        for d in dirs:
                            t = bvh.ray_cast(o, q @ d, dist)
                            if t[0] is not None: h += 1 - t[3] / dist
                        L = 0.0; TT = 0.0   # 燈可帶第三個值：色調 0 琥珀、.5 冷白、1 青藍
                        for lp, li, *tn in lamps or ():
                            dv = lp - o; r2 = dv.length_squared; dn = dv.normalized(); c = nr.dot(dn)
                            if c <= 0.01 or li * c / r2 < 0.004: continue
                            t = bvh.ray_cast(o, dn, math.sqrt(r2) - .35)
                            if t[0] is None: L += li * c / r2; TT += (tn[0] if tn else .5) * li * c / r2
                        cache[k] = (max(0.0, 1 - h / rays * strength), min(1.0, math.sqrt(L / 4)), TT / L if L > 1e-6 else .5)
                    out.append(cache[k][0]); lo.append(cache[k][1]); to.append(cache[k][2])
                G['ao'].append(out); G['lt'].append(lo); G['tn'].append(to)
    def build(self, colors, smooth_deg=38):
        """建立 Blender 物件。colors：{材質名: (r,g,b)}（只供檢視；遊戲端依名稱給材質）"""
        E = {}; C = lambda p: Vector((p.x, -p.z, p.y))
        for name, (parent, piv) in self.nodes.items():
            e = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(e); E[name] = (e, piv)
            pp = E[parent][1] if parent else Vector(); e.location = C(piv - pp)
            if parent: e.parent = E[parent][0]
        mats = {}; tris = 0
        for (node, mat), G in self.g.items():
            if mat not in mats:
                m = mats[mat] = bpy.data.materials.new(mat); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*colors.get(mat, (0.5, 0.5, 0.5)), 1)
            e, piv = E[node]; me = bpy.data.meshes.new(node + '_' + mat); me.from_pydata([C(p - piv) for p in G['v']], [], G['f']); me.materials.append(mats[mat])
            col = me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER'); uvl = me.uv_layers.new(name='UVMap'); li = 0
            for pi, poly in enumerate(me.polygons):
                for k, l in enumerate(poly.loop_indices): col.data[l].color = (G['ao'][pi][k] if 'ao' in G else 1, G['w'][pi], G['tn'][pi][k] if getattr(self, 'tinted', False) and 'tn' in G else G['r'][pi], G['lt'][pi][k] if self.lit else 1); uvl.data[l].uv = G['uv'][pi][k]
            me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(smooth_deg)); o = bpy.data.objects.new(node + '_' + mat, me); bpy.context.scene.collection.objects.link(o); o.parent = e
            me.calc_loop_triangles(); tris += len(me.loop_triangles)
        self.E = E; return tris
def reset(): bpy.ops.wm.read_factory_settings(use_empty=True)
def export(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False, export_apply=False, export_materials='EXPORT', export_skins=True, export_texcoords=True, export_normals=True)
