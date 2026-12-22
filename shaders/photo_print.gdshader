// Eleni's unfinished photograph, printed on aged paper.
// Left part: her exposure. Right part: unexposed paper until the player's
// own photograph "develops" into it (reveal 0 -> 1).
shader_type canvas_item;

uniform sampler2D other_tex : filter_linear;
uniform float reveal = 0.0;
uniform float split = 0.56;

float h(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 sepia(vec3 c) {
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	l = pow(l, 0.9);
	return vec3(l) * vec3(1.08, 0.95, 0.76);
}

void fragment() {
	vec2 uv = UV;
	vec3 paper = vec3(0.93, 0.89, 0.80);
	float border = step(0.03, uv.x) * step(uv.x, 0.97) * step(0.045, uv.y) * step(uv.y, 0.955);
	vec2 iuv = (uv - vec2(0.03, 0.045)) / vec2(0.94, 0.91);
	vec3 a = sepia(texture(TEXTURE, iuv).rgb);
	vec3 b = sepia(texture(other_tex, iuv).rgb) * vec3(1.02, 0.99, 0.95);
	float wob = (h(vec2(floor(iuv.y * 60.0), 3.0)) - 0.5) * 0.03;
	float s = split + wob;
	float exposed_a = 1.0 - smoothstep(s - 0.10, s, iuv.x);
	vec3 unexposed = mix(paper, paper * 0.86, smoothstep(0.3, 1.0, h(vec2(iuv.x * 3.0, floor(iuv.y * 140.0)))) * 0.4);
	float rb = smoothstep(s - 0.02, s + 0.06, iuv.x) * smoothstep(0.0, 1.0, reveal * 1.4 - (iuv.x - s) * 1.2);
	vec3 img = mix(unexposed, a, exposed_a);
	img = mix(img, b, clamp(rb, 0.0, 1.0));
	float vig = 1.0 - smoothstep(0.45, 0.85, length(iuv - 0.5)) * 0.35;
	img *= vig;
	img += (h(iuv * 900.0) - 0.5) * 0.04;
	vec3 col = mix(paper * 0.97, img, border);
	COLOR = vec4(col, COLOR.a);
}
