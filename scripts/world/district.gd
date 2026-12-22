## Builds the first playable district procedurally: one street inspired by
## the walk from Ermou/Monastiraki towards the Acropolis, in two eras that
## share one coordinate system.
##
## Everything is authored here in code from primitives plus the procedural
## era_surface shader, so the prototype carries no third-party assets.
## Layout reference (metres, -Z points roughly south-east towards the Rock):
##   street            x in [-4.5, 4.5], z from +14 to -55
##   square / agora    z from -55 to -96
##   Acropolis rock    centre (10, -380), plateau at y = 54
extends Node3D

const T := preload("res://scripts/tokens.gd")
const M := preload("res://scripts/materials.gd")

const MODERN := 0.0
const CLASSICAL := 1.0
const SHARED := 0.5

const ELENI_POS := Vector3(1.2, 0.0, -14.0)
const HOROS_POS := Vector3(-3.9, 0.0, -26.0)
const MUSICIAN_POS := Vector3(2.8, 0.0, -21.0)
const ALTAR_POS := Vector3(0.0, 0.0, -3.0)
const PANELS_POS := Vector3(-13.6, 0.54, -28.0)
const WORKSHOP_POS := Vector3(8.0, 0.0, -23.0)
const HILL_CENTER := Vector3(10.0, 0.0, -380.0)
const HILL_TOP := 54.0
const PARTHENON_POS := Vector3(14.0, HILL_TOP + 6.0, -340.0)

var modern: Node3D
var classical: Node3D
var shared: Node3D

## Nodes the shader cannot dissolve (lights, labels, particles). They flip
## when the transition front passes their position.
var toggles: Array = []  # [{node, era, pos, energy}]
var flicker_lights: Array = []  # [{light, base, phase}]
var animated: Array = []  # [{node, kind, phase, base}]
var safe_anchors := {
	0: [Vector3(0, 0.05, 8), Vector3(0, 0.05, -40), Vector3(0, 0.05, -70)],
	1: [Vector3(0, 0.05, 8), Vector3(1.5, 0.05, -30), Vector3(0, 0.05, -70)],
}

var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _soft_tex: GradientTexture2D


func build() -> void:
	_rng.seed = 430
	modern = _layer("ModernAthens")
	classical = _layer("ClassicalAthens")
	shared = _layer("Shared")
	_build_shared()
	_build_modern()
	_build_classical()
	set_layer_visible(1, false)
	apply_toggles(Vector3.ZERO, 0.0, 0, 0)


func set_layer_visible(era: int, v: bool) -> void:
	(modern if era == 0 else classical).visible = v


func layer(era: int) -> Node3D:
	return modern if era == 0 else classical


## Mirrors the shader rule on the CPU for objects that cannot discard pixels.
func apply_toggles(origin: Vector3, radius: float, from_era: int, to_era: int) -> void:
	for t in toggles:
		var shown := to_era if t.pos.distance_to(origin) < radius else from_era
		var on: bool = absf(float(shown) - t.era) < 0.51
		var n: Node = t.node
		if n is Light3D:
			n.light_energy = t.energy if on else 0.0
			n.visible = on
		elif n is GPUParticles3D:
			n.emitting = on
			n.visible = on
		else:
			n.visible = on


func safe_anchor(era: int, near: Vector3) -> Vector3:
	var best: Vector3 = safe_anchors[era][0]
	for a in safe_anchors[era]:
		if a.distance_to(near) < best.distance_to(near):
			best = a
	return best


func _process(delta: float) -> void:
	_time += delta
	for f in flicker_lights:
		var l: Light3D = f.light
		if l.visible:
			var n := sin(_time * 9.0 + f.phase) * 0.5 + sin(_time * 23.0 + f.phase * 2.3) * 0.3 + sin(_time * 3.1 + f.phase) * 0.2
			l.light_energy = f.base * (0.82 + 0.18 * n)
	for a in animated:
		var node: Node3D = a.node
		if not node.is_visible_in_tree():
			continue
		match a.kind:
			"breathe":
				node.scale = Vector3.ONE * (1.0 + sin(_time * 1.6 + a.phase) * 0.012)
				node.rotation.y = a.base + sin(_time * 0.4 + a.phase) * 0.05
			"peck":
				node.rotation.x = maxf(0.0, sin(_time * 3.0 + a.phase)) * 0.7
			"sway":
				node.rotation.z = sin(_time * 0.9 + a.phase) * 0.035
			"strum":
				node.rotation.z = sin(_time * 2.2 + a.phase) * 0.06


# ---------------------------------------------------------------------------
# Primitive helpers
# ---------------------------------------------------------------------------

func _layer(n: String) -> Node3D:
	var l := Node3D.new()
	l.name = n
	add_child(l)
	return l


func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, layer_bit: int = 0, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	if layer_bit != 0:
		var s := BoxShape3D.new()
		s.size = size
		_collider(mi, s, layer_bit)
	return mi


func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, layer_bit: int = 0, segs: int = 16, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	if layer_bit != 0:
		var s := CylinderShape3D.new()
		s.radius = maxf(r_top, r_bot)
		s.height = h
		_collider(mi, s, layer_bit)
	return mi


func ball(parent: Node3D, r: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE, hemi: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r if hemi else r * 2.0
	sm.is_hemisphere = hemi
	sm.radial_segments = 20
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


func prism(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func _scatter(parent: Node3D, mesh: Mesh, xforms: Array, mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)


func _collider(owner_node: Node3D, shape: Shape3D, layer_bit: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer_bit
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	owner_node.add_child(body)


func _ramp(parent: Node3D, low: Vector3, high: Vector3, width_z: float, layer_bit: int) -> void:
	# Invisible walkable slope (CharacterBody3D does not climb steps).
	var run := Vector2(high.x - low.x, high.y - low.y)
	var body := StaticBody3D.new()
	body.collision_layer = layer_bit
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(run.length(), 0.06, width_z)
	cs.shape = s
	body.add_child(cs)
	body.position = (low + high) * 0.5 - Vector3(0, 0.03, 0)
	body.rotation.z = atan2(run.y, run.x)
	parent.add_child(body)


func label(parent: Node3D, text: String, pos: Vector3, yaw: float, era: float, color: Color, size: int = 64, px: float = 0.004, font: Font = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font if font != null else T.sans()
	l.font_size = size
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = pos
	l.rotation_degrees.y = yaw
	parent.add_child(l)
	_register_toggle(l, era)
	return l


func light(parent: Node3D, pos: Vector3, color: Color, energy: float, rng_m: float, era: float, flicker: bool) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng_m
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	parent.add_child(l)
	_register_toggle(l, era, energy)
	if flicker:
		flicker_lights.append({"light": l, "base": energy, "phase": _rng.randf() * 10.0})
	return l


func fire(parent: Node3D, pos: Vector3, s: float, era: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = int(40 * s)
	p.lifetime = 0.9
	p.position = pos
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.12 * s
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.5 * s
	pm.initial_velocity_max = 1.1 * s
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.75, 0.35, 1.0))
	g.set_color(1, Color(0.8, 0.2, 0.05, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	p.draw_pass_1 = _particle_quad(0.28 * s, 3.0)
	parent.add_child(p)
	_register_toggle(p, era)
	return p


func soft_texture() -> GradientTexture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_soft_tex = GradientTexture2D.new()
		_soft_tex.gradient = g
		_soft_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_tex.fill_from = Vector2(0.5, 0.5)
		_soft_tex.fill_to = Vector2(1.0, 0.5)
		_soft_tex.width = 64
		_soft_tex.height = 64
	return _soft_tex


func _particle_quad(sz: float, energy: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(sz, sz)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_texture()
	m.albedo_color = Color(energy, energy, energy, 1.0)
	q.material = m
	return q


func _register_toggle(n: Node3D, era: float, energy: float = 0.0) -> void:
	# District is in the tree while building, so global positions are final.
	toggles.append({"node": n, "era": era, "pos": n.global_position, "energy": energy})


func _animate(n: Node3D, kind: String) -> void:
	animated.append({"node": n, "kind": kind, "phase": _rng.randf() * TAU, "base": n.rotation.y})


# ---------------------------------------------------------------------------
# Shared: ground collision, bounds, the Rock, the olive tree, the cat
# ---------------------------------------------------------------------------

func _build_shared() -> void:
	var ground := StaticBody3D.new()
	ground.collision_layer = T.LAYER_SHARED
	ground.collision_mask = 0
	var gcs := CollisionShape3D.new()
	gcs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gcs)
	shared.add_child(ground)


	for b in [
		[Vector3(1, 8, 130), Vector3(-24.5, 4, -40)],
		[Vector3(1, 8, 130), Vector3(24.5, 4, -40)],
		[Vector3(50, 8, 1), Vector3(0, 4, 16.5)],
		[Vector3(50, 8, 1), Vector3(0, 4, -96.5)],
	]:
		var body := StaticBody3D.new()
		body.collision_layer = T.LAYER_SHARED
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = b[0]
		cs.shape = s
		body.add_child(cs)
		body.position = b[1]
		shared.add_child(body)


	# The Rock. Same limestone in both eras: steep sides, a flat top, the
	# circuit wall on the rim and a raised outcrop carrying the temple.
	var rock := M.make(SHARED, M.ROCK, Color("a99b86"), Color("7c6f5e"), 0.95)
	var rock_dark := M.make(SHARED, M.ROCK, Color("8e8170"), Color("62584b"), 0.95)
	var wall_stone := M.make(SHARED, M.PLASTER, Color("b7a98f"), Color("8f8270"), 0.95)
	var scrub := M.make(SHARED, M.FOLIAGE, Color("4f5a36"), Color("6d7448"), 0.9)
	cyl(shared, 70, 108, 56, HILL_CENTER + Vector3(0, HILL_TOP * 0.5 - 1.0, 0), rock, 0, 48)
	box(shared, Vector3(96, 6.0, 46), Vector3(PARTHENON_POS.x, HILL_TOP + 3.0, PARTHENON_POS.z), rock_dark)
	for i in 36:
		var a := TAU * i / 36.0
		var seg := Vector3(cos(a) * 68.5, HILL_TOP + 1.6, sin(a) * 68.5)
		box(shared, Vector3(2.4, 3.2, 12.6), HILL_CENTER + seg, wall_stone, 0, Vector3(0, -rad_to_deg(a), 0))
	for i in 7:
		var a := TAU * i / 7.0 + 0.5
		var r := 92.0 + _rng.randf_range(-6, 6)
		ball(shared, 16, HILL_CENTER + Vector3(cos(a) * r, 8 + _rng.randf_range(-3, 4), sin(a) * r), rock_dark, Vector3(1.5, 0.8, 1.1))
	for i in 22:
		var a := TAU * i / 22.0
		var r := 104.0 + _rng.randf_range(-6, 6)
		ball(shared, 7, HILL_CENTER + Vector3(cos(a) * r, 2, sin(a) * r), scrub, Vector3(1.6, 0.7, 1.2))
	# Ridge of Hymettus far behind, softened by aerial perspective.
	var mtn := M.make(SHARED, M.ROCK, Color("8f8a86"), Color("77736f"), 1.0)
	ball(shared, 400, Vector3(500, -250, -1300), mtn, Vector3(2.6, 1.0, 1.0))
	ball(shared, 300, Vector3(-700, -200, -1200), mtn, Vector3(2.0, 0.9, 1.0))

	# An old olive tree that stands in both eras: the player's anchor.
	_olive(shared, Vector3(3.3, 0, -8.5), SHARED)
	# A ginger cat on the same warm step in both centuries.
	_cat(shared, Vector3(-3.6, 0, -10.2), SHARED)


func _olive(parent: Node3D, pos: Vector3, era: float) -> void:
	var bark := M.make(era, M.WOOD, Color("5a4a3a"), Color("3d3229"), 0.95, 2.0)
	var leaf := M.make(era, M.FOLIAGE, Color("7d8a5a"), Color("a9b08a"), 0.85)
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	cyl(root, 0.16, 0.32, 1.4, Vector3(0, 0.7, 0), bark, T.LAYER_SHARED, 10, Vector3(0, 0, 8))
	cyl(root, 0.1, 0.17, 1.6, Vector3(-0.35, 1.9, 0.1), bark, 0, 8, Vector3(10, 0, 25))
	cyl(root, 0.09, 0.15, 1.5, Vector3(0.35, 1.9, -0.1), bark, 0, 8, Vector3(-12, 0, -22))
	ball(root, 1.0, Vector3(-0.8, 2.9, 0.2), leaf, Vector3(1.3, 0.75, 1.2))
	ball(root, 1.1, Vector3(0.7, 3.0, -0.2), leaf, Vector3(1.2, 0.7, 1.3))
	ball(root, 0.9, Vector3(0.0, 3.5, 0.3), leaf, Vector3(1.4, 0.6, 1.1))
	_animate(root, "sway")


func _cat(parent: Node3D, pos: Vector3, era: float) -> void:
	var fur := M.make(era, M.PAINT, Color("c9773a"), Color("a65e2a"), 0.9)
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = 70
	parent.add_child(root)
	ball(root, 0.17, Vector3(0, 0.17, 0), fur, Vector3(1.0, 0.85, 1.6))
	ball(root, 0.1, Vector3(0, 0.33, 0.22), fur)
	prism(root, Vector3(0.06, 0.07, 0.03), Vector3(-0.05, 0.43, 0.22), fur)
	prism(root, Vector3(0.06, 0.07, 0.03), Vector3(0.05, 0.43, 0.22), fur)
	cyl(root, 0.02, 0.03, 0.35, Vector3(0.1, 0.06, -0.3), fur, 0, 6, Vector3(80, 30, 0))
	_animate(root, "breathe")


# ---------------------------------------------------------------------------
# Present-day Athens
# ---------------------------------------------------------------------------

func _build_modern() -> void:
	var p := modern
	var pavers := M.make(MODERN, M.PAVERS, Color("d8d2c6"), Color("b9b2a6"), 0.55, 1.0)
	var square_pavers := M.make(MODERN, M.PAVERS, Color("cfc7b8"), Color("a69d8f"), 0.6, 0.8)
	var asphalt := M.make(MODERN, M.ASPHALT, Color("3b3a38"), Color(0, 0, 0, 0), 0.9)
	box(p, Vector3(700, 0.1, 700), Vector3(0, -0.07, 0), asphalt)
	box(p, Vector3(9.2, 0.1, 72), Vector3(0, -0.04, -20), pavers)
	box(p, Vector3(50, 0.1, 42), Vector3(0, -0.05, -76), square_pavers)

	# Facades. Palette: ochre, dusty rose, cream, faded blue-grey, lime white.
	var palettes := [
		[Color("d9b77e"), Color("b98e5a")], [Color("d8a99a"), Color("b47e6c")],
		[Color("e6dcc4"), Color("c2b494")], [Color("a9b3b4"), Color("85908f")],
		[Color("ece6d6"), Color("cbbf9f")], [Color("cf9a63"), Color("a8744a")],
	]
	var shop_names := ["ΚΑΦΕΝΕΙΟ", "ΧΑΛΚΩΜΑΤΑ", "ΑΡΤΟΠΟΙΕΙΟ", "ΒΙΒΛΙΑ", "ΣΑΝΔΑΛΙΑ", "ΜΕΖΕΔΟΠΩΛΕΙΟ", "ΚΟΣΜΗΜΑΤΑ", "ΚΑΒΑ"]
	var si := 0
	for side: int in [-1, 1]:
		var z := 14.0
		var idx := 0
		while z > -55.0:
			var w := _rng.randf_range(7.0, 10.5)
			if z - w < -55.0:
				w = z + 55.0
			if w < 3.0:
				break
			var zc := z - w * 0.5
			var pal: Array = palettes[(idx * 2 + (1 if side > 0 else 0)) % palettes.size()]
			var floors := _rng.randi_range(2, 5)
			var style := _rng.randi_range(0, 1)
			var sign_text: String = shop_names[si % shop_names.size()]
			# Eleni's old studio, shutters down, faces her chalk mark.
			var studio := side == 1 and zc < -9.0 and zc > -20.0
			if studio:
				sign_text = "ΦΩΤΟΓΡΑΦΕΙΟ  Ε. ΣΤΑΘΑΚΗ"
			_building(side, zc, w, floors, pal[0], pal[1], style, sign_text, studio)
			si += 1
			idx += 1
			z -= w

	# Square: low buildings framing the view to the Rock.
	for i in 5:
		var x := -22.0 + i * 11.0
		if absf(x) < 6.0:
			continue
		_square_block(Vector3(x, 0, -101), 10.0, 2)
	for sx in [-1, 1]:
		for i in 3:
			_side_block(sx, -62.0 - i * 12.0)

	_church(Vector3(-11.0, 0, -76.0))
	_kiosk(Vector3(3.2, 0, -4.5))
	_cafe(Vector3(-3.0, 0, -36.0))
	for z in [3.0, -30.0, -46.0]:
		_orange_tree(Vector3(3.6, 0, z))
	for z in [-18.0, -48.0]:
		_orange_tree(Vector3(-3.7, 0, z))
	_scooter(Vector3(3.7, 0, -11.0), 15)
	_scooter(Vector3(3.6, 0, -40.0), -10)
	_wall_lamps_modern()
	_square_lamps()
	_bench(Vector3(6, 0, -66), 0)
	_bench(Vector3(-4, 0, -84), 90)

	# People of today.
	_figure(p, MODERN, Vector3(-2.3, 0, -34.8), 200, Color("2f4a6b"), Color("c8a589"), "modern")
	_figure(p, MODERN, Vector3(-3.4, 0, -37.6), 20, Color("8b3a3a"), Color("a37b5d"), "modern")
	_figure(p, MODERN, Vector3(4.0, 0, -5.5), 270, Color("4d5a3a"), Color("b48d6e"), "modern")
	_figure(p, MODERN, Vector3(7.5, 0, -70), 160, Color("c9b28a"), Color("caa486"), "modern")
	_figure(p, MODERN, Vector3(-6.0, 0, -64), 30, Color("37343a"), Color("9e7356"), "modern")
	var musician := _figure(p, MODERN, MUSICIAN_POS, 250, Color("5b4636"), Color("b08463"), "modern")
	_bouzouki(musician)
	for i in 7:
		var pg := Node3D.new()
		pg.position = Vector3(_rng.randf_range(-6, 8), 0, _rng.randf_range(-62, -80))
		pg.rotation.y = _rng.randf() * TAU
		p.add_child(pg)
		var grey := M.make(MODERN, M.PAINT, Color("7d7f86"), Color(0, 0, 0, 0), 0.8)
		ball(pg, 0.09, Vector3(0, 0.1, 0), grey, Vector3(0.8, 0.8, 1.3))
		var head := ball(pg, 0.05, Vector3(0, 0.19, 0.1), grey)
		_animate(head, "peck")

	# Eleni's chalk mark.
	var chalk := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.38
	tm.outer_radius = 0.43
	tm.rings = 32
	tm.ring_segments = 6
	chalk.mesh = tm
	chalk.material_override = M.make(MODERN, M.PAINT, Color("f2efe6"), Color(0, 0, 0, 0), 1.0)
	chalk.position = ELENI_POS + Vector3(0, 0.012, 0)
	chalk.scale = Vector3(1, 0.04, 1)
	p.add_child(chalk)
	var num := label(p, "41", ELENI_POS + Vector3(0, 0.016, 0), 0, MODERN, Color("f2efe6"), 96, 0.004, T.serif_italic())
	num.rotation_degrees = Vector3(-90, 0, 0)

	# The boundary stone, worn into the pavement edge.
	var worn := M.make(MODERN, M.MARBLE, Color("b9b2a3"), Color("8d877b"), 0.9)
	box(p, Vector3(0.36, 0.48, 0.28), HOROS_POS + Vector3(0, 0.22, 0), worn, T.LAYER_MODERN, Vector3(0, 0, -4))
	label(p, "  ΟΡΟΣ", HOROS_POS + Vector3(0.19, 0.3, 0), 90, MODERN, Color(0.25, 0.22, 0.2, 0.45), 32, 0.0035, T.serif())

	# Distant present-day city.
	# Distant present-day city, batched into one MultiMesh per colour.
	var whites := [Color("ece7dc"), Color("e2dacb"), Color("d6cfc2"), Color("efe9df")]
	var groups := [[], [], [], []]
	var count := 0
	while count < 320:
		var x := _rng.randf_range(-380, 380)
		var z := _rng.randf_range(-560, 160)
		if _reserved(x, z):
			continue
		var w := _rng.randf_range(10, 22)
		var h := _rng.randf_range(8, 19)
		groups[count % 4].append(Transform3D(Basis.from_scale(Vector3(w, h, _rng.randf_range(10, 20))), Vector3(x, h * 0.5, z)))
		count += 1
	var unit := BoxMesh.new()
	for g in 4:
		_scatter(p, unit, groups[g], M.make(MODERN, M.PLASTER, whites[g], Color("c9bfae"), 0.9))


func _reserved(x: float, z: float) -> bool:
	if x > -32 and x < 32 and z > -108 and z < 24:
		return true
	return Vector2(x - HILL_CENTER.x, z - HILL_CENTER.z).length() < 125.0


func _building(side: int, zc: float, w: float, floors: int, wall: Color, accent: Color, style: int, sign_text: String, studio: bool) -> void:
	var p := modern
	var depth := 10.0
	var fh := 3.3
	var h := floors * fh + 0.9
	var fx := side * 4.5  # facade plane
	var out := -side  # direction towards the street
	var wall_m := M.make(MODERN, M.PLASTER, wall, wall.darkened(0.18).lerp(Color("a3876c"), 0.5))
	var trim := M.make(MODERN, M.PLASTER, wall.lightened(0.25), wall, 0.8)
	var dark := M.make(MODERN, M.GLASS, Color("1e2427"), Color(0, 0, 0, 0), 0.1)
	var lit := M.make(MODERN, M.GLASS, Color("3a2c1f"), Color(0, 0, 0, 0), 0.2, 1.0, Color("ffb46a"), 0.9)
	var shutter_cols := [Color("4f6b55"), Color("5d6f7d"), Color("7a4a35"), Color("6b6a4f")]
	var shutter := M.make(MODERN, M.WOOD, shutter_cols[absi(int(zc)) % 4], shutter_cols[absi(int(zc)) % 4].darkened(0.3), 0.8, 2.0)
	var iron := M.make(MODERN, M.RAILING, Color("2a2a2a"), Color("6b4a32"), 0.6, 1.0, Color.BLACK, 0.0, 0.6)
	var marble := M.make(MODERN, M.MARBLE, Color("e7e3da"), Color("bdb7ab"), 0.5)

	box(p, Vector3(depth, h, w - 0.05), Vector3(fx + side * depth * 0.5, h * 0.5, zc), wall_m, T.LAYER_MODERN)
	# Plinth and floor cornices.
	box(p, Vector3(0.12, 0.45, w), Vector3(fx + out * 0.06, 0.22, zc), marble)
	for f in range(1, floors):
		box(p, Vector3(0.2, 0.16, w), Vector3(fx + out * 0.1, f * fh, zc), trim)
	box(p, Vector3(0.45, 0.35, w + 0.1), Vector3(fx + out * 0.22, h - 0.2, zc), trim)

	# Ground floor shopfront.
	var shop_w := w - 1.8
	if studio:
		var roll := M.make(MODERN, M.METAL, Color("8c8c86"), Color("7b5a3d"), 0.6, 1.0, Color.BLACK, 0.0, 0.5)
		box(p, Vector3(0.08, 2.7, shop_w), Vector3(fx + out * 0.04, 1.45, zc), roll)
	else:
		var shop_lit := M.make(MODERN, M.GLASS, Color("2a2018"), Color(0, 0, 0, 0), 0.15, 1.0, Color("ffb46a"), 0.12)
		box(p, Vector3(0.06, 2.6, shop_w), Vector3(fx + out * 0.03, 1.45, zc), shop_lit if _rng.randf() < 0.6 else dark)
		var frame_m := M.make(MODERN, M.PAINT, Color("2b2622"), Color(0, 0, 0, 0), 0.6)
		var mz := zc - shop_w * 0.5
		while mz <= zc + shop_w * 0.5 + 0.01:
			box(p, Vector3(0.1, 2.7, 0.08), Vector3(fx + out * 0.06, 1.45, mz), frame_m)
			mz += shop_w / maxf(1.0, roundf(shop_w / 1.6))
		box(p, Vector3(0.1, 0.08, shop_w), Vector3(fx + out * 0.06, 2.1, zc), frame_m)
		var canvas_cols := [[Color("b4532a"), Color("e9e0cc")], [Color("2e5e7e"), Color("e9e0cc")], [Color("6b7041"), Color("e2d6b8")]]
		var cc: Array = canvas_cols[_rng.randi() % 3]
		box(p, Vector3(1.5, 0.05, shop_w), Vector3(fx + out * 0.72, 3.0, zc), M.make(MODERN, M.STRIPES, cc[0], cc[1], 0.9, 2.2), 0, Vector3(0, 0, side * 14.0))
	box(p, Vector3(0.1, 0.55, shop_w * 0.7), Vector3(fx + out * 0.06, 3.45, zc), M.make(MODERN, M.PAINT, Color("1f2a2e"), Color(0, 0, 0, 0), 0.6))
	label(p, sign_text, Vector3(fx + out * 0.12, 3.45, zc), 90.0 if side < 0 else -90.0, MODERN, Color("efe1c0"), 54, 0.0042, T.serif())

	# Upper floors: windows, shutters, balconies, life.
	var n := maxi(1, int(w / 2.5))
	var spacing := w / n
	for f in range(1, floors):
		var y := f * fh + 1.55
		var balcony := _rng.randf() < 0.55
		if balcony:
			var bw := w - 1.0
			box(p, Vector3(1.0, 0.12, bw), Vector3(fx + out * 0.5, f * fh + 0.12, zc), marble)
			box(p, Vector3(0.03, 0.9, bw), Vector3(fx + out * 0.98, f * fh + 0.63, zc), iron)
			if _rng.randf() < 0.5:
				_bougainvillea(Vector3(fx + out * 0.7, f * fh + 0.9, zc + bw * 0.5 - 0.6), side)
			if _rng.randf() < 0.35:
				_laundry(Vector3(fx + out * 0.8, f * fh + 1.9, zc), bw)
			for k in 2:
				var pot := M.make(MODERN, M.PAINT, Color("b5683c"), Color(0, 0, 0, 0), 0.9)
				cyl(p, 0.16, 0.12, 0.3, Vector3(fx + out * 0.75, f * fh + 0.33, zc - bw * 0.3 + k * 0.5), pot, 0, 10)
				ball(p, 0.2, Vector3(fx + out * 0.75, f * fh + 0.6, zc - bw * 0.3 + k * 0.5), M.make(MODERN, M.FOLIAGE, Color("4f6b3a"), Color("75944e")))
		for i in n:
			var wz := zc - w * 0.5 + (i + 0.5) * spacing
			var is_lit := _rng.randf() < 0.22
			box(p, Vector3(0.06, 1.8, 0.95), Vector3(fx + out * 0.02, y, wz), lit if is_lit else dark)
			box(p, Vector3(0.16, 0.12, 1.2), Vector3(fx + out * 0.08, y + 0.98, wz), trim)
			if style == 0:
				prism(p, Vector3(1.3, 0.3, 0.14), Vector3(fx + out * 0.08, y + 1.2, wz), trim, Vector3(0, 90, 0))
			if _rng.randf() < 0.3:
				box(p, Vector3(0.05, 1.8, 0.95), Vector3(fx + out * 0.05, y, wz), shutter)
			else:
				box(p, Vector3(0.05, 1.8, 0.47), Vector3(fx + out * 0.04, y, wz - 0.74), shutter)
				box(p, Vector3(0.05, 1.8, 0.47), Vector3(fx + out * 0.04, y, wz + 0.74), shutter)

	# Roofline.
	if style == 0:
		var tiles := M.make(MODERN, M.TILES, Color("b4532a"), Color("7a6a4a"), 0.85, 1.0)
		prism(p, Vector3(depth - 1.0, 2.0, w - 0.4), Vector3(fx + side * depth * 0.5, h + 1.0, zc), tiles)
	else:
		var metal := M.make(MODERN, M.METAL, Color("9a9a96"), Color("7a5a3a"), 0.5, 1.0, Color.BLACK, 0.0, 0.7)
		box(p, Vector3(0.05, 1.0, w), Vector3(fx + side * 0.3, h + 0.5, zc), iron)
		for k in 2:
			cyl(p, 0.025, 0.025, 2.5, Vector3(fx + side * (2.0 + k * 3.0), h + 1.25, zc + k * 1.5), metal, 0, 6)
			box(p, Vector3(1.2, 0.04, 0.04), Vector3(fx + side * (2.0 + k * 3.0), h + 2.2, zc + k * 1.5), metal)
		cyl(p, 0.3, 0.3, 1.6, Vector3(fx + side * 6.0, h + 0.7, zc), metal, 0, 12, Vector3(90, 0, 0))
		box(p, Vector3(1.0, 0.05, 1.6), Vector3(fx + side * 7.2, h + 0.5, zc), M.make(MODERN, M.GLASS, Color("26323a"), Color(0, 0, 0, 0), 0.1), 0, Vector3(0, 0, side * 35.0))


func _square_block(pos: Vector3, w: float, floors: int) -> void:
	var h := floors * 3.3 + 0.8
	var wall := M.make(MODERN, M.PLASTER, Color("e2cfa8"), Color("b9996e"))
	var dark := M.make(MODERN, M.GLASS, Color("1e2427"), Color(0, 0, 0, 0), 0.1)
	box(modern, Vector3(w, h, 8), pos + Vector3(0, h * 0.5, 0), wall, T.LAYER_MODERN)
	for f in floors:
		for i in 3:
			box(modern, Vector3(1.0, 1.6, 0.06), pos + Vector3(-w * 0.33 + i * w * 0.33, f * 3.3 + 1.7, 4.02), dark)


func _side_block(sx: int, z: float) -> void:
	var h := 3 * 3.3 + 0.8
	var wall := M.make(MODERN, M.PLASTER, Color("d6b88f") if z > -70 else Color("cdb9a8"), Color("a88d6b"))
	var dark := M.make(MODERN, M.GLASS, Color("1e2427"), Color(0, 0, 0, 0), 0.1)
	box(modern, Vector3(8, h, 11.5), Vector3(sx * 29.0, h * 0.5, z), wall, T.LAYER_MODERN)
	for f in 3:
		for i in 3:
			box(modern, Vector3(0.06, 1.6, 1.0), Vector3(sx * 25.0 - sx * 0.02, f * 3.3 + 1.7, z - 3.5 + i * 3.5), dark)


func _church(pos: Vector3) -> void:
	# Small cross-in-square church: a Byzantine layer that 430 BCE never saw.
	var stone := M.make(MODERN, M.PLASTER, Color("c7a585"), Color("9c6b4e"), 0.95)
	var tiles := M.make(MODERN, M.TILES, Color("a94f2a"), Color("6d5e45"), 0.85, 1.4)
	var p := modern
	box(p, Vector3(7, 5.5, 10), pos + Vector3(0, 2.75, 0), stone, T.LAYER_MODERN)
	prism(p, Vector3(7.4, 1.6, 10.4), pos + Vector3(0, 6.3, 0), tiles)
	cyl(p, 1.8, 1.8, 2.2, pos + Vector3(0, 7.4, 0), stone, 0, 16)
	ball(p, 1.9, pos + Vector3(0, 8.5, 0), tiles, Vector3.ONE, true)
	box(p, Vector3(1.6, 4.0, 1.6), pos + Vector3(2.4, 7.5, 4.2), stone)
	cyl(p, 0.04, 0.04, 0.9, pos + Vector3(0, 10.8, 0), M.make(MODERN, M.METAL, Color("c9a04a"), Color(0, 0, 0, 0), 0.4, 1.0, Color.BLACK, 0.0, 0.9), 0, 6)
	var doorm := M.make(MODERN, M.WOOD, Color("4a2e1f"), Color("2c1b12"), 0.8, 3.0)
	box(p, Vector3(0.1, 2.4, 1.4), pos + Vector3(3.55, 1.2, 0), doorm)


func _kiosk(pos: Vector3) -> void:
	var p := modern
	var green := M.make(MODERN, M.PAINT, Color("3f5f48"), Color(0, 0, 0, 0), 0.6)
	box(p, Vector3(1.4, 2.3, 1.7), pos + Vector3(0, 1.15, 0), green, T.LAYER_MODERN)
	box(p, Vector3(1.9, 0.08, 2.2), pos + Vector3(0, 2.4, 0), M.make(MODERN, M.METAL, Color("c9c2b0"), Color(0, 0, 0, 0), 0.5))
	var cols := [Color("c43d3d"), Color("e8c547"), Color("3c6fb0"), Color("f1efe9"), Color("2f8f6b")]
	for i in 12:
		box(p, Vector3(0.03, 0.28, 0.2), pos + Vector3(-0.72, 0.9 + (i / 4) * 0.33, -0.5 + (i % 4) * 0.33), M.make(MODERN, M.PAINT, cols[i % cols.size()], Color(0, 0, 0, 0), 0.5))
	label(p, "ΤΥΠΟΣ", pos + Vector3(-0.72, 2.1, 0), -90, MODERN, Color("f1e6c8"), 48, 0.004)


func _cafe(pos: Vector3) -> void:
	var p := modern
	var metal := M.make(MODERN, M.METAL, Color("3c3a37"), Color(0, 0, 0, 0), 0.5, 1.0, Color.BLACK, 0.0, 0.6)
	var top := M.make(MODERN, M.MARBLE, Color("ebe7df"), Color("c8c2b6"), 0.4)
	var chair := M.make(MODERN, M.WOOD, Color("6b4a32"), Color("4b3223"), 0.8, 3.0)
	var umbrella := M.make(MODERN, M.PAINT, Color("ece3cf"), Color(0, 0, 0, 0), 0.9)
	for i in 3:
		var c := pos + Vector3(0.6 * (i % 2), 0, -i * 2.6)
		cyl(p, 0.35, 0.35, 0.04, c + Vector3(0, 0.74, 0), top, 0, 16)
		cyl(p, 0.03, 0.03, 0.72, c + Vector3(0, 0.36, 0), metal, T.LAYER_MODERN, 6)
		for k in 2:
			var cz := c + Vector3(0, 0, -0.6 if k == 0 else 0.6)
			box(p, Vector3(0.42, 0.04, 0.42), cz + Vector3(0, 0.45, 0), chair)
			box(p, Vector3(0.42, 0.45, 0.04), cz + Vector3(0, 0.7, (-0.21 if k == 0 else 0.21)), chair)
		# Coffee cups and a glass of water.
		cyl(p, 0.04, 0.035, 0.07, c + Vector3(0.1, 0.8, 0.05), top, 0, 8)
		cyl(p, 0.035, 0.03, 0.12, c + Vector3(-0.12, 0.82, -0.05), M.make(MODERN, M.GLASS, Color("9fb8c0"), Color(0, 0, 0, 0), 0.05), 0, 8)
	cyl(p, 0.025, 0.025, 2.4, pos + Vector3(0.3, 1.2, -2.6), metal, 0, 6)
	cyl(p, 0.0, 1.6, 0.5, pos + Vector3(0.3, 2.45, -2.6), umbrella, 0, 16)


func _orange_tree(pos: Vector3) -> void:
	var p := modern
	var planter := M.make(MODERN, M.MARBLE, Color("d9d3c7"), Color("aaa396"), 0.7)
	var bark := M.make(MODERN, M.WOOD, Color("4a3b2d"), Color("2f251c"), 0.95, 2.0)
	var leaf := M.make(MODERN, M.FOLIAGE, Color("2f4a26"), Color("4c6b33"), 0.85)
	var fruit := M.make(MODERN, M.PAINT, Color("e8892a"), Color(0, 0, 0, 0), 0.6)
	box(p, Vector3(1.0, 0.45, 1.0), pos + Vector3(0, 0.22, 0), planter, T.LAYER_MODERN)
	cyl(p, 0.07, 0.1, 1.7, pos + Vector3(0, 1.2, 0), bark, 0, 8)
	var crown := ball(p, 1.05, pos + Vector3(0, 2.6, 0), leaf, Vector3(1.0, 0.9, 1.0))
	_animate(crown, "sway")
	for i in 7:
		var a := TAU * i / 7.0
		ball(p, 0.07, pos + Vector3(cos(a) * 0.85, 2.4 + sin(i * 1.7) * 0.4, sin(a) * 0.85), fruit)


func _scooter(pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw
	modern.add_child(root)
	var body := M.make(MODERN, M.PAINT, Color("9e2f2b"), Color(0, 0, 0, 0), 0.35, 1.0, Color.BLACK, 0.0, 0.3)
	var tyre := M.make(MODERN, M.PAINT, Color("1c1c1c"), Color(0, 0, 0, 0), 0.9)
	var seat := M.make(MODERN, M.PAINT, Color("2b2420"), Color(0, 0, 0, 0), 0.7)
	box(root, Vector3(0.36, 0.5, 1.1), Vector3(0, 0.5, 0), body, T.LAYER_MODERN)
	box(root, Vector3(0.3, 0.12, 0.6), Vector3(0, 0.82, -0.15), seat)
	box(root, Vector3(0.12, 0.8, 0.12), Vector3(0, 0.75, 0.55), body, 0, Vector3(-15, 0, 0))
	box(root, Vector3(0.6, 0.05, 0.05), Vector3(0, 1.15, 0.65), tyre)
	cyl(root, 0.22, 0.22, 0.1, Vector3(0, 0.22, 0.6), tyre, 0, 14, Vector3(0, 0, 90))
	cyl(root, 0.22, 0.22, 0.1, Vector3(0, 0.22, -0.55), tyre, 0, 14, Vector3(0, 0, 90))


func _bench(pos: Vector3, yaw: float) -> void:
	var wood := M.make(MODERN, M.WOOD, Color("8a6a48"), Color("5e4630"), 0.8, 3.0)
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw
	modern.add_child(root)
	box(root, Vector3(1.8, 0.06, 0.45), Vector3(0, 0.45, 0), wood, T.LAYER_MODERN)
	box(root, Vector3(1.8, 0.4, 0.05), Vector3(0, 0.7, -0.22), wood)


func _bougainvillea(pos: Vector3, side: int) -> void:
	var bloom := M.make(MODERN, M.FOLIAGE, Color("b0246a"), Color("d6438a"), 0.8)
	var leaf := M.make(MODERN, M.FOLIAGE, Color("35532c"), Color("4f6e35"), 0.85)
	for i in 6:
		var o := Vector3(-side * _rng.randf_range(0.0, 0.3), _rng.randf_range(-1.2, 0.3), _rng.randf_range(-0.8, 0.8))
		ball(modern, _rng.randf_range(0.22, 0.42), pos + o, bloom if i % 3 != 0 else leaf, Vector3(0.7, 1.0, 1.0))


func _laundry(pos: Vector3, span: float) -> void:
	var cols := [Color("f1efe9"), Color("6f8fb8"), Color("d9a441"), Color("c75b4a")]
	cyl(modern, 0.006, 0.006, span - 0.4, pos, M.make(MODERN, M.PAINT, Color("dddddd"), Color(0, 0, 0, 0)), 0, 4, Vector3(90, 0, 0))
	for i in 4:
		box(modern, Vector3(0.02, _rng.randf_range(0.4, 0.7), _rng.randf_range(0.3, 0.6)), pos + Vector3(0, -0.3, -span * 0.3 + i * span * 0.18), M.make(MODERN, M.PAINT, cols[i], Color(0, 0, 0, 0), 0.95))


func _wall_lamps_modern() -> void:
	var metal := M.make(MODERN, M.METAL, Color("2b2a28"), Color(0, 0, 0, 0), 0.5, 1.0, Color.BLACK, 0.0, 0.6)
	var glow := M.make(MODERN, M.GLASS, Color("fff0d0"), Color(0, 0, 0, 0), 0.3, 1.0, Color("ffd9a8"), 3.0)
	var zs := [6.0, -8.0, -22.0, -36.0, -50.0]
	for i in zs.size():
		var side := -1 if i % 2 == 0 else 1
		var pos := Vector3(side * 4.1, 4.2, zs[i])
		box(modern, Vector3(0.5, 0.05, 0.05), pos + Vector3(side * 0.2, 0.3, 0), metal)
		box(modern, Vector3(0.22, 0.34, 0.22), pos, glow)
		light(modern, pos + Vector3(-side * 0.3, -0.2, 0), Color("ffd9a8"), 1.5, 10.0, MODERN, false)


func _square_lamps() -> void:
	var metal := M.make(MODERN, M.METAL, Color("2b2a28"), Color(0, 0, 0, 0), 0.5, 1.0, Color.BLACK, 0.0, 0.6)
	var glow := M.make(MODERN, M.GLASS, Color("fff0d0"), Color(0, 0, 0, 0), 0.3, 1.0, Color("ffd9a8"), 3.0)
	for pos in [Vector3(-8, 0, -60), Vector3(9, 0, -62), Vector3(-2, 0, -88), Vector3(12, 0, -86)]:
		cyl(modern, 0.06, 0.09, 4.2, pos + Vector3(0, 2.1, 0), metal, T.LAYER_MODERN, 8)
		ball(modern, 0.22, pos + Vector3(0, 4.35, 0), glow)
		light(modern, pos + Vector3(0, 4.0, 0), Color("ffd9a8"), 1.8, 12.0, MODERN, false)


# ---------------------------------------------------------------------------
# Classical Athens, c. 430 BCE
# ---------------------------------------------------------------------------

func _build_classical() -> void:
	var p := classical
	var earth := M.make(CLASSICAL, M.EARTH, Color("9e7d57"), Color("7b5f41"), 0.95, 1.0)
	var way := M.make(CLASSICAL, M.EARTH, Color("bba07a"), Color("8f7659"), 0.95, 1.0)
	box(p, Vector3(700, 0.1, 700), Vector3(0, -0.07, 0), earth)
	box(p, Vector3(8.5, 0.1, 140), Vector3(0.8, -0.045, -40), way, 0, Vector3(0, 5, 0))

	_stoa()
	_altar_enclosure()
	_classical_houses()
	_workshop(WORKSHOP_POS)

	# Boundary stone, crisp and newly cut.
	var fresh := M.make(CLASSICAL, M.MARBLE, Color("eee8db"), Color("cfc6b4"), 0.6)
	box(p, Vector3(0.38, 1.0, 0.28), HOROS_POS + Vector3(0, 0.5, 0), fresh, T.LAYER_CLASSICAL)
	label(p, "ΗΟΡΟΣ\nΕΙΜΙ\nΤΕΣ\nΑΓΟΡΑΣ", HOROS_POS + Vector3(0.195, 0.6, 0), 90, CLASSICAL, Color(0.24, 0.17, 0.12, 0.95), 36, 0.0032, T.serif())

	# Herms along the Way.
	for z in [-9.0, -44.0, -58.0]:
		_herm(Vector3(-4.2 if z != -58.0 else 3.5, 0, z))

	# Plane trees of the Agora and cypresses at its edges.
	for pos in [Vector3(-9, 0, -64), Vector3(8, 0, -70), Vector3(-3, 0, -86), Vector3(14, 0, -88)]:
		_plane_tree(pos)
	for pos in [Vector3(-20, 0, -60), Vector3(20, 0, -92), Vector3(-18, 0, -92)]:
		var c := ball(p, 1.0, pos + Vector3(0, 4.0, 0), M.make(CLASSICAL, M.FOLIAGE, Color("2c3d25"), Color("3f5530"), 0.9), Vector3(0.9, 4.0, 0.9))
		_animate(c, "sway")

	# Market stalls in the open Agora.
	_stall(Vector3(5.5, 0, -62), 0)
	_stall(Vector3(-6.0, 0, -76), 90)
	_stall(Vector3(9.0, 0, -80), -20)

	# Torches on house walls, fire in braziers.
	for z in [4.0, -16.0, -36.0, -50.0]:
		var tp := Vector3(5.45, 2.6, z)
		cyl(p, 0.04, 0.03, 0.6, tp, M.make(CLASSICAL, M.WOOD, Color("4a3424"), Color(0, 0, 0, 0), 0.9), 0, 6, Vector3(0, 0, 30))
		fire(p, tp + Vector3(-0.15, 0.32, 0), 0.6, CLASSICAL)
		light(p, tp + Vector3(-0.4, 0.4, 0), Color("ff9d4a"), 1.6, 8.0, CLASSICAL, true)

	# People of 430 BCE.
	var lyre_player := _figure(p, CLASSICAL, MUSICIAN_POS, 250, Color("d9ccb0"), Color("b08463"), "classical")
	_lyre(lyre_player)
	_figure(p, CLASSICAL, Vector3(-8.2, 0.54, -24.0), 100, Color("e8dfcb"), Color("a8805f"), "classical")
	_figure(p, CLASSICAL, Vector3(-7.4, 0.54, -25.1), 290, Color("8a5a3c"), Color("9c7356"), "classical")
	_figure(p, CLASSICAL, Vector3(4.6, 0, -61.5), 180, Color("b9884a"), Color("a37b5d"), "classical")
	_figure(p, CLASSICAL, Vector3(-2.0, 0, -70.0), 40, Color("e3d7bc"), Color("b48d6e"), "classical")
	var carrier := _figure(p, CLASSICAL, Vector3(3.6, 0, 2.0), 200, Color("9a4b38"), Color("b48d6e"), "classical")
	var hydria := M.make(CLASSICAL, M.PAINT, Color("2a2420"), Color(0, 0, 0, 0), 0.5)
	ball(carrier, 0.17, Vector3(0, 1.92, 0), hydria, Vector3(1.0, 1.2, 1.0))

	# Distant ancient city: low houses with tiled roofs (two MultiMeshes).
	var walls := []
	var roofs := []
	while walls.size() < 220:
		var x := _rng.randf_range(-340, 340)
		var z := _rng.randf_range(-540, 140)
		if _reserved(x, z):
			continue
		var w := _rng.randf_range(6, 12)
		var h := _rng.randf_range(3.5, 6.0)
		var d := _rng.randf_range(6, 11)
		var yaw := Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3))
		walls.append(Transform3D(yaw * Basis.from_scale(Vector3(w, h, d)), Vector3(x, h * 0.5, z)))
		roofs.append(Transform3D(yaw * Basis.from_scale(Vector3(w + 0.6, 1.6, d + 0.4)), Vector3(x, h + 0.8, z)))
	_scatter(p, BoxMesh.new(), walls, M.make(CLASSICAL, M.PLASTER, Color("d5c4a3"), Color("a88c66"), 0.95))
	_scatter(p, PrismMesh.new(), roofs, M.make(CLASSICAL, M.TILES, Color("b05a32"), Color("7a6a4a"), 0.9, 0.6))

	_parthenon(PARTHENON_POS)
	_promachos(Vector3(-30, HILL_TOP, -336))


func _stoa() -> void:
	# A Doric stoa on the north side of the Agora, in the spirit of the
	# Stoa Poikile (RECONSTRUCTED form, FICTIONAL exact placement).
	var p := classical
	var z0 := -5.0
	var z1 := -53.0
	var zc := (z0 + z1) * 0.5
	var length := z0 - z1
	var poros := M.make(CLASSICAL, M.MARBLE, Color("e6dcc6"), Color("c4b494"), 0.7)
	var column := M.make(CLASSICAL, M.FLUTES, Color("ece3cf"), Color("cdbb98"), 0.6)
	var blue := M.make(CLASSICAL, M.PAINT, Color("1f3550"), Color(0, 0, 0, 0), 0.6)
	var red := M.make(CLASSICAL, M.PAINT, Color("9a3523"), Color(0, 0, 0, 0), 0.6)
	var tiles := M.make(CLASSICAL, M.TILES, Color("b45a30"), Color("7d6a4a"), 0.85, 1.0)
	var wall := M.make(CLASSICAL, M.PLASTER, Color("d9c7a4"), Color("b89f78"), 0.9)

	# Three steps (visual) and the walkable platform with a ramp (collision).
	box(p, Vector3(10.4, 0.18, length + 1.2), Vector3(-9.6, 0.09, zc), poros)
	box(p, Vector3(10.0, 0.36, length + 0.8), Vector3(-9.8, 0.18, zc), poros)
	box(p, Vector3(9.6, 0.54, length + 0.4), Vector3(-10.0, 0.27, zc), poros)
	var plat := StaticBody3D.new()
	plat.collision_layer = T.LAYER_CLASSICAL
	plat.collision_mask = 0
	var pcs := CollisionShape3D.new()
	var ps := BoxShape3D.new()
	ps.size = Vector3(9.6, 0.54, length + 0.4)
	pcs.shape = ps
	plat.add_child(pcs)
	plat.position = Vector3(-10.0, 0.27, zc)
	p.add_child(plat)
	_ramp(p, Vector3(-4.4, 0.0, zc), Vector3(-5.2, 0.54, zc), length, T.LAYER_CLASSICAL)

	# Outer Doric colonnade.
	var y0 := 0.54
	var col_h := 5.0
	var z := z0 - 1.3
	while z > z1 + 1.0:
		cyl(p, 0.42, 0.52, col_h, Vector3(-6.0, y0 + col_h * 0.5, z), column, T.LAYER_CLASSICAL, 20)
		cyl(p, 0.64, 0.44, 0.3, Vector3(-6.0, y0 + col_h + 0.15, z), poros, 0, 20)
		box(p, Vector3(1.32, 0.22, 1.32), Vector3(-6.0, y0 + col_h + 0.41, z), poros)
		z -= 2.6
	var top := y0 + col_h + 0.52
	# Inner colonnade.
	z = z0 - 3.9
	while z > z1 + 1.0:
		cyl(p, 0.3, 0.34, top - y0, Vector3(-10.2, y0 + (top - y0) * 0.5, z), poros, T.LAYER_CLASSICAL, 16)
		z -= 5.2

	# Entablature with its paint: architrave, red taenia, triglyph frieze, cornice.
	box(p, Vector3(1.3, 0.85, length), Vector3(-6.0, top + 0.425, zc), poros)
	box(p, Vector3(1.36, 0.1, length), Vector3(-6.0, top + 0.9, zc), red)
	box(p, Vector3(1.26, 0.8, length), Vector3(-6.0, top + 1.35, zc), M.make(CLASSICAL, M.PAINT, Color("e8ddc5"), Color(0, 0, 0, 0), 0.7))
	var tz := z0 - 1.3
	while tz > z1 + 0.5:
		box(p, Vector3(0.06, 0.8, 0.5), Vector3(-5.34, top + 1.35, tz), blue)
		box(p, Vector3(0.04, 0.72, 0.8), Vector3(-5.35, top + 1.33, tz - 1.3 * 0.5), red)
		tz -= 1.3
	box(p, Vector3(1.8, 0.3, length + 0.6), Vector3(-6.1, top + 1.9, zc), poros)
	box(p, Vector3(1.82, 0.08, length + 0.62), Vector3(-6.1, top + 1.78, zc), blue)
	prism(p, Vector3(10.8, 1.9, length + 0.8), Vector3(-10.0, top + 2.0 + 0.95, zc), tiles)

	# Back wall with painted panels, end walls.
	box(p, Vector3(0.6, top + 2.0 - y0, length + 0.4), Vector3(-14.5, y0 + (top + 2.0 - y0) * 0.5, zc), wall, T.LAYER_CLASSICAL)
	for zz in [z0 - 0.2, z1 + 0.2]:
		box(p, Vector3(8.4, top + 2.0 - y0, 0.5), Vector3(-10.4, y0 + (top + 2.0 - y0) * 0.5, zz), wall, T.LAYER_CLASSICAL)
	var frame := M.make(CLASSICAL, M.WOOD, Color("5a3b26"), Color("3b2619"), 0.8)
	var palette := [Color("a5442c"), Color("1f3550"), Color("c99a4b"), Color("3a3027"), Color("6d7a5a")]
	var pz := -10.0
	var k := 0
	while pz > -50.0:
		box(p, Vector3(0.06, 2.4, 4.0), Vector3(-14.17, 2.9, pz), frame)
		box(p, Vector3(0.04, 2.2, 3.8), Vector3(-14.13, 2.9, pz), M.make(CLASSICAL, M.PAINT, Color("d8c39a"), Color(0, 0, 0, 0), 0.9))
		for f in 4:
			var c: Color = palette[(k + f) % palette.size()]
			var fh := _rng.randf_range(0.9, 1.5)
			box(p, Vector3(0.02, fh, 0.32), Vector3(-14.1, 2.2 + fh * 0.5, pz - 1.3 + f * 0.85), M.make(CLASSICAL, M.PAINT, c, Color(0, 0, 0, 0), 0.9))
			box(p, Vector3(0.02, 0.24, 0.24), Vector3(-14.1, 2.2 + fh + 0.14, pz - 1.3 + f * 0.85), M.make(CLASSICAL, M.PAINT, Color("b08463"), Color(0, 0, 0, 0), 0.9))
		pz -= 8.0
		k += 1

	# Hanging oil lamps inside the stoa.
	for lz in [-12.0, -26.0, -40.0]:
		ball(p, 0.12, Vector3(-9.0, 4.2, lz), M.make(CLASSICAL, M.PAINT, Color("8a6a3c"), Color(0, 0, 0, 0), 0.5, 1.0, Color("ffb060"), 2.0))
		light(p, Vector3(-9.0, 4.0, lz), Color("ffa24f"), 1.3, 9.0, CLASSICAL, true)


func _altar_enclosure() -> void:
	# Altar of the Twelve Gods: DOCUMENTED existence; form RECONSTRUCTED;
	# placement on this street FICTIONAL.
	var p := classical
	var c := ALTAR_POS
	var stone := M.make(CLASSICAL, M.MARBLE, Color("e9e1cf"), Color("c3b697"), 0.7)
	var coping := M.make(CLASSICAL, M.MARBLE, Color("f1ebdd"), Color("d3c7ac"), 0.6)
	# 5 x 5 m parapet enclosure centred on the altar, open on the Way's axis.
	for sx: float in [-1.0, 1.0]:
		box(p, Vector3(0.35, 1.05, 5.0), c + Vector3(sx * 2.5, 0.525, 0), stone, T.LAYER_CLASSICAL)
		box(p, Vector3(0.45, 0.08, 5.1), c + Vector3(sx * 2.5, 1.09, 0), coping)
		for sz: float in [-2.5, 2.5]:
			box(p, Vector3(1.7, 1.05, 0.35), c + Vector3(sx * 1.65, 0.525, sz), stone, T.LAYER_CLASSICAL)
	box(p, Vector3(1.4, 0.95, 1.0), c + Vector3(0, 0.475, 0), stone, T.LAYER_CLASSICAL)
	box(p, Vector3(1.55, 0.1, 1.15), c + Vector3(0, 1.0, 0), coping)
	cyl(p, 0.3, 0.2, 0.18, c + Vector3(0, 1.14, 0), M.make(CLASSICAL, M.METAL, Color("6b4a2a"), Color("3f5a4a"), 0.5, 1.0, Color.BLACK, 0.0, 0.7), 0, 12)
	fire(p, c + Vector3(0, 1.25, 0), 1.0, CLASSICAL)
	light(p, c + Vector3(0, 1.8, 0), Color("ff9445"), 2.4, 10.0, CLASSICAL, true)


func _classical_houses() -> void:
	var p := classical
	var socle := M.make(CLASSICAL, M.PLASTER, Color("a99a83"), Color("7f705c"), 0.95)
	var limewash := [Color("e3d6bb"), Color("d9c39b"), Color("cdb48c"), Color("e8dcc4")]
	var tiles := M.make(CLASSICAL, M.TILES, Color("b05a32"), Color("7a6a4a"), 0.9, 1.0)
	var door := M.make(CLASSICAL, M.WOOD, Color("5a3b26"), Color("3b2619"), 0.8, 3.0)
	var dark := M.make(CLASSICAL, M.PAINT, Color("1d1712"), Color(0, 0, 0, 0), 1.0)
	var fx := 5.6
	var z := 14.0
	var i := 0
	while z > -55.0:
		var w := _rng.randf_range(6.0, 9.0)
		var zc := z - w * 0.5
		if zc < -19.0 and zc > -28.0:
			# Courtyard opening for the workshop.
			z -= w
			continue
		var depth := 7.0
		var h := _rng.randf_range(3.6, 5.6)
		var wall := M.make(CLASSICAL, M.PLASTER, limewash[i % 4], Color("b49a74"), 0.95)
		box(p, Vector3(depth, 0.8, w - 0.1), Vector3(fx + depth * 0.5, 0.4, zc), socle, T.LAYER_CLASSICAL)
		box(p, Vector3(depth - 0.1, h - 0.8, w - 0.2), Vector3(fx + depth * 0.5 + 0.05, 0.8 + (h - 0.8) * 0.5, zc), wall, T.LAYER_CLASSICAL)
		box(p, Vector3(0.1, 2.0, 1.1), Vector3(fx - 0.02, 1.0, zc), door)
		box(p, Vector3(0.2, 0.18, 1.5), Vector3(fx - 0.05, 2.1, zc), socle)
		for k in 2:
			box(p, Vector3(0.06, 0.45, 0.5), Vector3(fx - 0.01, h - 1.0, zc - w * 0.3 + k * w * 0.6), dark)
		if i % 2 == 0:
			prism(p, Vector3(depth + 0.6, 1.4, w + 0.3), Vector3(fx + depth * 0.5, h + 0.7, zc), tiles)
		else:
			box(p, Vector3(depth + 0.8, 0.12, w + 0.3), Vector3(fx + depth * 0.5, h + 0.45, zc), tiles, 0, Vector3(0, 0, -8))
		i += 1
		z -= w
	# Courtyard wall behind the workshop.
	var wall2 := M.make(CLASSICAL, M.PLASTER, Color("d9c39b"), Color("b49a74"), 0.95)
	box(p, Vector3(0.5, 2.4, 9.0), Vector3(12.0, 1.2, -23.5), wall2, T.LAYER_CLASSICAL)


func _workshop(pos: Vector3) -> void:
	# A potter's yard: amphorae, a kiln, a workbench.
	var p := classical
	var clay := M.make(CLASSICAL, M.PAINT, Color("b8693b"), Color(0, 0, 0, 0), 0.85)
	var black := M.make(CLASSICAL, M.PAINT, Color("231c17"), Color(0, 0, 0, 0), 0.5)
	var wood := M.make(CLASSICAL, M.WOOD, Color("6b4a32"), Color("4b3223"), 0.8, 3.0)
	for i in 6:
		var a := Vector3(pos.x - 1.6 + (i % 3) * 0.55, 0, pos.z + 2.0 - (i / 3) * 0.6)
		ball(p, 0.22, a + Vector3(0, 0.42, 0), clay if i % 2 == 0 else black, Vector3(1.0, 1.5, 1.0))
		cyl(p, 0.05, 0.08, 0.25, a + Vector3(0, 0.85, 0), clay if i % 2 == 0 else black, 0, 8)
	ball(p, 1.2, pos + Vector3(1.6, 0, -2.0), M.make(CLASSICAL, M.PLASTER, Color("8e6a4b"), Color("5d4532"), 0.95), Vector3(1, 1.1, 1), true)
	box(p, Vector3(0.8, 0.8, 2.0), pos + Vector3(-1.8, 0.4, -1.6), wood, T.LAYER_CLASSICAL)
	cyl(p, 0.3, 0.3, 0.1, pos + Vector3(-1.8, 0.86, -1.4), clay, 0, 16)
	_figure(p, CLASSICAL, pos + Vector3(-1.0, 0, -1.6), 270, Color("8c7a5c"), Color("9c7356"), "classical")


func _herm(pos: Vector3) -> void:
	var stone := M.make(CLASSICAL, M.MARBLE, Color("ece4d2"), Color("cbbf9f"), 0.6)
	var paint := M.make(CLASSICAL, M.PAINT, Color("6b3a24"), Color(0, 0, 0, 0), 0.7)
	box(classical, Vector3(0.36, 1.3, 0.32), pos + Vector3(0, 0.65, 0), stone, T.LAYER_CLASSICAL)
	ball(classical, 0.16, pos + Vector3(0, 1.48, 0), stone, Vector3(0.9, 1.1, 1.0))
	ball(classical, 0.1, pos + Vector3(0, 1.36, 0.06), paint, Vector3(1.0, 1.2, 0.6))


func _plane_tree(pos: Vector3) -> void:
	var bark := M.make(CLASSICAL, M.WOOD, Color("a39a85"), Color("6f6656"), 0.9, 1.5)
	var leaf := M.make(CLASSICAL, M.FOLIAGE, Color("4a6331"), Color("6c8640"), 0.85)
	cyl(classical, 0.28, 0.42, 5.0, pos + Vector3(0, 2.5, 0), bark, T.LAYER_CLASSICAL, 10)
	for o in [Vector3(0, 6.2, 0), Vector3(1.8, 5.4, 0.6), Vector3(-1.6, 5.6, -0.8), Vector3(0.4, 5.2, 1.9)]:
		var b := ball(classical, 2.4, pos + o, leaf, Vector3(1.2, 0.8, 1.1))
		_animate(b, "sway")


func _stall(pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw
	classical.add_child(root)
	var wood := M.make(CLASSICAL, M.WOOD, Color("7a5a3c"), Color("54402c"), 0.85, 3.0)
	var cloth := M.make(CLASSICAL, M.STRIPES, Color("c9b48a"), Color("9a4b38"), 0.95, 1.5)
	for x in [-1.1, 1.1]:
		for zz in [-0.7, 0.7]:
			cyl(root, 0.05, 0.05, 2.3, Vector3(x, 1.15, zz), wood, 0, 6)
	box(root, Vector3(2.5, 0.06, 1.8), Vector3(0, 2.35, 0), cloth, 0, Vector3(6, 0, 0))
	box(root, Vector3(2.2, 0.8, 0.9), Vector3(0, 0.4, 0.2), wood, T.LAYER_CLASSICAL)
	var goods := [Color("6c8640"), Color("c99a4b"), Color("8a2f2f"), Color("d9cba8")]
	for i in 5:
		ball(root, 0.16, Vector3(-0.8 + i * 0.4, 0.92, 0.2), M.make(CLASSICAL, M.PAINT, goods[i % 4], Color(0, 0, 0, 0), 0.9), Vector3(1.2, 0.6, 1.2))


func _lyre(fig: Node3D) -> void:
	var shell := M.make(CLASSICAL, M.PAINT, Color("6b4a2a"), Color(0, 0, 0, 0), 0.5)
	var horn := M.make(CLASSICAL, M.PAINT, Color("e7dcc5"), Color(0, 0, 0, 0), 0.6)
	var inst := Node3D.new()
	inst.position = Vector3(0.12, 1.1, 0.25)
	fig.add_child(inst)
	ball(inst, 0.14, Vector3.ZERO, shell, Vector3(1.0, 1.0, 0.5))
	cyl(inst, 0.015, 0.02, 0.45, Vector3(-0.1, 0.25, 0), horn, 0, 6, Vector3(0, 0, 14))
	cyl(inst, 0.015, 0.02, 0.45, Vector3(0.1, 0.25, 0), horn, 0, 6, Vector3(0, 0, -14))
	box(inst, Vector3(0.34, 0.03, 0.03), Vector3(0, 0.46, 0), horn)
	_animate(inst, "strum")


func _bouzouki(fig: Node3D) -> void:
	var body := M.make(MODERN, M.WOOD, Color("8a5a2c"), Color("5e3a1c"), 0.4, 4.0)
	var inst := Node3D.new()
	inst.position = Vector3(0.05, 1.1, 0.24)
	inst.rotation_degrees.z = 55
	fig.add_child(inst)
	ball(inst, 0.15, Vector3.ZERO, body, Vector3(1.0, 1.3, 0.55))
	box(inst, Vector3(0.05, 0.6, 0.03), Vector3(0, 0.45, 0), body)
	_animate(inst, "strum")


func _figure(parent: Node3D, era: float, pos: Vector3, yaw: float, cloth_c: Color, skin_c: Color, style: String) -> Node3D:
	# Stylised blockout figures: readable silhouettes, no faces.
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw
	parent.add_child(root)
	var cloth := M.make(era, M.PAINT, cloth_c, Color(0, 0, 0, 0), 0.9)
	var skin := M.make(era, M.PAINT, skin_c, Color(0, 0, 0, 0), 0.7)
	var hair := M.make(era, M.PAINT, Color("2b211b"), Color(0, 0, 0, 0), 0.8)
	if style == "classical":
		cyl(root, 0.19, 0.3, 1.3, Vector3(0, 0.65, 0), cloth, era_bit(era), 12)
		cyl(root, 0.22, 0.19, 0.25, Vector3(0, 1.42, 0), cloth, 0, 12)
		box(root, Vector3(0.46, 0.95, 0.06), Vector3(0.02, 1.05, 0.12), M.make(era, M.PAINT, cloth_c.darkened(0.25), Color(0, 0, 0, 0), 0.95), 0, Vector3(0, 0, 22))
		cyl(root, 0.045, 0.05, 0.6, Vector3(-0.25, 1.2, 0), skin, 0, 6, Vector3(0, 0, -8))
	else:
		var trousers := M.make(era, M.PAINT, Color("2d2f36"), Color(0, 0, 0, 0), 0.9)
		cyl(root, 0.07, 0.08, 0.86, Vector3(-0.1, 0.43, 0), trousers, era_bit(era), 8)
		cyl(root, 0.07, 0.08, 0.86, Vector3(0.1, 0.43, 0), trousers, 0, 8)
		cyl(root, 0.22, 0.18, 0.62, Vector3(0, 1.17, 0), cloth, 0, 12)
		cyl(root, 0.045, 0.05, 0.6, Vector3(-0.27, 1.15, 0), cloth, 0, 6, Vector3(0, 0, -6))
		cyl(root, 0.045, 0.05, 0.6, Vector3(0.27, 1.15, 0), cloth, 0, 6, Vector3(0, 0, 6))
	ball(root, 0.06, Vector3(0, 1.56, 0), skin)
	ball(root, 0.12, Vector3(0, 1.7, 0), skin, Vector3(0.9, 1.1, 1.0))
	ball(root, 0.125, Vector3(0, 1.75, -0.02), hair, Vector3(0.95, 0.85, 1.0))
	_animate(root, "breathe")
	return root


func era_bit(era: float) -> int:
	if era == MODERN:
		return T.LAYER_MODERN
	if era == CLASSICAL:
		return T.LAYER_CLASSICAL
	return T.LAYER_SHARED


func _parthenon(c: Vector3) -> void:
	# Pentelic marble temple, 69.5 x 30.9 m stylobate, 8 x 17 columns.
	# Two versions: complete and painted (430 BCE), and today's ruin.
	for era in [MODERN, CLASSICAL]:
		var p := modern if era == MODERN else classical
		var marble := M.make(era, M.FLUTES, Color("efe6d2") if era == CLASSICAL else Color("d9d0bf"), Color("cdbb98") if era == CLASSICAL else Color("a99f8c"), 0.7)
		var plain := M.make(era, M.MARBLE, Color("efe6d2") if era == CLASSICAL else Color("d4cbb9"), Color("cdbb98"), 0.7)
		box(p, Vector3(72, 1.6, 33.5), c + Vector3(0, 0.8, 0), plain)
		var top := 1.6 + 10.4

		for i in 17:
			for zs in [-14.6, 14.6]:
				var x := -34.4 + i * 4.3

				if era == MODERN and zs < 0 and i > 5 and i < 11:
					continue  # gap blown open in 1687
				cyl(p, 0.8, 0.95, 10.4, c + Vector3(x, 1.6 + 5.2, zs), marble, 0, 16)
		for i in 8:
			for xs in [-34.4, 34.4]:
				cyl(p, 0.8, 0.95, 10.4, c + Vector3(xs, 1.6 + 5.2, -14.6 + i * 4.17), marble, 0, 16)
		if era == CLASSICAL:
			box(p, Vector3(70.5, 3.4, 31.6), c + Vector3(0, top + 1.7, 0), plain)
			box(p, Vector3(70.6, 0.5, 31.7), c + Vector3(0, top + 2.6, 0), M.make(era, M.PAINT, Color("1f3550"), Color(0, 0, 0, 0), 0.6))
			box(p, Vector3(70.7, 0.25, 31.8), c + Vector3(0, top + 3.0, 0), M.make(era, M.PAINT, Color("9a3523"), Color(0, 0, 0, 0), 0.6))
			prism(p, Vector3(31.8, 4.6, 71.0), c + Vector3(0, top + 3.4 + 2.3, 0), plain, Vector3(0, 90, 0))
			for xs in [-35.6, 35.6]:
				# Painted tympanum (blue ground) inside each pediment.
				prism(p, Vector3(27.0, 3.6, 0.3), c + Vector3(xs, top + 3.4 + 1.8, 0), M.make(era, M.PAINT, Color("2d5c86"), Color(0, 0, 0, 0), 0.6), Vector3(0, 90, 0))
			box(p, Vector3(56, 10, 20), c + Vector3(0, 1.6 + 5.0, 0), plain)
		else:
			box(p, Vector3(16, 3.2, 31.6), c + Vector3(-27.0, top + 1.6, 0), plain)
			box(p, Vector3(14, 3.2, 31.6), c + Vector3(28.0, top + 1.6, 0), plain)
			box(p, Vector3(6, 5.0, 31.6), c + Vector3(-31.5, top + 5.6, 0), plain, 0, Vector3(0, 0, 0))
			# The restoration crane.
			var steel := M.make(era, M.METAL, Color("d8d6cf"), Color("9a958a"), 0.6, 1.0, Color.BLACK, 0.0, 0.5)
			box(p, Vector3(1.2, 34, 1.2), c + Vector3(6, 17, 22), steel)
			box(p, Vector3(30, 1.0, 1.0), c + Vector3(-2, 33.5, 22), steel)
			box(p, Vector3(4, 2.0, 2.0), c + Vector3(13, 32.5, 22), steel)
			cyl(p, 0.05, 0.05, 12, c + Vector3(-12, 27.5, 22), steel, 0, 4)


func _promachos(c: Vector3) -> void:
	# Bronze Athena Promachos by Pheidias (DOCUMENTED existence c. 450 BCE;
	# form here RECONSTRUCTED). Pausanias says sailors saw her spear tip.
	var bronze := M.make(CLASSICAL, M.METAL, Color("8c6a3a"), Color("4f6a52"), 0.35, 1.0, Color.BLACK, 0.0, 0.9)
	var glint := M.make(CLASSICAL, M.METAL, Color("e2b06a"), Color(0, 0, 0, 0), 0.2, 1.0, Color("ffd080"), 6.0, 1.0)
	box(classical, Vector3(3.2, 3.0, 3.2), c + Vector3(0, 1.5, 0), M.make(CLASSICAL, M.MARBLE, Color("e9e1cf"), Color("c3b697"), 0.7))
	cyl(classical, 0.6, 1.0, 6.5, c + Vector3(0, 6.25, 0), bronze, 0, 12)
	ball(classical, 0.6, c + Vector3(0, 10.0, 0), bronze)
	cyl(classical, 0.08, 0.08, 11.0, c + Vector3(0.9, 8.5, 0), bronze, 0, 6)
	ball(classical, 0.35, c + Vector3(0.9, 14.1, 0), glint, Vector3(0.5, 1.4, 0.5))
	cyl(classical, 1.4, 1.4, 0.15, c + Vector3(-1.0, 6.5, 0.4), bronze, 0, 18, Vector3(0, 0, 90))
