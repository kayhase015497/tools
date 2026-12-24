"""分節裝甲手套＋手臂＋駕駛員身體（B8／B9）。python -I build_hands.py <hands.glb> <body.glb>

手的局部座標（攤平）：原點＝手腕，+Z 朝手指、+Y 手背、+X 拇指側（右手掌心朝下時拇指在左）。左手＝鏡像。
每一節是獨立硬殼＋黑色內襯，剛性綁到骨頭（每個頂點只跟一根骨頭），關節處靠內襯球遮縫，不需要蒙皮變形。
骨頭名：{R|L}_hand、{R|L}_f0..f3_{0,1,2}（食指→小指）、{R|L}_t_{0,1,2}（拇指）、{R|L}_fore、{R|L}_upper。"""
import sys, os, math; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cabin_lib import *
import cabin_lib
COL = dict(g_armor=(.16, .19, .16), g_plate=(.07, .08, .09), g_under=(.012, .012, .015), c_metal=(.4, .4, .42), c_neon=(.1, .8, 1), c_gold=(.6, .37, .11), c_fabric=(.04, .046, .064), c_paint=(.03, .035, .05), c_rubber=(.012, .012, .014))
FINGERS = [  # MCP 位置(x,y,z)、三節長、半寬
    ((.0430, .002, .096), (.049, .032, .028), .0143), ((.0142, .005, .101), (.054, .035, .029), .0148), ((-.0150, .004, .097), (.049, .032, .028), .0141), ((-.0428, -.001, .088), (.041, .027, .026), .0128)]
THUMB = ((.040, -.014, .026), (.049, .040, .033), .0165); THUMB_DIR = Vector((.66, -.28, .70)).normalized()

def segment(K, L, w, last, first):
    """一節手指：局部 +Z 為骨長方向，+Y 為指背"""
    K.lathe([(0, -w * .78), (w * .55, -w * .62), (w * .86, 0), (w * .55, w * .62), (0, w * .78)], 'g_under', (0, -.001, 0), (1, 0, 0), 10)      # 關節球（橫軸）
    K.box((0, -.0018, L * .5), (w * 1.55, w * 1.42, L * .92), 'g_under', w * .42, seg=2, sub=0)                                                     # 內襯
    # 指背主裝甲：前低後高的楔形，兩側包覆
    K.box((0, w * .62, L * .50), (w * 1.98, w * .78, L * .80), 'g_armor', w * .26, taper=(.66, .80), shear=(0, -L * .02), sub=0)
    K.box((0, w * .98, L * .47), (w * .92, w * .30, L * .52), 'g_plate', w * .10, taper=(.72, .78), sub=0)                                           # 背脊加強板
    for s in (1, -1): K.box((s * w * .96, w * .06, L * .5), (w * .26, w * .92, L * .62), 'g_plate', w * .09, sub=0)                                   # 側護片
    if first: K.cyl((-w * 1.10, w * .30, 0), (w * 1.10, w * .30, 0), w * .36, 'c_metal', n=8, bevel=.0004)                                           # 關節銷
    if last: K.box((0, w * .34, L * 1.0), (w * 1.72, w * 1.30, w * .95), 'g_armor', w * .34, taper=(.72, .74), sub=0); K.box((0, -w * .52, L * .80), (w * 1.30, w * .34, L * .44), 'c_rubber', w * .12, sub=0)   # 指尖罩＋止滑墊

def hand(K, side, bones):
    K.mirror = side == 'L'; S = side; K.part(S + '_hand'); bones[S + '_hand'] = (Vector((0, 0, 0)), S + '_fore')
    # 掌部：內襯＋手背三層甲
    K.stack.append(K.X.copy()); K.X = K.X @ Matrix.Diagonal((1.26, 1.18, 1.0, 1))
    K.box((-.001, -.007, .050), (.082, .030, .096), 'g_under', .011, seg=2, taper=(.94, .98), sub=0); K.box((.026, -.016, .036), (.036, .030, .056), 'g_under', .012, seg=2, sub=0)
    K.prism([(-.046, .012), (-.040, .004), (.034, .002), (.044, .014), (.047, .072), (.036, .088), (-.036, .083), (-.047, .062)], .013, 'g_armor', (0, .0125, 0), rot(90, 0, 0), .0036, 2)
    K.prism([(-.030, .020), (.024, .018), (.031, .050), (.022, .070), (-.022, .067), (-.031, .046)], .009, 'g_plate', (0, .0215, 0), rot(90, 0, 0), .0026)
    K.box((-.001, .0275, .036), (.030, .005, .012), 'c_neon', .0012, sub=0); K.box((-.001, .0265, .036), (.037, .005, .019), 'c_metal', .0012, sub=0); K.box((-.001, .0268, .056), (.020, .004, .004), 'c_gold', .001, sub=0)
    for x in (-.030, .030): K.bolt((x, .0195, .026), (0, 1, 0), .0028); K.bolt((x * .92, .0195, .068), (0, 1, 0), .0028)
    K.box((-.045, .001, .052), (.011, .026, .062), 'g_plate', .0034, sub=0); K.box((0, -.0235, .062), (.066, .006, .040), 'c_rubber', .0025, sub=0); K.pop()
    for (p, Ls, w) in FINGERS:   # 指根護拳：高聳的楔塊
        K.box((p[0], p[1] + .0185, p[2] - .006), (w * 1.98, .021, .032), 'g_armor', .0042, taper=(.68, .52), shear=(0, .003), sub=0); K.box((p[0], p[1] + .0305, p[2] - .004), (w * .9, .004, .012), 'c_gold', .0012, sub=0)
    # 手指
    def chain(prefix, p, dirv, Ls, w, up):
        zv = dirv.normalized(); xv = up.cross(zv).normalized(); yv = zv.cross(xv); M3 = Matrix((xv, yv, zv)).transposed(); at = Vector(p); par = S + '_hand'
        for j, L in enumerate(Ls):
            nm = f'{prefix}_{j}'; K.use('Root'); K.part(nm); K.push(at, M3); segment(K, L, w * (1 - .045 * j), j == 2, True); K.pop(); m = Vector((-at.x if K.mirror else at.x, at.y, at.z)); bones[nm] = (m, par, M3.copy()); par = nm; at = at + zv * L
    for i, (p, Ls, w) in enumerate(FINGERS): chain(f'{S}_f{i}', p, Vector((.03 * (1.5 - i) * .6, 0, 1)), Ls, w, Vector((0, 1, 0)))
    chain(f'{S}_t', THUMB[0], THUMB_DIR, THUMB[1], THUMB[2], Vector((.55, .80, -.20)))
    # 手腕＋前臂（局部：原點＝手腕，-Z 朝手肘，長 .27）
    K.part(S + '_fore'); bones[S + '_fore'] = (Vector((0, 0, 0)), S + '_upper')
    for i in range(4): K.lathe([(.0265, -.006), (.0315, 0), (.0265, .006)], 'g_under', (0, -.004, -.004 - i * .011), (0, 0, -1), 16)
    K.lathe([(.034, 0), (.039, .004), (.040, .016), (.036, .020)], 'c_metal', (0, -.004, -.044), (0, 0, -1), 20)
    K.lathe([(.034, 0), (.040, .04), (.047, .13), (.045, .20), (.040, .235)], 'g_under', (0, -.004, -.05), (0, 0, -1), 16)
    K.prism([(-.030, -.066), (-.040, -.10), (-.046, -.20), (-.034, -.255), (.034, -.255), (.046, -.20), (.040, -.10), (.030, -.066), (.014, -.056), (-.014, -.056)], .024, 'g_armor', (0, .036, 0), rot(90, 0, 0), .007, 2, sub=.07)   # 前臂上甲
    K.prism([(-.020, -.09), (-.026, -.19), (.026, -.19), (.020, -.09)], .010, 'g_plate', (0, .0505, 0), rot(90, 0, 0), .003); K.box((0, .0565, -.128), (.030, .004, .050), 'c_paint', .0012, sub=0); K.box((0, .0585, -.128), (.024, .0012, .042), 'c_neon', .0004, sub=0)
    for s in (1, -1):
        K.box((s * .040, .006, -.150), (.014, .046, .150), 'g_plate', .005, r=rot(0, s * 4, s * 14)); K.box((s * .0475, .010, -.120), (.004, .010, .06), 'c_gold', .001, r=rot(0, s * 4, s * 14), sub=0)
        for z in (-.09, -.15, -.21): K.bolt((s * .031, .0475, z), (s * .25, 1, 0), .0032)
    K.box((0, -.044, -.150), (.050, .014, .15), 'g_armor', .005); K.tube([(.026, .040, -.062), (.040, .028, -.09), (.050, .014, -.17), (.040, .010, -.25)], .0042, 'c_rubber', 6, 3)
    # 上臂（原點＝手肘，-Z 朝肩，長 .31）
    K.part(S + '_upper'); bones[S + '_upper'] = (Vector((0, 0, 0)), 'Root'); K.lathe([(0, -.044), (.034, -.034), (.047, 0), (.036, .034), (0, .046)], 'g_under', (0, 0, 0), (0, 0, -1), 14); K.box((0, .040, -.006), (.056, .026, .070), 'g_armor', .008, taper=(.7, .6), seg=2)
    K.lathe([(.040, 0), (.048, .06), (.054, .17), (.060, .27), (.052, .31)], 'c_fabric', (0, 0, 0), (0, 0, -1), 16); K.box((0, .054, -.17), (.066, .018, .15), 'g_armor', .007, seg=2); K.box((0, .064, -.17), (.030, .006, .10), 'g_plate', .002, sub=0)
    K.mirror = False

def build_hands(out):
    reset(); K = Kit(sub=0); bones = {}
    for s in ('R', 'L'): hand(K, s, bones)
    # 前臂、上臂和手各自為原點：烘 AO 時分左右、分段，避免互相遮到
    allg = K.g
    for s in ('R', 'L'):
        for grp in ((s + '_hand', s + '_f', s + '_t'), (s + '_fore',), (s + '_upper',)):
            sub = {k: v for k, v in allg.items() if any(k[0].startswith(x) for x in grp)}; K.g = sub; K.bake_ao(dist=.05 if 'hand' in grp[0] else .09, rays=28, strength=1.35)
    K.g = allg
    # 骨架：每根骨頭的靜止矩陣＝局部座標框，遊戲端直接改四元數
    C = lambda p: Vector((p.x, -p.z, p.y)); arm = bpy.data.armatures.new('Arms'); ao = bpy.data.objects.new('Arms', arm); bpy.context.scene.collection.objects.link(ao); bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode='EDIT')
    r = arm.edit_bones.new('Root'); r.head = (0, 0, 0); r.tail = (0, 0, .05)
    for n in [f'{s}_{k}' for s in 'RL' for k in ('upper', 'fore', 'hand')]:
        b = arm.edit_bones.new(n); b.head = (0, 0, 0); b.tail = (0, 0, .05); b.parent = r
    for n, v in bones.items():
        if len(v) == 3: b = arm.edit_bones.new(n); b.head = C(v[0]); b.tail = C(v[0]) + Vector((0, 0, .02)); b.parent = arm.edit_bones[v[1]]
    bpy.ops.object.mode_set(mode='OBJECT')
    # 同材質合成一個網格，頂點群組＝骨頭名
    mats = {}; tris = 0
    for mat in sorted({k[1] for k in K.g}):
        V, F, ci, grp = [], [], [], []
        for (n, m), G in K.g.items():
            if m != mat: continue
            b = len(V); V += [C(p) for p in G['v']]; grp += [n] * len(G['v'])
            for f, aos, w, rv in zip(G['f'], G['ao'], G['w'], G['r']): F.append([b + i for i in f]); ci += [(a, w, rv, 1) for a in aos]
        me = bpy.data.meshes.new('Arms_' + mat); me.from_pydata(V, [], F); m = bpy.data.materials.new(mat); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*COL[mat], 1); me.materials.append(m)
        col = me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER'); [setattr(col.data[i], 'color', c) for i, c in enumerate(ci)]; me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(38))
        o = bpy.data.objects.new('Arms_' + mat, me); bpy.context.scene.collection.objects.link(o); o.parent = ao; md = o.modifiers.new('a', 'ARMATURE'); md.object = ao; vg = {}
        for i, n in enumerate(grp): vg.setdefault(n, []).append(i)
        for n, ids in vg.items(): o.vertex_groups.new(name=n).add(ids, 1.0, 'REPLACE')
        me.calc_loop_triangles(); tris += len(me.loop_triangles)
    export(out); print('hands tris', tris, 'bones', len(arm.bones))

def build_body(out):
    """坐姿身體：原點＝眼睛。只做低頭看得到的部分"""
    reset(); K = Kit(sub=.08); B = K.box
    B((0, -.46, -.115), (.36, .40, .22), 'c_fabric', .05, rot(-8, 0, 0), taper=(1.04, .9), seg=3); B((0, -.40, -.000), (.31, .25, .05), 'g_armor', .018, rot(-12, 0, 0), taper=(.86, .9), seg=2); B((0, -.375, .028), (.13, .12, .022), 'g_plate', .008, rot(-12, 0, 0), seg=2)
    B((0, -.375, .0405), (.052, .052, .008), 'c_metal', .003, rot(-12, 0, 45)); B((0, -.375, .0455), (.030, .030, .006), 'c_neon', .002, rot(-12, 0, 45))
    for s in (1, -1):
        B((s * .105, -.345, .012), (.040, .30, .012), 'c_rubber', .003, rot(-12, 0, s * 6)); B((s * .098, -.44, .030), (.050, .034, .012), 'c_metal', .003, rot(-12, 0, s * 6))   # 安全帶
        B((s * .185, -.235, -.12), (.13, .10, .20), 'g_armor', .030, rot(0, 0, s * -16), seg=2); B((s * .195, -.183, -.12), (.07, .012, .13), 'g_plate', .004, rot(0, 0, s * -16)); B((s * .13, -.545, .012), (.11, .10, .040), 'g_plate', .010, rot(-6, 0, 0))
        T_ = K.tube; T_([(s * .095, -.70, -.05), (s * .115, -.685, .12), (s * .145, -.655, .32), (s * .165, -.64, .44)], .078, 'c_fabric', 14, 4)   # 大腿
        B((s * .135, -.590, .22), (.115, .030, .24), 'g_armor', .012, rot(-9, s * 8, 0), taper=(.8, .86), seg=2); B((s * .137, -.570, .22), (.060, .012, .15), 'g_plate', .004, rot(-9, s * 8, 0)); B((s * .137, -.561, .16), (.030, .004, .012), 'c_neon', .001, rot(-9, s * 8, 0), sub=0)
        B((s * .165, -.625, .475), (.125, .125, .085), 'g_armor', .026, rot(28, s * 6, 0), taper=(.8, .7), seg=2); B((s * .165, -.592, .515), (.066, .050, .030), 'g_plate', .008, rot(40, s * 6, 0))   # 護膝
        T_([(s * .165, -.66, .47), (s * .165, -.80, .58), (s * .162, -.95, .72)], .060, 'c_fabric', 12, 4); B((s * .165, -.80, .635), (.105, .25, .040), 'g_armor', .012, rot(-41, 0, 0), taper=(1.1, 1), seg=2)
        B((s * .16, -.985, .82), (.105, .085, .24), 'c_rubber', .024, rot(-22, 0, 0), taper=(.8, .8), seg=2); B((s * .16, -.945, .835), (.085, .030, .16), 'g_plate', .008, rot(-22, 0, 0), taper=(.8, .8))
    B((0, -.655, .00), (.12, .10, .10), 'c_fabric', .03, seg=2); B((0, -.60, .02), (.34, .034, .05), 'c_rubber', .008); B((0, -.60, .050), (.056, .046, .014), 'c_metal', .004)
    K.bake_ao(dist=.16, rays=28); t = K.build(COL); export(out); print('body tris', t)
build_hands(sys.argv[1]); build_body(sys.argv[2])
