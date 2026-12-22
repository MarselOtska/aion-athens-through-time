## Sky, sun, fog and grade for each era; apply(t) blends between them so
## light, shadows and atmosphere shift with the Chronos transition.
extends Node

var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D

const PRESETS := [
	{ # Present day: late golden hour, traffic haze.
		"sky_top": Color("3f6ea3"), "sky_horizon": Color("e8c8a2"),
		"ground_horizon": Color("cfb08e"), "ground_bottom": Color("3a332c"),
		"sun_color": Color("ffcf9a"), "sun_energy": 2.3, "sun_rot": Vector3(-13.0, -107.0, 0.0),
		"fog_color": Color("d9b48f"), "fog_density": 0.0024, "ambient": 0.55,
		"saturation": 1.04, "contrast": 1.06, "exposure": 1.0,
	},
	{ # 430 BCE: a little earlier in the evening, hearth smoke and dust.
		"sky_top": Color("5b86b8"), "sky_horizon": Color("f1dcb4"),
		"ground_horizon": Color("d9bf97"), "ground_bottom": Color("4a3b2c"),
		"sun_color": Color("fff0d2"), "sun_energy": 2.6, "sun_rot": Vector3(-23.0, -96.0, 0.0),
		"fog_color": Color("e6d2ae"), "fog_density": 0.0034, "ambient": 0.6,
		"saturation": 1.12, "contrast": 1.03, "exposure": 1.02,
	},
]


func setup() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sun_scatter = 0.3
	env.fog_aerial_perspective = 0.45
	env.fog_sky_affect = 0.2
	env.adjustment_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	sun.light_angular_distance = 0.6
	add_child(sun)


func apply(t: float) -> void:
	var a: Dictionary = PRESETS[0]
	var b: Dictionary = PRESETS[1]
	t = clampf(t, 0.0, 1.0)
	sky_mat.sky_top_color = a.sky_top.lerp(b.sky_top, t)
	sky_mat.sky_horizon_color = a.sky_horizon.lerp(b.sky_horizon, t)
	sky_mat.ground_horizon_color = a.ground_horizon.lerp(b.ground_horizon, t)
	sky_mat.ground_bottom_color = a.ground_bottom.lerp(b.ground_bottom, t)
	sun.light_color = a.sun_color.lerp(b.sun_color, t)
	sun.light_energy = lerpf(a.sun_energy, b.sun_energy, t)
	sun.rotation_degrees = a.sun_rot.lerp(b.sun_rot, t)
	env.fog_light_color = a.fog_color.lerp(b.fog_color, t)
	env.fog_density = lerpf(a.fog_density, b.fog_density, t)
	env.ambient_light_energy = lerpf(a.ambient, b.ambient, t)
	env.adjustment_saturation = lerpf(a.saturation, b.saturation, t)
	env.adjustment_contrast = lerpf(a.contrast, b.contrast, t)
	env.tonemap_exposure = lerpf(a.exposure, b.exposure, t)
