"""平原戰的墜毀艦與天邊艦隊（R57）：拿太空戰自己程序建模的聯軍艦（godot/assets/models/*.glb），合併、減面，輸出小型 GLB。
用法：python build.py <repo 根目錄>　需要 trimesh、fast_simplification"""
import sys, numpy as np, trimesh, fast_simplification as fs
R = sys.argv[1]
for src, out, n in [('frigate', 'wreck0', 15000), ('ipc', 'wreck1', 17000), ('cruiser', 'far0', 2600), ('ipc_sid', 'far1', 2600)]:
    m = trimesh.load(f'{R}/godot/assets/models/{src}.glb', force='mesh'); v = np.asarray(m.vertices); k = 10 / np.ptp(v[:, 2]); v = (v - (v.max(0) + v.min(0)) / 2) * k
    m = trimesh.Trimesh(v, m.faces, process=True); m.merge_vertices(merge_tex=True, merge_norm=True)
    a, f = fs.simplify(np.asarray(m.vertices, np.float32), np.asarray(m.faces), target_count=n, agg=7); m = trimesh.Trimesh(a, f, process=True)
    # 硬邊：依面角拆點，平面才不會被平滑法線弄糊
    m = trimesh.graph.smooth_shade(m, angle=np.radians(28)); m.vertex_normals; m.visual = trimesh.visual.ColorVisuals(m); m.export(f'{R}/godot-rift/assets/models/{out}.glb'); print(out, len(m.faces), len(m.vertices), m.extents)
