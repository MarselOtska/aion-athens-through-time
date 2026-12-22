## Factory for era-aware procedural materials (shaders/era_surface.gdshader).
extends RefCounted

const SHADER := preload("res://shaders/era_surface.gdshader")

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

static var _cache := {}


static func make(era: float, pattern: int, a: Color, b: Color = Color(0, 0, 0, 0), rough: float = 0.85,
		scale: float = 1.0, emission: Color = Color.BLACK, energy: float = 0.0, metallic: float = 0.0) -> ShaderMaterial:
	if b.a == 0.0:
		b = a.darkened(0.25)
	var key := "%s|%d|%s|%s|%.2f|%.2f|%s|%.2f|%.2f" % [era, pattern, a.to_html(), b.to_html(), rough, scale, emission.to_html(), energy, metallic]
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
	_cache[key] = m
	return m
