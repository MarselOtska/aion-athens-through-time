// AION era surface.
// Every world mesh uses this shader. Each material belongs to one era
// (0 = present day, 1 = c. 430 BCE, 0.5 = shared by both).
// The Chronos Wheel drives four global uniforms; a noisy world-space
// sphere grows from the wheel and decides which era is visible where.
// Surface detail is procedural (no textures), projected in world space.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

global uniform vec3 aion_origin;
global uniform float aion_radius;
global uniform float aion_from;
global uniform float aion_to;

uniform float era = 0.0;
uniform int pattern = 0;
uniform vec3 albedo : source_color = vec3(0.8);
uniform vec3 albedo2 : source_color = vec3(0.6);
uniform float roughness_base = 0.85;
uniform float metallic_base = 0.0;
uniform float pattern_scale = 1.0;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

varying vec3 v_wpos;
varying vec3 v_lpos;
varying vec3 v_wnrm;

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

vec2 plane_uv(vec3 p, vec3 n) {
	vec3 an = abs(n);
	if (an.y > 0.6) {
		return p.xz;
	}
	if (an.x > an.z) {
		return p.zy;
	}
	return p.xy;
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_lpos = VERTEX;
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// ---- Chronos transition mask -------------------------------------
	float transitioning = step(0.5, abs(aion_to - aion_from));
	float d = distance(v_wpos, aion_origin);
	float front = aion_radius + (fbm(v_wpos * 0.35) - 0.5) * 3.0;
	float inside = step(d, front);
	float shown = mix(aion_from, aion_to, inside);
	if (abs(shown - era) > 0.51) {
		discard;
	}
	float edge = (1.0 - smoothstep(0.0, 1.1, abs(d - front))) * transitioning;

	// ---- Procedural surface ------------------------------------------
	vec2 uv = plane_uv(v_wpos, v_wnrm) * pattern_scale;
	float big = fbm(v_wpos * 0.5);
	float fine = vnoise(v_wpos * 9.0);
	vec3 col = albedo;
	float rough = roughness_base;

	if (pattern == 0) { // weathered plaster
		col = albedo * (0.84 + 0.28 * big + 0.05 * fine);
		float patch_mask = smoothstep(0.63, 0.69, fbm(v_wpos * 0.9 + 7.0));
		col = mix(col, albedo2, patch_mask * 0.85);
		float grime = 1.0 - smoothstep(0.0, 1.3, v_wpos.y);
		col *= 1.0 - grime * 0.32;
		col *= 1.0 - 0.12 * smoothstep(0.55, 0.9, vnoise(vec3(v_wpos.x * 3.0, v_wpos.y * 0.25, v_wpos.z * 3.0)));
	} else if (pattern == 1) { // marble pavers
		vec2 t = uv / vec2(0.8, 0.5);
		t.x += step(1.0, mod(floor(t.y), 2.0)) * 0.5;
		vec2 id = floor(t);
		vec2 f = fract(t);
		float h = hash12(id);
		float groove = smoothstep(0.0, 0.03, f.x) * smoothstep(0.0, 0.03, f.y)
			* smoothstep(0.0, 0.03, 1.0 - f.x) * smoothstep(0.0, 0.03, 1.0 - f.y);
		col = mix(albedo, albedo2, h * 0.7) * (0.9 + 0.14 * fine);
		col *= mix(0.45, 1.0, groove);
		rough = mix(0.95, roughness_base - 0.25 * h, groove);
	} else if (pattern == 2) { // asphalt
		col = albedo * (0.75 + 0.45 * vnoise(v_wpos * 30.0)) * (0.88 + 0.24 * big);
	} else if (pattern == 3) { // terracotta tiles
		float s = sin(uv.x * 18.0);
		float row = fract(uv.y * 3.0);
		col = albedo * (0.72 + 0.28 * s * s) * (0.85 + 0.3 * hash12(floor(vec2(uv.x * 2.86, uv.y * 3.0))));
		col *= mix(0.6, 1.0, smoothstep(0.0, 0.15, row));
		col = mix(col, albedo2, smoothstep(0.62, 0.78, big) * 0.5);
	} else if (pattern == 4) { // wood
		float g = sin(uv.y * 30.0 + fbm(vec3(uv.x * 4.0, uv.y * 0.8, 0.0)) * 6.0);
		col = mix(albedo, albedo2, g * 0.5 + 0.5) * (0.9 + 0.1 * fine);
	} else if (pattern == 5) { // veined marble
		float v = abs(sin(dot(v_wpos, vec3(0.7, 0.4, 0.5)) * 2.0 + fbm(v_wpos * 1.3) * 7.0));
		col = mix(albedo2, albedo, smoothstep(0.0, 0.12, v)) * (0.95 + 0.07 * fine);
	} else if (pattern == 6) { // fluted column (object space)
		float ang = atan(v_lpos.z, v_lpos.x);
		float fl = cos(ang * 20.0);
		col = albedo * (0.76 + 0.24 * smoothstep(-0.6, 0.9, fl)) * (0.93 + 0.1 * big);
		col = mix(col, albedo2, smoothstep(0.6, 0.8, fbm(v_wpos * 1.7)) * 0.35);
	} else if (pattern == 7) { // packed earth with pebbles
		col = mix(albedo, albedo2, smoothstep(0.35, 0.75, big));
		float peb = step(0.84, vnoise(v_wpos * 14.0));
		col = mix(col, albedo * 1.3, peb * 0.6);
		col *= 0.88 + 0.16 * fine;
	} else if (pattern == 8) { // flat paint
		col = albedo * (0.93 + 0.1 * big);
	} else if (pattern == 9) { // metal with rust
		col = albedo * (0.85 + 0.2 * big);
		col = mix(col, albedo2, smoothstep(0.55, 0.8, fbm(v_wpos * 2.0)));
	} else if (pattern == 10) { // window glass
		col = albedo * (0.9 + 0.2 * big);
		rough = 0.12;
	} else if (pattern == 11) { // foliage
		col = mix(albedo, albedo2, smoothstep(0.3, 0.8, fbm(v_wpos * 2.5))) * (0.7 + 0.4 * fine);
	} else if (pattern == 12) { // rock with strata
		float strata = sin(v_wpos.y * 1.3 + fbm(v_wpos * 0.08) * 8.0) * 0.5 + 0.5;
		col = mix(albedo, albedo2, strata * 0.6 + big * 0.4) * (0.85 + 0.2 * fine);
	} else if (pattern == 13) { // canvas stripes
		col = mix(albedo, albedo2, step(0.5, fract(v_wpos.z * pattern_scale))) * (0.9 + 0.12 * big);
	} else if (pattern == 14) { // railing bars (cut out)
		float bars = step(0.2, fract(uv.x * 7.0));
		float rails = step(0.40, abs(v_lpos.y));
		if (bars > 0.5 && rails < 0.5) {
			discard;
		}
		col = albedo * (0.85 + 0.2 * big);
		col = mix(col, albedo2, smoothstep(0.6, 0.8, fbm(v_wpos * 3.0)));
	}

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = metallic_base;

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 glow = vec3(1.0, 0.62, 0.26) * (edge * edge * 5.0 + edge * fres * 6.0);
	EMISSION = emission_color * emission_energy + glow;
}
