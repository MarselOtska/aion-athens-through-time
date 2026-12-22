## Loads imported models and people and dresses them in the era shaders, so
## scanned assets dissolve with the Chronos front like everything else.
## Sources and licences: ASSET_MANIFEST.json, ATTRIBUTIONS.md.
extends RefCounted

const SOLID := preload("res://shaders/era_mesh.gdshader")
const CLOTH := preload("res://shaders/era_cloth.gdshader")
const CUTOUT := preload("res://shaders/era_cutout.gdshader")
const LEAF := preload("res://shaders/era_leaf.gdshader")
const WEAVE := "res://assets/textures/rough_linen_nor.jpg"

static var _mats := {}
static var _scenes := {}  # kept loaded: _mats is keyed by source material id


## A `tint` with alpha 0 replaces the scan's own hue instead of filtering it.
## Adds model `name` to `parent`. `keep` lists node-name fragments to keep from
## files that hold several variants; the first kept node is moved to the origin.
static func place(parent: Node3D, name: String, era: float, pos: Vector3, yaw: float = 0.0, scl: float = 1.0,
		keep: String = "", far_m: float = 0.0, tint: Color = Color.WHITE) -> Node3D:
	var root := _load("models", name)
	if keep != "":
		_keep_only(root, keep)
	var holder := Node3D.new()
	holder.name = name
	holder.position = pos
	holder.rotation_degrees.y = yaw
	holder.scale = Vector3.ONE * scl
	holder.add_child(root)
	parent.add_child(holder)
	for mi: MeshInstance3D in meshes(root):
		dress(mi, era, tint)
		if far_m > 0.0:
			mi.visibility_range_end = far_m
			mi.visibility_range_end_margin = far_m * 0.1
	return holder


## Adds a rigged person playing `clip`, offset in time so no two move together.
static func person(parent: Node3D, name: String, era: float, pos: Vector3, yaw: float, clip: String, offset: float) -> Node3D:
	var root := _load("people", name)
	root.name = name
	root.position = pos
	root.rotation_degrees.y = yaw
	parent.add_child(root)
	for mi: MeshInstance3D in meshes(root):
		dress(mi, era, Color.WHITE)
		mi.extra_cull_margin = 0.6
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	ap.play(clip)
	ap.seek(fmod(offset, ap.get_animation(clip).length), true)
	return root


## Draws many copies of a model in one MultiMesh per source mesh.
static func scatter(parent: Node3D, name: String, era: float, xforms: Array, keep: String = "", shadows: bool = true) -> void:
	var root := _load("models", name)
	if keep != "":
		_keep_only(root, keep)
	for mi: MeshInstance3D in meshes(root):
		var local := _to_root(mi, root)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi.mesh.duplicate()
		for s in mm.mesh.get_surface_count():
			mm.mesh.surface_set_material(s, era_material(mi.mesh.surface_get_material(s), era, Color.WHITE))
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i] * local)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)
	root.free()


static func override_all(root: Node3D, mat: Material) -> void:
	for mi: MeshInstance3D in meshes(root):
		mi.material_override = mat


static func meshes(root: Node) -> Array:
	var out := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		out.append(root)
	return out


static func dress(mi: MeshInstance3D, era: float, tint: Color) -> void:
	for s in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, era_material(mi.mesh.surface_get_material(s), era, tint))


static func era_material(src: Material, era: float, tint: Color) -> ShaderMaterial:
	var key := "%s|%s|%s" % [src.get_instance_id() if src else 0, era, tint]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = SOLID
	m.set_shader_parameter("era", era)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("recolor", 1.0 if tint.a == 0.0 else 0.0)
	if src is BaseMaterial3D:
		var b: BaseMaterial3D = src
		var n := b.resource_name.to_lower()
		var cut := b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		var person_part := n.contains("_opacity") or n.contains("_head") or n.contains("_body")
		if cut:
			m.shader = CUTOUT if person_part or n.contains("glass") else LEAF
		elif b.cull_mode == BaseMaterial3D.CULL_DISABLED or n.begins_with("cloth") or person_part:
			m.shader = CLOTH
		m.set_shader_parameter("tint", b.albedo_color * tint)
		m.set_shader_parameter("rough_mul", b.roughness)
		m.set_shader_parameter("metal_mul", b.metallic)
		if b.albedo_texture:
			m.set_shader_parameter("tex_albedo", b.albedo_texture)
		if b.normal_enabled and b.normal_texture:
			m.set_shader_parameter("tex_normal", b.normal_texture)
		if b.roughness_texture:
			m.set_shader_parameter("tex_orm", b.roughness_texture)
			m.set_shader_parameter("use_orm", 1.0)
		if n.contains("_head"):
			m.set_shader_parameter("subsurface", 0.25)
			m.set_shader_parameter("rough_mul", 0.62)
		if n.begins_with("cloth"):
			m.set_shader_parameter("weave", 14.0)
			m.set_shader_parameter("tex_weave", load(WEAVE))
			m.set_shader_parameter("rough_mul", 0.95)
	_mats[key] = m
	return m


static func _load(kind: String, name: String) -> Node3D:
	var path := "res://assets/%s/%s.glb" % [kind, name]
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return (_scenes[path] as PackedScene).instantiate()


static func _to_root(n: Node3D, root: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != root and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	if n == root:
		return Transform3D.IDENTITY
	return root.transform * t


static func _keep_only(root: Node3D, keep: String) -> void:
	var first: Node3D = null
	for mi: MeshInstance3D in meshes(root):
		if not String(mi.name).contains(keep):
			mi.get_parent().remove_child(mi)
			mi.free()
		elif first == null:
			first = mi
	if first == null:
		push_error("No variant '%s'" % keep)
		return
	var shift := _to_root(first, root).origin
	root.position -= Vector3(shift.x, 0, shift.z)
