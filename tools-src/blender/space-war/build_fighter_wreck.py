"""玩家戰機的散架零件（build 88）。python build_fighter_wreck.py <fighter.glb> <ipc_fighter.glb> <輸出夾> [預覽圖前綴]

直接切遊戲用的戰機模型（外表、貼圖座標、法線都不變），沿不規則斷面分成數塊；斷口補上蒙皮厚度、隔艙板、縱樑與扯斷的管線。
每塊一個節點（原點＝該塊中心，單位公尺、機身座標 +X 左 +Y 上 +Z 前，機長 14）。材質：skin（執行時換成戰機本身的材質）、inner（頂點色 R＝熱度，用撕裂金屬材質）。
哪幾塊先連在一起、什麼時候斷，由遊戲端的散架方案決定（網頁 legacy/sw-wreck.js、Godot scripts/fighter_wreck.gd）。"""
import sys, math, random
import numpy as np, bpy
from mathutils import Vector
LEN = 14.0; R = random.Random(8)
tri = lambda x: np.abs(2 * (x - np.floor(x)) - 1) - .5
def jag(P, s, a=.16):   # 三角波疊加：有稜角的鋸齒，不是平滑波浪
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    return a * (1.5 * tri(x * .55 + y * .73 + z * .31 + s) + .9 * tri(x * 1.7 - y * 1.31 + z * .9 + s * 2.1) + .5 * tri(x * 3.9 + y * 3.1 - z * 2.7 + s * 3.7))
class Soup:   # 三角形：位置、法線、貼圖座標（N,3,8）；cuts＝斷口線段 [(a,b,往外的方向)]
    def __init__(s, T, cuts=()): s.T = T; s.cuts = list(cuts)
def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path); out = []
    for o in [o for o in bpy.data.objects if o.type == 'MESH']:
        me = o.data; me.calc_loop_triangles(); uv = me.uv_layers.active.data; M = o.matrix_world; N3 = M.to_3x3().inverted().transposed(); cn = me.corner_normals
        for t in me.loop_triangles: out.append([[*(lambda p, n: (p.x, p.z, -p.y, n.x, n.z, -n.y))(M @ me.vertices[me.loops[l].vertex_index].co, (N3 @ Vector(cn[l].vector)).normalized()), *uv[l].uv] for l in t.loops])
    T = np.array(out, float); z = T[..., 2]; k = LEN / (z.max() - z.min()); T[..., :3] *= k; return Soup(T)
def refine(T, f, near=.36, size=.30):   # 斷面附近加密：由邊自己決定切不切，相鄰三角形結果一致，不會裂縫
    for _ in range(7):
        A, B = T, np.roll(T, -1, 1); L = np.linalg.norm(A[..., :3] - B[..., :3], axis=2); mid = (A + B) / 2; fa, fb = f(A[..., :3]), f(B[..., :3]); mk = (L > size) & ((np.minimum(np.abs(fa), np.abs(fb)) < near) | (fa * fb < 0)); n = mk.sum(1)
        if not n.any(): break
        out = [T[n == 0]]
        for r in range(3):   # 切一邊
            q = (n == 1) & mk[:, r]
            if q.any(): t, m = T[q], mid[q][:, r]; a, b, c = t[:, r], t[:, (r + 1) % 3], t[:, (r + 2) % 3]; out += [np.stack([a, m, c], 1), np.stack([m, b, c], 1)]
            q = (n == 2) & ~mk[:, r]   # 切兩邊：r 邊不切
            if q.any(): t = T[q]; a, b, c = t[:, r], t[:, (r + 1) % 3], t[:, (r + 2) % 3]; m1, m2 = mid[q][:, (r + 1) % 3], mid[q][:, (r + 2) % 3]; out += [np.stack([a, b, m1], 1), np.stack([a, m1, m2], 1), np.stack([m2, m1, c], 1)]
        q = n == 3
        if q.any(): t, m = T[q], mid[q]; out += [np.stack([t[:, 0], m[:, 0], m[:, 2]], 1), np.stack([m[:, 0], t[:, 1], m[:, 1]], 1), np.stack([m[:, 2], m[:, 1], t[:, 2]], 1), m]
        T = np.concatenate(out)
    return T
def split(S, f, d):
    """f>0 一邊、f<0 一邊；d＝f 增加的方向。回傳 (正, 負)"""
    T = refine(S.T, f); F = f(T[..., :3]); F[np.abs(F) < 1e-6] = 1e-6; s = (F > 0).sum(1); P, N, cut = [T[s == 3]], [T[s == 0]], []
    for want in (1, 2):
        for r in range(3):
            q = (s == want) & ((F[:, r] > 0) == (want == 1))
            if not q.any(): continue
            t, g = T[q], F[q]; a, b, c = t[:, r], t[:, (r + 1) % 3], t[:, (r + 2) % 3]; k1 = (g[:, r] / (g[:, r] - g[:, (r + 1) % 3]))[:, None]; k2 = (g[:, r] / (g[:, r] - g[:, (r + 2) % 3]))[:, None]; m1, m2 = a + (b - a) * k1, a + (c - a) * k2
            one, two = [np.stack([a, m1, m2], 1)], [np.stack([m1, b, c], 1), np.stack([m1, c, m2], 1)]; (P if want == 1 else N).extend(one); (N if want == 1 else P).extend(two); cut += list(zip(m1[:, :3], m2[:, :3]))
    d = np.array(d, float); pc, nc = [(a, b, -d) for a, b in cut], [(a, b, d) for a, b in cut]
    for a, b, o in S.cuts: (pc if f(((a + b) / 2)[None])[0] > 0 else nc).append((a, b, o))
    return Soup(np.concatenate(P), pc), Soup(np.concatenate(N), nc)
plane = lambda ax, v, s, a=.16: (lambda P: P[..., ax] - v + jag(P, s, a))
def inner(S):
    """斷口內部：每個連通的斷口環各做一組"""
    V, C = [], []
    def add(*q): [(V.append(p), C.append(h)) for p, h in q]
    by = {}
    for a, b, o in S.cuts: by.setdefault(tuple(o), []).append((a, b))
    for o, segs in by.items():
        o = np.array(o); par = {}; key = lambda p: tuple(np.round(p, 3))
        def fd(x):
            while par.setdefault(x, x) != x: x = par[x]
            return x
        for a, b in segs: par[fd(key(a))] = fd(key(b))
        comp = {}
        for a, b in segs: comp.setdefault(fd(key(a)), []).append((a, b))
        # 靠得很近的小環併進大環
        for sg in comp.values():
            pts = np.array([p for s in sg for p in s]); 
            if len(sg) < 4: continue
            c = (pts.min(0) + pts.max(0)) / 2; ext = np.linalg.norm(pts.max(0) - pts.min(0))
            if ext < .3: continue
            rel = pts - c; rel -= np.outer(rel @ o, o); w, E = np.linalg.eigh(rel.T @ rel); e1, e2 = E[:, 2], E[:, 1]; h1 = max(np.abs(rel @ e1).max(), .03); h2 = max(np.abs(rel @ e2).max(), .03); dep = min(.42, .30 + h2 * .1)
            for a, b in sg:   # 蒙皮厚度：斷緣燒紅，往內折一小段
                ia, ib = (c + (a - c) * .90 - o * .05), (c + (b - c) * .90 - o * .05); ja, jb = c + (a - c) * .86 - o * dep, c + (b - c) * .86 - o * dep; g1, g2 = .75 + R.random() * .25, .75 + R.random() * .25
                add((a, g1), (b, g2), (ib, .55), (a, g1), (ib, .55), (ia, .55), (ia, .5), (ib, .5), (jb, .04), (ia, .5), (jb, .04), (ja, .04))
            n = 28; rad = np.zeros(n); th = np.arctan2(rel @ e2 / h2, rel @ e1 / h1); rr = np.hypot(rel @ e2 / h2, rel @ e1 / h1)
            for t, r in zip(th, rr): i = int((t + math.pi) / (2 * math.pi) * n) % n; rad[i] = max(rad[i], r)
            for _ in range(n):
                z = rad == 0
                if not z.any(): break
                rad = np.where(z, np.maximum(np.roll(rad, 1), np.roll(rad, -1)) * .98, rad)
            base = c + o * ((pts - c) @ o).mean() - o * dep; pt = lambda i, k=.88, q=0.: base + (e1 * math.cos((i + .5) / n * 2 * math.pi - math.pi) * h1 + e2 * math.sin((i + .5) / n * 2 * math.pi - math.pi) * h2) * rad[i % n] * k + o * q
            for i in range(n):   # 隔艙板：外圈一道加強框、中間有凹凸
                a, b, a2, b2, a3, b3 = pt(i), pt(i + 1), pt(i, .72, .05), pt(i + 1, .72, .05), pt(i, .62, -.03), pt(i + 1, .62, -.03); add((a, .10), (b, .10), (b2, .16), (a, .10), (b2, .16), (a2, .16), (a2, .12), (b2, .12), (b3, 0), (a2, .12), (b3, 0), (a3, 0), (a3, 0), (b3, 0), (base - o * .03, .05))
            def bar(p, q, r, g0, g1, sides=6):
                d = q - p; L = np.linalg.norm(d); d /= max(L, 1e-6); u = np.cross(d, [.31, .87, .23]); u /= np.linalg.norm(u); v = np.cross(d, u); ring = lambda x, k: [x + (u * math.cos(j / sides * 2 * math.pi) + v * math.sin(j / sides * 2 * math.pi)) * r * k for j in range(sides)]; A, B = ring(p, 1), ring(q, .8)
                for j in range(sides): k = (j + 1) % sides; add((A[j], g0), (A[k], g0), (B[k], g1), (A[j], g0), (B[k], g1), (B[j], g1), (B[j], g1), (B[k], g1), (q, g1))
            m = min(9, 2 + int((h1 + h2) * 4))
            for i in range(m):   # 縱樑與扯斷的管線：長短不一，斷頭還紅著
                t = R.random() * 2 * math.pi; k = .25 + R.random() * .5; i0 = int(t / (2 * math.pi) * n); p = pt(i0, k); ln = dep * (.6 + R.random() * 1.5); beam = R.random() < .45; r = (.030 if beam else .014) * (.7 + min(1.2, h1)); q = p + o * ln * .7 + (e1 * (R.random() - .5) + e2 * (R.random() - .5)) * (.05 if beam else .16); bar(p, q, r, .02, .25, 4 if beam else 6); bar(q, q + o * ln * .45 + (e1 * (R.random() - .5) + e2 * (R.random() - .5)) * (.06 if beam else .3), r * .85, .25, 1.0, 4 if beam else 6)
    return np.array(V), np.array(C)
def cut_fgt(S):   # 星槎：船首、前篷、後篷、左右船身（各帶一具引擎艙）、尾
    top = lambda P: P[..., 1] - np.interp(P[..., 2], [-4, -1.5, 1, 2.6, 4.1, 4.9, 7], [.72, .62, .72, .82, .98, 1.7, 3]) + jag(P, 3., .05); can, low = split(S, top, (0, 1, 0)); canF, canR = split(can, plane(2, .35, 1.), (0, 0, 1)); bow, low = split(low, plane(2, 2.7, 2.), (0, 0, 1)); mid, tail = split(low, plane(2, -3.7, 5.), (0, 0, 1)); hl, hr = split(mid, plane(0, 0., 7., .11), (1, 0, 0)); return dict(bow=bow, canF=canF, canR=canR, hullL=hl, hullR=hr, tail=tail)
def cut_ifgt(S):   # 公司戰機：機鼻尖、前機身、引擎核心、左右翼、左右翼尖、腹鰭
    nose, back = split(S, plane(2, -3.25, 1.), (0, 0, 1)); tip, neck = split(nose, plane(2, 1.7, 2., .12), (0, 0, 1)); wl, core = split(back, lambda P: P[..., 0] - np.interp(P[..., 1], [-.75, -.30], [3.2, .78]) + jag(P, 3.), (1, 0, 0)); wr, core = split(core, lambda P: -P[..., 0] - np.interp(P[..., 1], [-.75, -.30], [3.2, .78]) + jag(P, 4.), (-1, 0, 0)); wlt, wl = split(wl, plane(0, 3.4, 5., .12), (1, 0, 0)); wrt, wr = split(wr, lambda P: -P[..., 0] - 3.4 + jag(P, 6., .12), (-1, 0, 0)); return dict(tip=tip, neck=neck, core=core, wL=wl, wR=wr, wLt=wlt, wRt=wrt)
def export(parts, out, prev=None):
    bpy.ops.wm.read_factory_settings(use_empty=True); mats = {}; tot = 0
    for n in ('skin', 'inner'): m = mats[n] = bpy.data.materials.new(n); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.6, .6, .62, 1) if n == 'skin' else (.5, .12, .03, 1)
    im = bpy.data.images.new('uv', 4, 4); nd = mats['skin'].node_tree; tx = nd.nodes.new('ShaderNodeTexImage'); tx.image = im; im.pack(); nd.links.new(tx.outputs[0], nd.nodes['Principled BSDF'].inputs['Base Color'])   # 接一張 4×4 小圖：不接貼圖的話匯出時會把貼圖座標丟掉
    for name, S in parts.items():
        P = S.T[..., :3].reshape(-1, 3); c = (P.min(0) + P.max(0)) / 2; e = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(e); B = lambda p: (p[0], -p[2], p[1]); e.location = B(c); q = S.T.reshape(-1, 8); _, ix, inv = np.unique(np.round(q, 5), axis=0, return_index=True, return_inverse=True); q = q[ix]; F = inv.reshape(-1, 3); F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
        me = bpy.data.meshes.new(name + '_skin'); me.from_pydata([B(p) for p in q[:, :3] - c], [], F.tolist()); u = me.uv_layers.new(name='UVMap'); u.data.foreach_set('uv', q[F.reshape(-1), 6:8].reshape(-1)); me.polygons.foreach_set('use_smooth', [True] * len(F)); me.normals_split_custom_set([B(x) for x in q[F.reshape(-1), 3:6]]); me.materials.append(mats['skin']); o = bpy.data.objects.new(name + '_skin', me); bpy.context.scene.collection.objects.link(o); o.parent = e; tot += len(F)
        V, C = inner(S)
        if len(V): me = bpy.data.meshes.new(name + '_inner'); w, inv = np.unique(np.round(np.column_stack([V, C]), 3), axis=0, return_inverse=True); f = inv.reshape(-1, 3); f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]; me.from_pydata([B(p) for p in w[:, :3] - c], [], f.tolist()); h = w[:, 3]; col = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); col.data.foreach_set('color', np.stack([h, h * 0, h * 0, h * 0 + 1], 1).reshape(-1)); me.polygons.foreach_set('use_smooth', [True] * len(f)); me.set_sharp_from_angle(angle=.6); me.materials.append(mats['inner']); o = bpy.data.objects.new(name + '_inner', me); bpy.context.scene.collection.objects.link(o); o.parent = e; tot += len(V) // 3
        print(name, '中心', np.round(c, 2), '大小', np.round(P.max(0) - P.min(0), 2), '外皮', len(F), '內部', len(V) // 3)
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, export_vertex_color='ACTIVE', export_animations=False, export_materials='EXPORT', export_image_format='AUTO'); print(out, 'tris', tot)
    if prev:
        for e in [o for o in bpy.data.objects if o.type == 'EMPTY']: e.location = e.location * 1.55
        sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 12; sc.cycles.device = 'CPU'; sc.render.resolution_x, sc.render.resolution_y = 900, 600; W = bpy.data.worlds.new('w'); sc.world = W; W.use_nodes = True; W.node_tree.nodes['Background'].inputs[0].default_value = (.5, .5, .55, 1); L = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN')); L.data.energy = 3; L.rotation_euler = (.6, .4, 0); sc.collection.objects.link(L); cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam
        for i, d in enumerate([(1.1, -1.1, .7), (-1.1, 1.2, .35)]): cam.location = Vector(d) * 17; cam.rotation_euler = (-cam.location).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = f'{prev}{i}.png'; bpy.ops.render.render(write_still=True)
a, b, d = sys.argv[1:4]; pv = sys.argv[4] if len(sys.argv) > 4 else None
export(cut_fgt(load(a)), d + '/fgt_wreck.glb', pv and pv + 'fgt'); export(cut_ifgt(load(b)), d + '/ifgt_wreck.glb', pv and pv + 'ifgt')
