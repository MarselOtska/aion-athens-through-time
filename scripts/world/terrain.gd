## Ground that stands in both eras: the Rock of the Acropolis, sculpted in
## code, and the real mountains of Attica from public elevation data
## (tools/fetch_terrain.py), brought closer by SCALE so they keep their true
## size on the horizon.
extends RefCounted

const M := preload("res://scripts/materials.gd")
const SHARED := 0.5
const SCALE := 0.12
const PLATEAU := 74.0  # rim radius across the Rock; the long axis is 1.25x
const FOOT := 132.0


static func build(parent: Node3D, center: Vector3, top: float, temple: Vector3) -> void:
	var rock := MeshInstance3D.new()
	rock.name = "Rock"
	rock.mesh = _rock_mesh(top, temple - center)
	rock.material_override = M.make(SHARED, M.ROCK, Color("a89a84"), Color("7d7360"), 0.95)
	rock.position = center
	parent.add_child(rock)
	var wall := MeshInstance3D.new()
	wall.name = "CircuitWall"
	wall.mesh = _wall_mesh(top)
	wall.material_override = M.make(SHARED, M.BLOCKS, Color("b9aa8e"), Color("8f8270"), 0.95)
	wall.position = center
	parent.add_child(wall)
	_attica(parent)


## Distance from the middle of the Rock, squashed so the rim is an oval.
static func rock_distance(x: float, z: float) -> float:
	return Vector2(x / 1.25, z).length()


static func _rim(a: float) -> float:
	return PLATEAU + sin(a * 3.0 + 1.0) * 2.5 + sin(a * 5.0) * 1.8 + sin(a * 11.0 + 2.0) * 0.8


static func _rock_mesh(top: float, temple: Vector3) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = 430
	noise.frequency = 0.045
	noise.fractal_octaves = 5
	# Rings bunch together where the cliff falls.
	var rings: Array[float] = [0.0]
	for i in 14:
		rings.append(0.95 * (i + 1) / 14.0)
	for i in 22:
		rings.append(0.95 + 0.27 * (i + 1) / 22.0)
	for i in 22:
		rings.append(1.22 + (FOOT / PLATEAU + 0.1 - 1.22) * (i + 1) / 22.0)
	var steps := 420
	var verts := PackedVector3Array()
	for ring in rings:
		for s in steps + 1:
			var a := TAU * (s % steps) / steps
			var q := ring * _rim(a)
			var x := cos(a) * q * 1.25
			var z := sin(a) * q
			var n := noise.get_noise_2d(x, z)
			var y := 0.0
			if ring <= 1.0:
				y = top + n * 1.0 * (1.0 - smoothstep(0.85, 1.0, ring))
				var d := Vector2(maxf(absf(x - temple.x) - 40.0, 0.0), maxf(absf(z - temple.z) - 20.0, 0.0)).length()
				y += 6.2 * (1.0 - smoothstep(0.0, 9.0, d))
			else:
				# Cliff with ledges, then scree that eases into the city.
				var scree := top * 0.52 + noise.get_noise_2d(cos(a) * 60.0, sin(a) * 60.0) * 14.0
				var fall := clampf((ring - 1.0) / 0.17, 0.0, 1.0)
				var ledge := fall + sin(fall * TAU * 2.0) * 0.05
				y = lerpf(top, scree, ledge)
				var push := noise.get_noise_3d(x * 1.6, y * 1.2, z * 1.6) * 9.0 * sin(clampf(fall, 0.0, 1.0) * PI)
				x += cos(a) * push
				z += sin(a) * push
				if ring > 1.17:
					var k := clampf((ring - 1.17) / (FOOT / PLATEAU - 1.17), 0.0, 1.0)
					y = scree * pow(1.0 - k, 1.5) + n * 3.5 * (1.0 - k)
					if k >= 1.0:
						y = -2.0
			verts.append(Vector3(x, y, z))
	return _grid(verts, rings.size(), steps + 1)


static func _wall_mesh(top: float) -> ArrayMesh:
	# The circuit wall: inner face, walkway, outer face.
	var verts := PackedVector3Array()
	var steps := 260
	for row: Array in [[0.99, top - 1.0], [0.99, top + 3.2], [1.012, top + 3.2], [1.035, top - 5.0]]:
		for s in steps + 1:
			var a := TAU * (s % steps) / steps
			var q: float = _rim(a) * row[0]
			verts.append(Vector3(cos(a) * q * 1.25, row[1] + sin(a * 4.0) * 0.8, sin(a) * q))
	return _grid(verts, 4, steps + 1, true)


static func _attica(parent: Node3D) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/terrain/attica.json"))
	var radii: Array = data.radii
	var steps := int(data.steps)
	var verts := PackedVector3Array()
	var sea_level: float = -float(data.base) * SCALE
	for i in radii.size():
		var ease_in := smoothstep(0.0, 6.0, float(i))
		for s in steps + 1:
			# Step 0 looks down -Z; turning clockwise from above goes to +X.
			var a := TAU * (s % steps) / steps
			var h: float = float(data.heights[i][s % steps]) * SCALE
			if h <= sea_level + 0.1:
				h = sea_level - 3.0
			verts.append(Vector3(sin(a) * radii[i] * SCALE, lerpf(-1.5, h, ease_in), -cos(a) * radii[i] * SCALE))
	var land := MeshInstance3D.new()
	land.name = "Attica"
	land.mesh = _grid(verts, radii.size(), steps + 1)
	land.material_override = M.make(SHARED, M.BASIN, Color("9a8f72"), Color("6e7350"), 1.0)
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(land)
	var sea := MeshInstance3D.new()
	sea.name = "SaronicGulf"
	var disc := CylinderMesh.new()
	disc.top_radius = 3950.0
	disc.bottom_radius = 3950.0
	disc.height = 0.1
	disc.radial_segments = 96
	sea.mesh = disc
	sea.position.y = sea_level
	sea.material_override = M.make(SHARED, M.PAINT, Color("3d5a6b"), Color("3d5a6b"), 0.28)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sea)


## Triangulates rows of points, facing up or outwards from the centre.
static func _grid(verts: PackedVector3Array, rows: int, cols: int, flat: bool = false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if flat:
		st.set_smooth_group(-1)
	for v in verts:
		st.add_vertex(v)
	for r in rows - 1:
		for c in cols - 1:
			var i := r * cols + c
			for k: int in [i, i + cols, i + 1, i + 1, i + cols, i + cols + 1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()
