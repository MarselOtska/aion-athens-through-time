// Shared by every world shader: value noise and the Chronos transition mask.
// Materials belong to one era (0 = present day, 1 = c. 430 BCE, 0.5 = both).
// A noisy world-space sphere grows from the wheel and decides which era shows.
global uniform vec3 aion_origin;
global uniform float aion_radius;
global uniform float aion_from;
global uniform float aion_to;

uniform float era = 0.0;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash13(i);
	float b = hash13(i + vec3(1.0, 0.0, 0.0));
	float c = hash13(i + vec3(0.0, 1.0, 0.0));
	float d = hash13(i + vec3(1.0, 1.0, 0.0));
	float e = hash13(i + vec3(0.0, 0.0, 1.0));
	float g = hash13(i + vec3(1.0, 0.0, 1.0));
	float h = hash13(i + vec3(0.0, 1.0, 1.0));
	float k = hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(mix(e, g, f.x), mix(h, k, f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

// Returns -1 where this era is hidden, otherwise the strength of the glowing
// edge (0 away from the front). The noise only runs while the wheel turns.
float chronos_mask(vec3 wpos) {
	if (abs(aion_to - aion_from) < 0.5) {
		return abs(aion_from - era) > 0.51 ? -1.0 : 0.0;
	}
	float d = distance(wpos, aion_origin);
	float front = aion_radius + (fbm(wpos * 0.35) - 0.5) * 3.0;
	float shown = d <= front ? aion_to : aion_from;
	if (abs(shown - era) > 0.51) {
		return -1.0;
	}
	return 1.0 - smoothstep(0.0, 1.1, abs(d - front));
}

vec3 chronos_glow(float edge, vec3 n, vec3 v) {
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	return vec3(1.0, 0.62, 0.26) * (edge * edge * 5.0 + edge * fres * 6.0);
}
