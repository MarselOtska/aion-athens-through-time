// Two photographed skies (Poly Haven, CC0), each turned so its own sun sits
// where the scene's sun light is, blended by the Chronos Wheel.
shader_type sky;

uniform sampler2D sky_a : filter_linear, repeat_enable;
uniform sampler2D sky_b : filter_linear, repeat_enable;
uniform float turn_a = 0.0;
uniform float turn_b = 0.0;
uniform float gain_a = 1.0;
uniform float gain_b = 1.0;
uniform float blend = 0.0;
uniform vec3 haze : source_color = vec3(0.8, 0.7, 0.55);

vec3 pano(sampler2D t, vec3 d, float turn) {
	float v = acos(clamp(max(d.y, 0.004), -1.0, 1.0)) / PI;
	vec3 c = textureLod(t, vec2(atan(d.x, -d.z) / TAU + 0.5 + turn, v), 0.0).rgb;
	return min(c, vec3(12.0));
}

void sky() {
	vec3 a = pano(sky_a, EYEDIR, turn_a) * gain_a;
	vec3 b = pano(sky_b, EYEDIR, turn_b) * gain_b;
	vec3 c = mix(a, b, blend);
	float low = 1.0 - smoothstep(-0.02, 0.16, EYEDIR.y);
	COLOR = mix(c, haze, low * 0.55);
	if (EYEDIR.y < 0.0) {
		COLOR = mix(COLOR, haze * 0.45, smoothstep(0.0, -0.4, EYEDIR.y));
	}
}
