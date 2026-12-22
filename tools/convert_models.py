"""Blender: turn source models into game-ready GLBs.
Usage: blender -b --factory-startup -P convert_models.py -- <assets_dir> <out_dir> <preview_dir> [name ...]
Solid parts are collapsed to a triangle budget. Foliage is thinned by dropping
whole leaf islands and enlarging the survivors, which keeps the leaf shapes."""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector
A, OUT, PREV, *only = sys.argv[sys.argv.index("--") + 1:]
# name: (solid tris, leaf tris, leaf growth)
JOBS = {
    "island_tree_01": (16000, 110000, 0), "island_tree_02": (14000, 90000, 0), "tree_small_02": (16000, 110000, 0),
    "shrub_01": (60000, 60000, 0), "shrub_02": (24000, 24000, 0), "periwinkle_plant": (12000, 12000, 0),
    "potted_plant_01": (6000, 14000, 0), "potted_plant_02": (5000, 9000, 0), "potted_plant_04": (6000, 6000, 0),
    "namaqualand_cliff_02": (16000, 0, 0), "mountainside": (16000, 0, 0), "rock_face_01": (12000, 0, 0), "boulder_01": (4000, 0, 0),
    "namaqualand_rocks_01": (3000, 0, 0), "grass_medium_01": (99999, 0, 0),
    "street_lamp_01": (12000, 0, 0), "outdoor_table_chair_set_01": (9000, 0, 0), "marble_bust_01": (9000, 0, 0),
    "planter_pot_clay": (1500, 0, 0), "wooden_crate_01": (3000, 0, 0), "wicker_basket_01": (6000, 0, 0),
    "antique_ceramic_vase_01": (4000, 0, 0), "jug_01": (3000, 0, 0), "wooden_stool_01": (4000, 0, 0), "wooden_ladder": (4000, 0, 0),
    "lemon": (500, 0, 0), "food_pomegranate_01": (900, 0, 0), "round_wooden_table_01": (4000, 0, 0),
    "painted_wooden_chair_01": (800, 0, 0), "painted_wooden_bench": (700, 0, 0), "concrete_cat_statue": (9000, 0, 0),
    "helmet": (20000, 0, 0), "amphora": (10000, 0, 0), "kore": (24000, 0, 0), "athena": (30000, 0, 0), "parthenos": (30000, 0, 0),
}
MUSEUM = {"helmet": "2024.63.glb", "amphora": "1970.16.glb", "kore": "KAS1800.stl", "athena": "KAS255.stl", "parthenos": "KAS2272.stl"}

def tris(o):
    o.data.calc_loop_triangles(); return len(o.data.loop_triangles)

def decimate(o, target):
    n = tris(o)
    if n <= target: return
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = target / n
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="d")

def thin(o, target):
    """Drop leaf islands at random and grow the rest to keep canopy cover."""
    n = tris(o)
    if n <= target: return
    decimate(o, max(target, int(n * 0.16)))  # simplify each leaf first
    n = tris(o)
    if n <= target * 1.05: return
    bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    seen = bytearray(len(bm.verts)); isl = []
    for v in bm.verts:
        if seen[v.index]: continue
        seen[v.index] = 1; st = [v]; comp = []
        while st:
            c = st.pop(); comp.append(c)
            for e in c.link_edges:
                w = e.other_vert(c)
                if not seen[w.index]: seen[w.index] = 1; st.append(w)
        isl.append(comp)
    keep = target / n
    if len(isl) < 200:
        bm.free(); return decimate(o, target)
    print("I   islands", o.name, len(isl), "keep %.3f" % keep)
    rnd = random.Random(4); grow = min((1 / keep) ** 0.5, 3.2); dead = []
    for comp in isl:
        if rnd.random() > keep: dead += comp
        else:
            c = sum((v.co for v in comp), Vector()) / len(comp)
            for v in comp: v.co = c + (v.co - c) * grow
    bmesh.ops.delete(bm, geom=dead, context="VERTS"); bm.to_mesh(o.data); bm.free()

def split_materials(o):
    if len(o.data.materials) < 2: return [o]
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    before = set(bpy.data.objects)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.separate(type="MATERIAL"); bpy.ops.object.mode_set(mode="OBJECT")
    return [o] + list(set(bpy.data.objects) - before)

def preview(name):
    sc = bpy.context.scene
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    pts = [o.matrix_world @ Vector(c) for o in obs for c in o.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
    c = (lo + hi) / 2; r = (hi - lo).length
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
    cam.location = c + Vector((0.55, -1.0, 0.35)).normalized() * r * 1.5; cam.data.lens = 50; cam.data.clip_end = r * 10; cam.data.clip_start = r * .01
    cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
    l = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); l.data.energy = 4; l.rotation_euler = (0.8, 0.3, 0.6); sc.collection.objects.link(l)
    w = bpy.data.worlds.new("w"); sc.world = w; w.color = (.5, .5, .5)
    try: sc.render.engine = "BLENDER_EEVEE"
    except TypeError: sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = sc.render.resolution_y = 360; sc.render.filepath = f"{PREV}/{name}.png"
    bpy.ops.render.render(write_still=True)

for name, (solid, leaf, _) in JOBS.items():
    if only and name not in only: continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if name in MUSEUM:
        f = f"{A}/raw/museum/{MUSEUM[name]}"
        if f.endswith(".stl"): bpy.ops.wm.stl_import(filepath=f, global_scale=0.01)
        else: bpy.ops.import_scene.gltf(filepath=f)
    else: bpy.ops.import_scene.gltf(filepath=f"{A}/src/{name}/{name}.gltf")
    parts = []
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        if o.name.startswith("Object_3"): bpy.data.objects.remove(o); continue
        if o.data.users > 1: o.data = o.data.copy()
        parts += split_materials(o)
    is_leaf = lambda o: any(k in (o.data.materials[0].name if o.data.materials and o.data.materials[0] else "") for k in ("leaves", "branches", "shrub", "periwinkle"))
    L = [o for o in parts if is_leaf(o)]; S = [o for o in parts if not is_leaf(o)]
    for grp, budget, fn in ((L, leaf, thin), (S, solid, decimate)):
        tot = sum(tris(o) for o in grp) or 1
        for o in grp: fn(o, max(60, int(budget * tris(o) / tot)))
    for o in parts:
        for p in o.data.polygons: p.use_smooth = True
        print("I ", name, o.name, tris(o), [round(x, 2) for x in o.dimensions], [m.name for m in o.data.materials if m])
    for im in bpy.data.images:
        if im.size[0] > 1024: im.scale(1024, 1024)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", export_image_format="AUTO", export_animations=False, export_apply=True)
    preview(name)
