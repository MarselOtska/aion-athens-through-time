## Sky, sun, fog and grade for each era; apply(t) blends between them so
## light, shadows and atmosphere shift with the Chronos transition.
extends Node

const SKY := preload("res://shaders/era_sky.gdshader")

## Where the sun sits in each photographed sky, as a fraction of its width.
const SKY_SUN_U := [0.5999, 0.6003]

var env: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D

## -Z points along true bearing 150, so a sun at yaw 97 stands in the
## south-west: late afternoon, low over the Saronic Gulf.
const PRESETS := [
	{ # Present day: golden hour, light traffic haze.
		"sun_color": Color("ffc48a"), "sun_energy": 3.4, "sun_rot": Vector3(-14.0, 97.0, 0.0),
		"fog_color": Color("d8b795"), "fog_density": 0.00042, "ambient": 1.0, "sky_gain": 1.0,
		"saturation": 1.04, "contrast": 1.06, "exposure": 1.0,
	},
	{ # 430 BCE: a little earlier in the evening, hearth smoke and dust.
		"sun_color": Color("ffe6c0"), "sun_energy": 3.6, "sun_rot": Vector3(-24.0, 86.0, 0.0),
		"fog_color": Color("e2cfae"), "fog_density": 0.0006, "ambient": 1.0, "sky_gain": 1.0,
		"saturation": 1.08, "contrast": 1.04, "exposure": 1.0,
	},
]


func setup() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY
	sky_mat.set_shader_parameter("sky_a", load("res://assets/sky/quarry_01_puresky.hdr"))
	sky_mat.set_shader_parameter("sky_b", load("res://assets/sky/qwantani_late_afternoon_puresky.hdr"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.8
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sun_scatter = 0.15
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	sun.light_angular_distance = 0.0  # soft penumbras are drawn as visible dots
	sun.shadow_blur = 1.4
	add_child(sun)


func apply(t: float) -> void:
	var a: Dictionary = PRESETS[0]
	var b: Dictionary = PRESETS[1]
	t = clampf(t, 0.0, 1.0)
	sun.light_color = a.sun_color.lerp(b.sun_color, t)
	sun.light_energy = lerpf(a.sun_energy, b.sun_energy, t)
	sun.rotation_degrees = a.sun_rot.lerp(b.sun_rot, t)
	# Turn both skies so the photographed sun stays behind the scene's light.
	var yaw := sun.rotation.y
	var scene_u := atan2(sin(yaw), -cos(yaw)) / TAU + 0.5
	sky_mat.set_shader_parameter("turn_a", SKY_SUN_U[0] - scene_u)
	sky_mat.set_shader_parameter("turn_b", SKY_SUN_U[1] - scene_u)
	sky_mat.set_shader_parameter("gain_a", a.sky_gain)
	sky_mat.set_shader_parameter("gain_b", b.sky_gain)
	sky_mat.set_shader_parameter("blend", t)
	env.fog_light_color = a.fog_color.lerp(b.fog_color, t)
	sky_mat.set_shader_parameter("haze", env.fog_light_color)
	env.fog_density = lerpf(a.fog_density, b.fog_density, t)
	env.ambient_light_energy = lerpf(a.ambient, b.ambient, t)
	env.adjustment_saturation = lerpf(a.saturation, b.saturation, t)
	env.adjustment_contrast = lerpf(a.contrast, b.contrast, t)
	env.tonemap_exposure = lerpf(a.exposure, b.exposure, t)
