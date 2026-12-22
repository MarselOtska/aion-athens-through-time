// UV-textured models (scans, props, people, leaves) with the Chronos mask.
// Defines: LEAF adds wind and light through the blade; CUTOUT adds alpha.
#include "era_common.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D tex_albedo : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float recolor = 0.0; // 1 = keep only the light and dark of the scan
uniform float use_orm = 0.0;
uniform float rough_mul = 0.85;
uniform float metal_mul = 0.0;
uniform float normal_strength = 1.0;
uniform float subsurface = 0.0;
uniform float weave = 0.0; // metres-free UV repeat of the linen detail, 0 = off
uniform sampler2D tex_weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 v_wpos;

void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
#ifdef LEAF
	float h = clamp(w.y - MODEL_MATRIX[3].y, 0.0, 6.0);
	float gust = sin(TIME * 0.9 + w.x * 0.25 + w.z * 0.31) * 0.5 + 0.5;
	vec3 sway = vec3(
		sin(TIME * 1.7 + w.x * 1.3 + w.y * 0.9),
		sin(TIME * 2.3 + w.z * 1.9) * 0.4,
		cos(TIME * 1.4 + w.z * 1.1 + w.y * 0.7));
	w.xyz += sway * h * 0.006 * (0.4 + gust);
	VERTEX = (inverse(MODEL_MATRIX) * w).xyz;
#endif
	v_wpos = w.xyz;
}

void fragment() {
	float edge = chronos_mask(v_wpos);
	if (edge < 0.0) {
		discard;
	}
	vec4 c = texture(tex_albedo, UV);
#ifdef CUTOUT
	// Mip levels thin leaves and hair out; scale alpha back up with distance.
	float lod = textureQueryLod(tex_albedo, UV).x;
	ALPHA = clamp(c.a * (1.0 + max(lod, 0.0) * 0.28), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(tex_albedo, 0));
#endif
	c.rgb = mix(c.rgb, vec3(dot(c.rgb, vec3(0.3, 0.6, 0.1))) * 2.2, recolor);
	vec3 orm = mix(vec3(1.0), texture(tex_orm, UV).rgb, use_orm);
	ALBEDO = c.rgb * tint;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.2;
	ROUGHNESS = clamp(orm.g * rough_mul, 0.05, 1.0);
	METALLIC = mix(metal_mul, orm.b * metal_mul, use_orm);
	NORMAL_MAP = texture(tex_normal, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	if (weave > 0.0) {
		vec3 wv = texture(tex_weave, UV * weave).rgb;
		NORMAL_MAP = wv;
		NORMAL_MAP_DEPTH = 0.7;
		ALBEDO *= 0.82 + 0.36 * vnoise(vec3(UV * 9.0, 1.0));
	}
#ifdef LEAF
	BACKLIGHT = c.rgb * tint * 0.9;
	SPECULAR = 0.25;
#endif
	SSS_STRENGTH = subsurface;
	EMISSION = chronos_glow(edge, NORMAL, VIEW);
}
