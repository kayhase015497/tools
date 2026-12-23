"""遠距簡化模型（網頁 v3）：保留 UV 與零件名（遊戲端沿用完整模型的材質），不含貼圖；小型細節零件整個省略。

  python -I make_lod.py ../../../assets/space-war/models      → frigate_lod.glb cruiser_lod.glb ipc_lod.glb whale_lod.glb
"""
import sys, os
import bpy

SHIPS = {'frigate': ('frigate_v3', 0.22), 'cruiser': ('cruiser_v3', 0.26), 'ipc': ('ipc_v3', 0.30), 'whale': ('whale', 0.30)}
folder = sys.argv[1]
for name, (src, ratio) in SHIPS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f'{folder}/{src}.glb')
    before = after = 0
    for o in list(bpy.context.scene.objects):
        if o.type != 'MESH':
            continue
        o.data.calc_loop_triangles(); before += len(o.data.loop_triangles)
        if o.name.startswith(('XZ_Trim', 'V3_Detail')):
            bpy.data.objects.remove(o); continue
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = ratio; m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=m.name)
        o.data.calc_loop_triangles(); after += len(o.data.loop_triangles)
    for mat in bpy.data.materials:                       # 貼圖不重複打包
        if mat.use_nodes:
            for n in [n for n in mat.node_tree.nodes if n.type in ('TEX_IMAGE', 'NORMAL_MAP', 'SEPARATE_COLOR')]:
                mat.node_tree.nodes.remove(n)
    out = f'{folder}/{name}_lod.glb'
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT', export_cameras=False, export_lights=False, export_animations=False)
    print(name, before, '->', after, 'tris', os.path.getsize(out) // 1024, 'KB')
