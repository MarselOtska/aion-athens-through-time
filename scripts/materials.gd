## Factory for era-aware surface materials (shaders/era_surface.gdshader).
## Each pattern may carry a photographed texture set from assets/textures;
## the colours passed in tint it.
extends RefCounted

const SHADER := preload("res://shaders/era_surface.gdshader")
const TEX_DIR := "res://assets/textures/"

const PLASTER := 0
const PAVERS := 1
const ASPHALT := 2
const TILES := 3
const WOOD := 4
const MARBLE := 5
const FLUTES := 6
const EARTH := 7
const PAINT := 8
const METAL := 9
const GLASS := 10
const FOLIAGE := 11
const ROCK := 12
const STRIPES := 13
const RAILING := 14
const BLOCKS := 15
const FACADE := 16
const BASIN := 17
const ROOM := 18  # window glass with a room modelled behind it
const LOUVRE := 19
const GOODS := 20

## pattern -> [set in the present, set in 430 BCE, metres per repeat,
## colour contrast, normal strength, triplanar, detile]
const SETS := {
	PLASTER: ["plastered_wall", "painted_plaster_wall", 2.6, 0.85, 0.9, false, true],
	PAVERS: ["marble_01", "marble_01", 2.8, 0.9, 1.0, false, false],
	ASPHALT: ["worn_asphalt", "worn_asphalt", 4.0, 0.9, 1.0, false, true],
	TILES: ["roof_09", "clay_roof_tiles_02", 2.4, 0.8, 1.2, false, false],
	WOOD: ["weathered_brown_planks", "weathered_brown_planks", 1.6, 0.85, 1.0, false, false],
	MARBLE: ["marble_rock_02", "marble_rock_02", 2.2, 0.3, 0.5, true, false],
	FLUTES: ["marble_rock_02", "marble_rock_02", 2.2, 0.28, 0.35, false, false],
	EARTH: ["dirt_floor", "dry_ground_rocks", 3.0, 0.9, 1.0, false, true],
	ROCK: ["marble_cliff_01", "marble_cliff_01", 16.0, 0.9, 1.3, true, false],
	STRIPES: ["rough_linen", "rough_linen", 0.35, 0.5, 0.8, false, false],
	BLOCKS: ["large_sandstone_blocks_01", "large_sandstone_blocks_01", 2.6, 0.9, 1.0, false, false],
}

static var _cache := {}
static var _means := {}


static func make(era: float, pattern: int, a: Color, b: Color = Color(0, 0, 0, 0), rough: float = 0.85,
		scale: float = 1.0, emission: Color = Color.BLACK, energy: float = 0.0, metallic: float = 0.0,
		set_name: String = "") -> ShaderMaterial:
	if b.a == 0.0:
		b = a.darkened(0.25)
	var key := "%s|%d|%s|%s|%.2f|%.2f|%s|%.2f|%.2f|%s" % [era, pattern, a.to_html(), b.to_html(), rough, scale, emission.to_html(), energy, metallic, set_name]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("era", era)
	m.set_shader_parameter("pattern", pattern)
	m.set_shader_parameter("albedo", a)
	m.set_shader_parameter("albedo2", b)
	m.set_shader_parameter("roughness_base", rough)
	m.set_shader_parameter("pattern_scale", scale)
	m.set_shader_parameter("emission_color", emission)
	m.set_shader_parameter("emission_energy", energy)
	m.set_shader_parameter("metallic_base", metallic)
	if SETS.has(pattern):
		var s: Array = SETS[pattern]
		var n: String = set_name if set_name != "" else s[1 if era == 1.0 else 0]
		m.set_shader_parameter("textured", true)
		m.set_shader_parameter("tex_diff", load(TEX_DIR + n + "_diff.jpg"))
		m.set_shader_parameter("tex_nor", load(TEX_DIR + n + "_nor.jpg"))
		m.set_shader_parameter("tex_arm", load(TEX_DIR + n + "_arm.jpg"))
		m.set_shader_parameter("tex_mean", _mean(n))
		m.set_shader_parameter("tex_metres", s[2])
		m.set_shader_parameter("tex_contrast", s[3])
		m.set_shader_parameter("normal_strength", s[4])
		m.set_shader_parameter("triplanar", s[5])
		m.set_shader_parameter("detile", s[6])
		if pattern in [WOOD, STRIPES]:
			# For these two, `scale` used to be a grain or stripe frequency.
			m.set_shader_parameter("tex_metres", s[2] * scale)
	_cache[key] = m
	return m


static func _mean(n: String) -> Vector3:
	if _means.is_empty():
		_means = JSON.parse_string(FileAccess.get_file_as_string(TEX_DIR + "means.json"))
	var v: Array = _means[n]
	return Vector3(v[0], v[1], v[2])
