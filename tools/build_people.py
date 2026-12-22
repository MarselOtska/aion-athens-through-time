"""Blender: build the cast from Microsoft Rocketbox avatars (MIT).

Usage: blender -b --factory-startup -P build_people.py -- <assets_dir> <out_dir> <preview_dir> [name ...]

Present-day people are used as published. People of 430 BCE reuse the bare
athlete bodies, borrow heads from other avatars, and wear original garments
generated here: chitoniskos, long chiton, himation, linothorax and greaves.
"""
import bpy, bmesh, math, os, random, sys, tempfile
from mathutils import Matrix, Vector, kdtree

A, OUT, PREV, *ONLY = sys.argv[sys.argv.index("--") + 1:]
TMP = tempfile.mkdtemp()

# arms: bone -> direction in body space (front, left, up)
LYRE = {"L UpperArm": (.25, .35, -.9), "L Forearm": (.75, -.1, .65), "R UpperArm": (.2, -.35, -.9), "R Forearm": (.85, .45, .25)}
BOUZ = {"L UpperArm": (.25, .5, -.85), "L Forearm": (.7, .35, .6), "R UpperArm": (-.05, -.45, -.9), "R Forearm": (.75, .65, .05)}
WORK = {"L UpperArm": (.45, .2, -.85), "L Forearm": (.9, -.25, -.1), "R UpperArm": (.45, -.2, -.85), "R Forearm": (.9, .25, -.1)}
CARRY = {"R UpperArm": (.1, -.75, .65), "R Forearm": (.05, .3, .95)}
MARCH = {"L UpperArm": (.3, .3, -.9), "L Forearm": (.75, -.6, .1), "R UpperArm": (.2, -.25, -.95), "R Forearm": (.75, .0, .65)}

PEOPLE = {
    # present day
    "m_elder": dict(src="Male_Adult_03", anims={"sit": "m_sit_chair_idle_relaxed_01"}),
    "m_blue": dict(src="Male_Adult_08", anims={"talk": "m_gestic_talk_relaxed_01", "idle": "m_idle_neutral_01"}),
    "m_musician": dict(src="Male_Adult_13", anims={"sit": "m_sit_chair_idle_neutral_01"}, arms=BOUZ),
    "m_kiosk": dict(src="Male_Adult_14", anims={"idle": "m_idle_breathe_01"}),
    "m_young": dict(src="Male_Adult_17", anims={"walk": "m_walk_neutral"}),
    "f_pink": dict(src="Female_Adult_01", anims={"talk": "f_gestic_talk_neutral_01", "idle": "f_idle_neutral_01"}),
    "f_violet": dict(src="Female_Adult_03", anims={"sit": "f_sit_chair_idle_neutral_01"}),
    "f_hoodie": dict(src="Female_Adult_12", anims={"walk": "f_walk_neutral"}),
    # 430 BCE
    "c_lyre": dict(src="Sports_Male_01", head="Male_Adult_08", anims={"sit": "m_sit_chair_idle_neutral_01"}, arms=LYRE,
                   wear="tunic", cloth="c9a45c", trim="7a2f22"),
    "c_elder": dict(src="Sports_Male_01", head="Male_Adult_03", anims={"talk": "m_gestic_talk_relaxed_01"}, wear="himation", cloth="d9cdb2", trim="5b2c4a"),
    "c_citizen": dict(src="Sports_Male_01", head="Male_Adult_13", anims={"talk": "m_gestic_talk_neutral_02"}, wear="himation", cloth="7d3b2c", trim="d8b56a"),
    "c_merchant": dict(src="Sports_Male_01", head="Male_Adult_14", anims={"talk": "m_gestic_talk_neutral_01"}, wear="tunic", cloth="5f7a80", trim="d9c69a"),
    "c_potter": dict(src="Sports_Male_01", anims={"sit": "m_sit_chair_idle_neutral_01"}, arms=WORK, wear="tunic", cloth="a88a62", trim="6d4a30"),
    "c_woman": dict(src="Sports_Female_01", anims={"idle": "f_idle_neutral_03"}, wear="chiton", cloth="d7a13e", trim="6b2b3a"),
    "c_carrier": dict(src="Sports_Female_01", head="Female_Adult_03", anims={"idle": "f_idle_breathe_01"}, arms=CARRY, wear="chiton", cloth="b9c4b0", trim="35577a"),
    "c_hoplite": dict(src="Sports_Male_01", head="Male_Adult_08", anims={"walk": "m_walk_neutral"}, arms=MARCH, wear="hoplite", cloth="9c2f24", trim="e2d6b8"),
}


def hexcol(h):
    return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1.0,)


def material(name, hx, metal=0.0, rough=0.85):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    n = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    n.inputs["Base Color"].default_value = hexcol(hx)
    n.inputs["Metallic"].default_value = metal
    n.inputs["Roughness"].default_value = rough
    m.use_backface_culling = False
    return m


def import_fbx(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    arm = max((o for o in new if o.type == "ARMATURE"), key=lambda o: len(o.data.bones))
    return arm, [o for o in new if o.type == "MESH"], new


def avatar(name):
    d = f"{A}/people/{name}"
    f = next(f for f in os.listdir(d) if f.lower().endswith(".fbx"))
    arm, meshes, new = import_fbx(f"{d}/{f}")
    return arm, meshes[0]


def drop_material(o, keep):
    """Keep only faces whose material passes keep(name)."""
    idx = {i for i, m in enumerate(o.data.materials) if keep(m.name)}
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index not in idx], context="FACES")
    bm.to_mesh(o.data); bm.free()


def tex(mat, sock="Base Color"):
    n = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    l = n.inputs[sock].links
    return l[0].from_node if l else None


def neck_colour(o, mat_key, z0, z1):
    """Mean texture colour of the faces of one material between two heights."""
    mi = next(i for i, m in enumerate(o.data.materials) if mat_key in m.name)
    im = tex(o.data.materials[mi]).image
    w, h = im.size
    px = im.pixels[:]
    uv = o.data.uv_layers.active.data
    acc = [0, 0, 0]; n = 0
    for p in o.data.polygons:
        if p.material_index != mi: continue
        z = (o.matrix_world @ p.center).z
        if not z0 < z < z1: continue
        for li in p.loop_indices:
            u, v = uv[li].uv
            k = (min(h - 1, int(v % 1 * h)) * w + min(w - 1, int(u % 1 * w))) * im.channels
            c = px[k:k + 3]
            if max(c) < 0.12 or c[2] > c[1]: continue  # padding, or printed cloth (skin has green above blue)
            for i in range(3): acc[i] += c[i]
            n += 1
    return [a / max(n, 1) for a in acc], n


def tint_image(im, ratio):
    import numpy as np
    a = np.empty(len(im.pixels), dtype=np.float32); im.pixels.foreach_get(a)
    a = a.reshape(-1, im.channels)
    for i in range(3): a[:, i] = np.clip(a[:, i] * ratio[i], 0, 1)
    im.pixels.foreach_set(a.ravel()); im.update()


def world_verts(o):
    names = {g.index: g.name.replace("Bip01 ", "") for g in o.vertex_groups}
    out = []
    for v in o.data.vertices:
        ws = {names[g.group]: g.weight for g in v.groups if g.weight > 0.01}
        out.append((o.matrix_world @ v.co, (o.matrix_world.to_3x3() @ v.normal).normalized(), ws))
    return out


def new_mesh(name, verts, faces, uvs, mats, face_mat, weights, arm, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    for m in mats: me.materials.append(m)
    uvl = me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        p.use_smooth = smooth
        p.material_index = face_mat[p.index] if face_mat else 0
        for li in p.loop_indices:
            uvl.data[li].uv = uvs[me.loops[li].vertex_index]
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for i, ws in enumerate(weights):
        t = sum(ws.values()) or 1
        for b, w in sorted(ws.items(), key=lambda kv: -kv[1])[:4]:
            g = o.vertex_groups.get("Bip01 " + b) or o.vertex_groups.new(name="Bip01 " + b)
            g.add([i], w / t, "REPLACE")
    o.parent = arm
    o.matrix_parent_inverse = arm.matrix_world.inverted()
    o.modifiers.new("arm", "ARMATURE").object = arm
    return o


def shell(name, body, arm, pick, offset, mats, smooth=6, fold=0.0, fold_dir=None, border=None, subdiv=1):
    """Cloth cut from the body surface: chosen faces, relaxed and pushed out."""
    wv = world_verts(body)
    faces = [p for p in body.data.polygons if pick(sum((wv[i][0] for i in p.vertices), Vector()) / len(p.vertices), p, wv)]
    bm = bmesh.new(); vm = {}
    for p in faces:
        for i in p.vertices:
            if i not in vm: vm[i] = bm.verts.new(wv[i][0])
        try: bm.faces.new([vm[i] for i in p.vertices])
        except ValueError: pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.002)
    if subdiv: bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=subdiv, use_grid_fill=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    inner = [v for v in bm.verts if not v.is_boundary]
    for _ in range(smooth): bmesh.ops.smooth_vert(bm, verts=inner, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for _ in range(30):  # even out the cut edge
        nc = {v: sum((e.other_vert(v).co for e in v.link_edges if e.is_boundary), Vector()) / 2 for v in bm.verts if v.is_boundary and sum(e.is_boundary for e in v.link_edges) == 2}
        for v, c in nc.items(): v.co = v.co.lerp(c, 0.5)
    bm.normal_update(); bm.verts.ensure_lookup_table(); bm.verts.index_update()
    kd = kdtree.KDTree(len(wv))
    for i, w in enumerate(wv): kd.insert(w[0], i)
    kd.balance()
    moved, uvs, weights = [], [], []
    fd = Vector(fold_dir or (1, 0, 0)).normalized()
    for v in bm.verts:
        n = v.normal
        s = v.co.dot(fd)
        k = fold * (math.sin(s * 95 + math.sin(v.co.z * 9) * 1.5) + 0.6 * math.sin(s * 57 + v.co.z * 6))
        # never let the cloth sink into the body
        co, i, _ = kd.find(v.co)
        sink = max(0.0, (wv[i][0] - v.co).dot(wv[i][1]))
        moved.append(v.co + n * (offset + sink + k))
        uvs.append((v.co.x + v.co.y, v.co.z))
        acc = {}
        for co, i, d in kd.find_n(v.co, 10):
            for b, w in wv[i][2].items(): acc[b] = acc.get(b, 0) + w / (d + 0.01)
        weights.append(acc)
    fs = [[v.index for v in f.verts] for f in bm.faces]
    fm = None
    if border is not None:
        fm = [1 if any(v.is_boundary for v in f.verts) and border(f.calc_center_median()) else 0 for f in bm.faces]
    o = new_mesh(name, moved, fs, uvs, mats, fm, weights, arm)
    bm.free()
    return o


def skirt(name, body, arm, top, hem, mats, clearance=0.02, flare=0.05, fold=0.012, folds=17, hem_rows=2, strips=False, seed=1):
    """Lofted lower garment around both legs with irregular vertical folds."""
    wv = [w for w in world_verts(body) if not any(k in b for b in w[2] for k in ("Arm", "Hand", "Forearm", "Finger", "arm"))]
    rnd = random.Random(seed); ph = [rnd.random() * 6.28 for _ in range(6)]
    SEG = 160; ROWS = max(8, int((top - hem) / 0.035))
    joints = {b.name.replace("Bip01 ", ""): arm.matrix_world @ b.head_local for b in arm.data.bones}
    hip_z = joints["L Thigh"].z; knee_z = joints["L Calf"].z
    verts, uvs, weights, faces, fm = [], [], [], [], []
    cx, cy = joints["Pelvis"].x, joints["Pelvis"].y
    prev = [0.0] * SEG
    for r in range(ROWS + 1):
        t = r / ROWS; z = top + (hem - top) * t
        slab = [w[0] for w in wv if abs(w[0].z - z) < 0.05] or [w[0] for w in wv if abs(w[0].z - z) < 0.12]
        # a smoothed convex outline of the legs at this height
        sup = []
        for s in range(SEG):
            a = math.tau * s / SEG
            sup.append(max((p.x - cx) * math.cos(a) + (p.y - cy) * math.sin(a) for p in slab))
        ring = []
        for s in range(SEG):
            a = math.tau * s / SEG
            # support function -> radius along a
            ring.append(min(sup[(s + k) % SEG] / max(0.2, math.cos(math.tau * k / SEG)) for k in range(-34, 35)))
        for s in range(SEG):
            a = math.tau * s / SEG
            ring[s] = max(ring[s], prev[s] * 0.985)
        prev = ring[:]
        for s in range(SEG):
            a = math.tau * s / SEG
            amp = fold * (0.35 + 0.9 * t)
            k = math.sin(a * folds + ph[0] + math.sin(a * 3 + ph[1]) * 1.3 + t * 0.6) + 0.5 * math.sin(a * (folds * 1.7 // 1) + ph[2] + t)
            rad = ring[s] + clearance + flare * t * t + amp * (k + 0.6)
            p = Vector((cx + math.cos(a) * rad, cy + math.sin(a) * rad, z + (0.008 * math.sin(a * 5 + ph[3]) if r == ROWS else 0)))
            verts.append(p); uvs.append((a * 0.2 * 1.6, z))
            left = min(1, max(0, (p.x - cx) / 0.16 + 0.5)); left = left * left * (3 - 2 * left)
            leg = min(1, max(0, (hip_z + 0.06 - z) / 0.30)); leg = leg * leg * (3 - 2 * leg)
            calf = min(1, max(0, (knee_z + 0.05 - z) / 0.25)) * 0.8
            weights.append({"Pelvis": 1 - leg, "L Thigh": leg * left * (1 - calf), "R Thigh": leg * (1 - left) * (1 - calf),
                            "L Calf": leg * left * calf, "R Calf": leg * (1 - left) * calf})
    for r in range(ROWS):
        for s in range(SEG):
            if strips and s % 8 == 7: continue
            n = (s + 1) % SEG
            faces.append((r * SEG + s, (r + 1) * SEG + s, (r + 1) * SEG + n, r * SEG + n))
            fm.append(1 if r >= ROWS - hem_rows else 0)
    return new_mesh(name, verts, faces, uvs, mats, fm, weights, arm)


def rigid(name, build, mats, bone, arm, smooth=True):
    bm = bmesh.new(); build(bm); bm.verts.index_update()
    vs = [v.co.copy() for v in bm.verts]; fs = [[v.index for v in f.verts] for f in bm.faces]
    fm = [f.material_index for f in bm.faces]; bm.free()
    return new_mesh(name, vs, fs, [(v.x + v.y, v.z) for v in vs], mats, fm, [{bone: 1.0}] * len(vs), arm, smooth)


def ring_loft(bm, rows, seg, at, close_ends=False):
    vs = [[bm.verts.new(at(r, math.tau * s / seg)) for s in range(seg)] for r in range(rows)]
    for r in range(rows - 1):
        for s in range(seg):
            bm.faces.new((vs[r][s], vs[r][(s + 1) % seg], vs[r + 1][(s + 1) % seg], vs[r + 1][s]))
    if close_ends: bm.faces.new(vs[0]); bm.faces.new(vs[-1][::-1])
    return vs


def dress(kind, spec, body, arm):
    cloth = material("cloth_main", spec["cloth"]); trim = material("cloth_trim", spec["trim"])
    J = {b.name.replace("Bip01 ", ""): arm.matrix_world @ b.head_local for b in arm.data.bones}
    neck = J["Neck"].z; sh = J["L UpperArm"]; el = J["L Forearm"]; waist = J["Spine1"].z
    arm_len = (el - sh).length

    def along(c, side):  # 0 at the shoulder, 1 at the elbow
        s, e = J[side + " UpperArm"], J[side + " Forearm"]
        return (c - s).dot(e - s) / (e - s).length_squared

    def torso(sleeve, low, collar=0.015):
        def pick(c, p, wv):
            if "body" not in body.data.materials[p.material_index].name: return False
            if c.z < low - 0.0 and abs(c.x) < 0.30: return False
            if abs(c.x) < 0.11 and c.z > neck - collar + abs(c.x) * 0.12: return False
            side = "L" if c.x > 0 else "R"
            if any("Forearm" in b or "Hand" in b or "Finger" in b for i in p.vertices for b in wv[i][2] if wv[i][2][b] > 0.5): return False
            if any("UpperArm" in b and wv[i][2][b] > 0.4 for i in p.vertices for b in wv[i][2]): return along(c, side) < sleeve
            return c.z >= low
        return pick

    hipz = J["L Thigh"].z; knee = J["L Calf"].z
    out = []
    if kind in ("tunic", "hoplite", "chiton", "himation"):
        women = kind == "chiton"
        hem = {"tunic": knee + 0.05, "hoplite": knee + 0.17, "chiton": 0.05, "himation": 0.20}[kind]
        low = waist - 0.04
        if kind != "himation":
            out.append(shell("top", body, arm, torso(0.45 if not women else 0.62, low), 0.016, [cloth, trim], 8, 0.0035, border=lambda c: c.z > waist + 0.06))
        out.append(skirt("skirt", body, arm, waist + 0.02, hem, [cloth, trim], 0.02 if kind != "himation" else 0.03,
                         0.06 if not women else 0.035, 0.010 if not women else 0.013, 15 if not women else 23, seed=len(spec["cloth"]) + ord(spec["cloth"][1])))
        if kind == "tunic" or women:
            leather = material("leather_belt", "4a2f1d", rough=0.7)
            wv = [w[0] for w in world_verts(body) if abs(w[0].z - waist) < 0.03 and abs(w[0].x) < 0.25]
            rx = max(abs(p.x) for p in wv) + 0.034
            cy = (max(p.y for p in wv) + min(p.y for p in wv)) / 2; ry = (max(p.y for p in wv) - min(p.y for p in wv)) / 2 + 0.034
            prof = [(-.018, 0), (-.016, .007), (.016, .007), (.018, 0)]
            out.append(rigid("belt", lambda bm: ring_loft(bm, 4, 48, lambda r, a: Vector((math.cos(a) * (rx + prof[r][1]), cy + math.sin(a) * (ry + prof[r][1]), waist + 0.0 + prof[r][0]))), [leather], "Spine", arm))
    if kind == "himation":
        base = torso(0.98, low)
        # over the left shoulder, under the right arm
        diag = lambda c: c.z < neck - 0.10 + (c.x - 0.02) * 1.15
        out.append(shell("mantle", body, arm, lambda c, p, wv: base(c, p, wv) and diag(c) and not (c.x < -0.17), 0.028, [cloth, trim], 10, 0.0055,
                         fold_dir=(0.65, 0.2, -0.75), border=lambda c: c.z > waist + 0.06))
    if kind == "hoplite":
        linen = material("cloth_linothorax", "ddd3ba"); red = material("cloth_red", "8e2a20")
        bronze = material("metal_bronze", "a9793f", 0.9, 0.38); dark = material("paint_dark", "1d1a1c", 0, .5); wood = material("wood_ash", "8a6a44")
        plain = torso(-0.02, low + 0.0, 0.03)
        out.append(shell("cuirass", body, arm, plain, 0.034, [linen, red], 14, 0.0, border=lambda c: c.z > waist + 0.06))
        out.append(skirt("pteruges", body, arm, waist + 0.0, hipz - 0.10, [linen, red], 0.045, 0.05, 0.0, hem_rows=1, strips=True))
        for s in ("L", "R"):
            def greave(c, p, wv, s=s):
                k = J[s + " Calf"]; f = J[s + " Foot"]
                return "body" in body.data.materials[p.material_index].name and (c.x > 0) == (s == "L") and f.z + 0.03 < c.z < k.z + 0.05 and c.y < k.y + 0.045
            out.append(shell("greave" + s, body, arm, greave, 0.010, [bronze], 6, 0.0))
        # aspis: a shallow bowl, bronze rim, dark field, pale crescent-free disc device
        c0 = J["L Forearm"].lerp(J["L Hand"], 0.35); ax = (J["L Hand"] - J["L Forearm"]).normalized()
        nrm = ax.cross(Vector((0, 0, 1))).normalized()
        if nrm.x < 0: nrm = -nrm  # faces outwards from the left arm
        up = nrm.cross(ax).normalized()
        prof = [(0.0, .11), (.13, .105), (.14, .104), (.26, .085), (.37, .04), (.385, .02), (.44, .012), (.45, .0), (.44, -.004)]
        def bowl(bm):
            vs = ring_loft(bm, len(prof), 56, lambda r, a: c0 + nrm * (prof[r][1] + .03) + (ax * math.cos(a) + up * math.sin(a)) * max(prof[r][0], .001))
            for i, f in enumerate(bm.faces):
                r = i // 56
                f.material_index = 2 if r < 2 else (1 if r < 5 else 0)
        out.append(rigid("aspis", bowl, [bronze, dark, linen], "L Forearm", arm))
        h = J["R Hand"]; ha = (J["R Hand"] - J["R Forearm"]).normalized()
        hp = h + ha * 0.085 + Vector((0, -0.01, 0))
        sd = Vector((0, -1, 0)); sd = (sd - ha * sd.dot(ha)).normalized()
        sx, sy = sd.cross(ha).normalized(), ha
        rows = [(-1.0, .0), (-.97, .012), (-.85, .013), (-.849, .0125), (1.15, .0115), (1.151, .016), (1.19, .024), (1.36, .001)]
        def spear(bm):
            ring_loft(bm, len(rows), 10, lambda r, a: hp + sd * rows[r][0] + (sx * math.cos(a) * (0.35 if r >= 6 else 1) + sy * math.sin(a)) * max(rows[r][1], .0005))
            for i, f in enumerate(bm.faces): f.material_index = 0 if i // 10 in (3,) else 1
        out.append(rigid("dory", spear, [wood, bronze], "R Hand", arm))
        out += helmet(body, arm)
    return out


def helmet(body, arm):
    """The Cleveland Museum's Corinthian helmet (CC0), worn, with an original crest."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=OUT + "/../models/helmet.glb")
    new = [o for o in bpy.data.objects if o not in before]
    m = next(o for o in new if o.type == "MESH")
    mw = m.matrix_world.copy(); m.parent = None
    pts = [mw @ v.co for v in m.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
    head = [w[0] for w in world_verts(body) if w[2].get("Head", 0) > 0.6]
    hlo = Vector([min(p[i] for p in head) for i in range(3)]); hhi = Vector([max(p[i] for p in head) for i in range(3)])
    print("I helmet", [round(x, 2) for x in hi - lo], "head", [round(x, 2) for x in hhi - hlo])
    s = (hhi.y - hlo.y) * 1.20 / (hi.y - lo.y)
    c = (lo + hi) / 2; hc = (hlo + hhi) / 2
    top = hhi.z + 0.022
    fit = Matrix.Translation((hc.x, hc.y + 0.004, top)) @ Matrix.Scale(s, 4) @ Matrix.Translation((-c.x, -c.y, -hi.z))
    m.data.transform(fit @ mw); m.matrix_world = Matrix()
    for g in list(m.vertex_groups): m.vertex_groups.remove(g)
    g = m.vertex_groups.new(name="Bip01 Head"); g.add(range(len(m.data.vertices)), 1, "REPLACE")
    m.parent = arm; m.matrix_parent_inverse = arm.matrix_world.inverted()
    m.modifiers.new("arm", "ARMATURE").object = arm
    hair = material("cloth_crest", "7c1f1a")
    ry = (hi.y - lo.y) * s / 2; cz = top - ry * 1.02
    N = 26
    def crest(bm):
        vs = []
        for i in range(N):
            a = math.radians(-62 + 205 * i / (N - 1))  # front to nape
            d = Vector((0, math.sin(a) * 1.0, math.cos(a)))
            h = 0.075 * (1 - 0.35 * (i / N)) * min(1, .35 + i / 5)
            b = Vector((hc.x, hc.y, cz)) + Vector((0, d.y * ry * 1.0, d.z * ry * 1.0))
            w = 0.013
            vs.append([bm.verts.new(b + Vector((x * w, 0, 0)) + d * y) for x, y in ((-1, -.005), (-1.2, h * .7), (0, h + .004 * (i % 2)), (1.2, h * .7), (1, -.005))])
        for i in range(N - 1):
            for k in range(4): bm.faces.new((vs[i][k], vs[i][k + 1], vs[i + 1][k + 1], vs[i + 1][k]))
        bm.faces.new(vs[0]); bm.faces.new(vs[-1][::-1])
    return [m, rigid("crest", crest, [hair], "Head", arm)]


def bake(arm, name, clip, arms):
    """Copy world rotations from a Rocketbox clip, override arm directions, loop it."""
    src, _, new = import_fbx(f"{A}/anim/{clip}.fbx")
    act = src.animation_data.action
    f0, f1 = (int(x) for x in act.frame_range)
    walk = name == "walk"
    step = 2 if walk else 3
    f1 = min(f1, f0 + (600 if walk else 270))
    frames = list(range(f0, f1 + 1, step))
    sc = bpy.context.scene
    bones = [b for b in arm.data.bones if b.name in src.pose.bones]
    rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
    poses, roots = [], []
    for f in frames:
        sc.frame_set(f)
        pose, basis = {}, {}
        for b in arm.data.bones:  # parents come first
            r = rest[b.name]
            pre = pose[b.parent.name] @ rest[b.parent.name].inverted() @ r if b.parent else r.copy()
            if b.name in src.pose.bones:
                R = src.pose.bones[b.name].matrix.to_3x3().normalized()
                key = b.name.replace("Bip01 ", "")
                if key in arms:
                    cur = R.col[0].normalized(); R = cur.rotation_difference(Vector(arms[key]).normalized()).to_matrix() @ R
                elif arms and b.parent and ("Hand" in key or "Finger" in key or "ForeTwist" in key or "UpArmTwist" in key):
                    # keep the hand's relation to the re-aimed forearm
                    sp = src.pose.bones[b.parent.name].matrix.to_3x3().normalized()
                    R = pose[b.parent.name].to_3x3().normalized() @ sp.inverted() @ R
                loc = src.pose.bones[b.name].matrix.translation if b.parent is None else pre.translation
                m = Matrix.LocRotScale(loc, R.to_quaternion(), None)
            else: m = pre
            pose[b.name] = m; basis[b.name] = pre.inverted() @ m
        roots.append(pose[arm.data.bones[0].name].translation.copy())
        poses.append(basis)
    for o in new: bpy.data.objects.remove(o)
    n = len(frames)
    if walk:  # strip forward travel
        drift = (roots[-1] - roots[0]) / (n - 1); drift.z = 0
        print("I walk", clip, "speed m/s", round(drift.length * 0.01 * 30 / step, 2), "frames", n)
        rb = arm.data.bones[0].name
        inv = rest[rb].inverted().to_3x3()
        mid = sum(roots, Vector()) / n
        for i, p in enumerate(poses):
            p[rb] = Matrix.Translation(inv @ (-drift * (i - (n - 1) / 2) - Vector((mid.x, mid.y, 0)))) @ p[rb]
    else:
        k = min(12, n // 3)  # blend the tail into the head
        for i in range(k):
            w = (i + 1) / k; w = w * w * (3 - 2 * w)
            for b in poses[0]: poses[n - k + i][b] = poses[n - k + i][b].lerp(poses[0][b], w)
        rb = arm.data.bones[0].name; inv = rest[rb].inverted().to_3x3(); mid = sum(roots, Vector()) / n
        for p in poses: p[rb] = Matrix.Translation(inv @ -Vector((mid.x, mid.y, 0))) @ p[rb]
    arm.animation_data_create()
    a = bpy.data.actions.new(name); arm.animation_data.action = a
    last = {}
    for i, p in enumerate(poses):
        for b in bones:
            pb = arm.pose.bones[b.name]; pb.rotation_mode = "QUATERNION"
            loc, q, _ = p[b.name].decompose()
            if b.name in last and q.dot(last[b.name]) < 0: q.negate()
            last[b.name] = q.copy()
            pb.rotation_quaternion = q; pb.keyframe_insert("rotation_quaternion", frame=i * step)
            if b.parent is None: pb.location = loc; pb.keyframe_insert("location", frame=i * step)
    tr = arm.animation_data.nla_tracks.new(); tr.name = name
    st = tr.strips.new(name, 0, a); st.name = name
    if hasattr(st, "action_slot") and st.action_slot is None and len(a.slots): st.action_slot = a.slots[0]
    arm.animation_data.action = None
    return (n - 1) * step


def aim_arms(arm, parts):
    """Turn spear and shield about their grips so they read correctly in the marching pose."""
    arm.animation_data.nla_tracks[0].mute = False
    bpy.context.scene.frame_set(8)
    J = {b.name.replace("Bip01 ", ""): arm.matrix_world @ b.head_local for b in arm.data.bones}
    def turn(name, bone, grip, frm, to, keep=None):
        o = next(o for o in parts if o.name.startswith(name))
        pb = arm.pose.bones["Bip01 " + bone]
        aw = arm.matrix_world.to_3x3().normalized()
        D = (aw @ pb.matrix.to_3x3().normalized()) @ (aw @ pb.bone.matrix_local.to_3x3().normalized()).inverted()
        want = D.inverted() @ Vector(to).normalized()
        frm = frm.normalized()
        if keep is not None:
            want = (want - keep * want.dot(keep)).normalized(); frm = (frm - keep * frm.dot(keep)).normalized()
            Q = Matrix.Rotation(math.atan2(keep.dot(frm.cross(want)), frm.dot(want)), 3, keep)
        else: Q = frm.rotation_difference(want).to_matrix()
        for v in o.data.vertices: v.co = grip + Q @ (v.co - grip)
    ha = (J["R Hand"] - J["R Forearm"]).normalized()
    grip = J["R Hand"] + ha * 0.085 + Vector((0, -0.01, 0))
    sd = Vector((0, -1, 0)); sd = sd - ha * sd.dot(ha)
    turn("dory", "R Hand", grip, sd, (0.02, -0.12, 1))
    c0 = J["L Forearm"].lerp(J["L Hand"], 0.35); ax = (J["L Hand"] - J["L Forearm"]).normalized()
    nrm = ax.cross(Vector((0, 0, 1))).normalized()
    if nrm.x < 0: nrm = -nrm
    turn("aspis", "L Forearm", c0, nrm, (0.75, -0.66, 0.0), ax)


def finish_images():
    """1K JPEG for opaque maps, PNG where alpha matters."""
    for im in list(bpy.data.images):
        if not im.size[0] or im.name in ("Render Result", "Viewer Node") or im.packed_file: continue
        src = os.path.basename(im.filepath.replace("\\", "/")).lower() or im.name
        if "specular" in src: continue
        if im.size[0] > 1024: im.scale(1024, 1024)
        alpha = "opacity" in src
        p = f"{TMP}/{os.path.splitext(src)[0]}.{'png' if alpha else 'jpg'}"
        im.filepath_raw = p; im.file_format = "PNG" if alpha else "JPEG"; im.save(quality=88) if not alpha else im.save()
        new = bpy.data.images.load(p); new.colorspace_settings.name = im.colorspace_settings.name
        im.user_remap(new)


def preview(name, frame):
    sc = bpy.context.scene; sc.frame_set(frame)
    for k, (loc, rot) in enumerate((((1.3, -4.5, 1.2), (1.52, 0, .28)), ((-2.6, 4, 1.3), (1.5, 0, 3.72)))):
        cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.type = "ORTHO"; cam.data.ortho_scale = 2.3; cam.location = loc; cam.rotation_euler = rot
        cam.location.z = 1.0 + (loc[2] - 1.0)
        if k == 0:
            for e, r in ((3.5, (.8, .2, .4)), (1.2, (1.0, 0, 3.4))):
                l = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); l.data.energy = e; l.rotation_euler = r; sc.collection.objects.link(l)
            w = bpy.data.worlds.new("w"); sc.world = w; w.color = (.6, .6, .6)
        sc.render.resolution_x = 420; sc.render.resolution_y = 520; sc.render.filepath = f"{PREV}/{name}_{k}.png"
        bpy.ops.render.render(write_still=True)


for name, sp in PEOPLE.items():
    if ONLY and name not in ONLY: continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm, body = avatar(sp["src"])
    if sp.get("head"):
        arm2, donor = avatar(sp["head"])
        drop_material(donor, lambda m: "head" in m or "opacity" in m)
        z = arm.matrix_world @ arm.data.bones["Bip01 Neck"].head_local
        b, nb = neck_colour(body, "body", z.z - 0.12, z.z + 0.05); h, nh = neck_colour(donor, "head", z.z - 0.05, z.z + 0.06)
        print("I neck", name, [round(x, 2) for x in b], nb, [round(x, 2) for x in h], nh)
        if nb and nh:
            im = next(tex(m).image for m in body.data.materials if "body" in m.name); tint_image(im, [h[i] / b[i] for i in range(3)])
        drop_material(body, lambda m: "body" in m)
        for md in donor.modifiers:
            if md.type == "ARMATURE": md.object = arm
        donor.parent = arm; donor.matrix_parent_inverse = body.matrix_parent_inverse.copy(); donor.matrix_basis = body.matrix_basis.copy()
        bpy.data.objects.remove(arm2)
        bpy.ops.object.select_all(action="DESELECT"); donor.select_set(True); body.select_set(True)
        bpy.context.view_layer.objects.active = body; bpy.ops.object.join()
    if arm.animation_data: arm.animation_data_clear()
    for pb in arm.pose.bones: pb.matrix_basis = Matrix()
    bpy.context.view_layer.update()
    for m in body.data.materials:
        n = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        for l in list(n.inputs["Specular IOR Level"].links): m.node_tree.links.remove(l)
        n.inputs["Roughness"].default_value = 0.62 if "head" in m.name else 0.8
        if "opacity" in m.name: m.node_tree.links.new(tex(m).outputs["Alpha"], n.inputs["Alpha"])
    parts = dress(sp["wear"], sp, body, arm) if sp.get("wear") else []
    for o in [o for o in bpy.data.objects if o.type not in ("MESH", "ARMATURE") or (o.type == "MESH" and o is not body and o not in parts)]: bpy.data.objects.remove(o)
    lens = [bake(arm, k, v, sp.get("arms", {})) for k, v in sp["anims"].items()]
    for o in [o for o in bpy.data.objects if o is not arm and o is not body and o not in parts]: bpy.data.objects.remove(o)
    if sp.get("wear") == "hoplite": aim_arms(arm, parts)
    finish_images()
    tri = 0
    for o in [body] + parts: o.data.calc_loop_triangles(); tri += len(o.data.loop_triangles)
    bpy.context.scene.render.fps = 30
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", export_animation_mode="NLA_TRACKS", export_image_format="AUTO", export_yup=True, export_apply=False)
    print("I OK", name, "tris", tri, "frames", lens, "MB", round(os.path.getsize(f"{OUT}/{name}.glb") / 1e6, 2))
    preview(name, min(30, lens[0] // 2))
