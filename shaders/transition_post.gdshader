// Screen-space ripple used while the Chronos Wheel turns.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c);
	vec2 dir = c / max(r, 0.0001);
	float wave = sin(r * 38.0 - TIME * 11.0) * 0.0035 * intensity;
	uv += dir * wave;
	float ca = 0.012 * intensity * r;
	vec3 col;
	col.r = texture(screen_tex, uv + dir * ca).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - dir * ca).b;
	col = mix(col, col * vec3(1.06, 0.96, 0.8), intensity * 0.45);
	col *= 1.0 - smoothstep(0.35, 0.85, r) * 0.4 * intensity;
	COLOR = vec4(col, 1.0);
}
