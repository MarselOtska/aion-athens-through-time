// AION era surface: architecture, ground and rock.
// Photographed texture sets are projected in world space and tinted by the
// material colour (each texel is divided by the set's mean colour first, so
// one plaster scan can serve every wall colour). Noise breaks up the tiling.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "era_common.gdshaderinc"

uniform int pattern = 0;
uniform vec3 albedo : source_color = vec3(0.8);
uniform vec3 albedo2 : source_color = vec3(0.6);
uniform float roughness_base = 0.85;
uniform float metallic_base = 0.0;
uniform float pattern_scale = 1.0;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

uniform bool textured = false;
uniform bool triplanar = false;
uniform bool detile = false;
uniform sampler2D tex_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tex_mean = vec3(0.5);
uniform float tex_metres = 2.0;
uniform float tex_contrast = 1.0;
uniform float normal_strength = 1.0;

varying vec3 v_wpos;
varying vec3 v_lpos;
varying vec3 v_wnrm;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_lpos = VERTEX;
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// One projected sample. T is the world direction of +u, up of -v.
void project(vec2 uv, vec3 T, vec3 up, vec3 n, float w, inout vec3 c, inout vec3 arm, inout vec3 wn) {
	vec3 s = texture(tex_diff, uv).rgb;
	vec3 a = texture(tex_arm, uv).rgb;
	vec2 g = texture(tex_nor, uv).rg * 2.0 - 1.0;
	if (detile) {
		vec2 uv2 = vec2(-uv.y, uv.x) * 0.73 + 0.37;
		float m = smoothstep(0.42, 0.58, vnoise(v_wpos * 0.55 + 3.1));
		s = mix(s, texture(tex_diff, uv2).rgb, m);
		a = mix(a, texture(tex_arm, uv2).rgb, m);
		g *= 1.0 - 0.35 * m;
	}
	g *= normal_strength;
	c += s * w;
	arm += a * w;
	wn += normalize(T * g.x + up * g.y + n) * w;
}

// A furnished room behind the glass, ray-marched in one step from the pane.
// Below 3.3 m it is a shop with stocked shelves, above that somebody's home.
vec3 room(vec3 wp, vec3 n, vec3 ray, out float light_on) {
	vec3 side = vec3(abs(n.z), 0.0, abs(n.x));
	vec2 size = vec2(3.4, 3.3);
	vec2 q = vec2(dot(wp, side), wp.y);
	vec2 cell = floor(q / size);
	vec2 p = q - cell * size;
	float h = hash12(cell + floor(dot(wp, abs(n)) * 0.2) * 17.0);
	bool shop = cell.y < 0.5;
	float depth = shop ? 3.2 : 4.0;
	vec3 d = vec3(dot(ray, side), ray.y, max(dot(ray, -n), 0.02));
	vec3 inv = 1.0 / (abs(d) + 1e-4);
	float tx = (d.x > 0.0 ? size.x - p.x : p.x) * inv.x;
	float ty = (d.y > 0.0 ? size.y - 0.25 - p.y : p.y - 0.1) * inv.y;
	float tz = depth * inv.z;
	float t = min(tx, min(max(ty, 0.0), tz));
	vec3 hit = vec3(p, 0.0) + d * t;
	vec3 wall = mix(vec3(0.52, 0.42, 0.30), vec3(0.34, 0.38, 0.38), step(0.55, h));
	vec3 c = wall;
	if (t == ty) {
		c = d.y > 0.0 ? wall * 1.15 : vec3(0.20, 0.13, 0.08) * (0.8 + 0.4 * step(0.5, fract(hit.x * 5.0)));
	} else {
		float along = t == tz ? hit.x : hit.z;
		float kind = hash12(vec2(floor((dot(wp, side) + 2.0) / 9.0), dot(n, vec3(3.0, 0.0, 5.0))));
		if (shop && kind < 0.3 && hit.y < 2.1 && hit.y > 0.75) { // clothes on a rail
			float g = along * 11.0;
			float id = floor(g) + cell.x * 40.0;
			float drop = 1.0 + 0.45 * hash12(vec2(id, 2.0));
			vec3 dye = mix(vec3(0.42, 0.36, 0.28), vec3(0.10, 0.14, 0.20), hash12(vec2(id, 7.0)));
			dye = mix(dye, vec3(0.36, 0.13, 0.08), step(0.8, hash12(vec2(id, 5.0))));
			c = hit.y > 2.1 - drop ? dye * (0.45 + 0.55 * sin(fract(g) * PI)) : wall * 0.5;
			if (hit.y > 2.06) { c = vec3(0.4); }
		} else if (shop && kind >= 0.3 && kind < 0.55) { // a cafe: dado, mirror, bottles
			c = hit.y < 1.05 ? vec3(0.13, 0.08, 0.05) * (0.8 + 0.3 * step(0.06, fract(along * 2.2))) : wall;
			if (t == tz && hit.y > 1.25 && hit.y < 2.2 && abs(along - 1.7) < 1.2) {
				float g = along * 13.0;
				float id = floor(g) + cell.x * 40.0;
				float row = fract((hit.y - 1.25) / 0.475);
				vec2 b = vec2(fract(g) - 0.5, row);
				float body = step(abs(b.x), row < 0.55 ? 0.33 : 0.12) * step(row, 0.6 + 0.3 * hash12(vec2(id, 3.0)));
				vec3 liquor = mix(vec3(0.30, 0.14, 0.03), vec3(0.05, 0.14, 0.07), step(0.55, hash12(vec2(id, floor((hit.y - 1.25) / 0.475)))));
				c = mix(vec3(0.20, 0.19, 0.17), liquor, body);
				if (row < 0.05) { c = vec3(0.16, 0.10, 0.06); }
			}
		} else if (shop && kind >= 0.8 && hit.y < 2.45) { // pottery, each pot with air around it
			vec2 g = vec2(along * 3.6, hit.y / 0.49);
			vec2 id = floor(g) + vec2(cell.x * 57.0, h * 31.0);
			vec2 q = vec2(fract(g.x) - 0.5, fract(g.y));
			float prof = 0.13 + (0.12 + 0.12 * hash12(id)) * sin(clamp(q.y / 0.7, 0.0, 1.0) * PI * (0.7 + 0.3 * hash12(id + 2.0)));
			float pot = step(abs(q.x), prof) * step(q.y, 0.45 + 0.3 * hash12(id + 5.0));
			vec3 clay = mix(vec3(0.50, 0.24, 0.12), vec3(0.55, 0.52, 0.45), step(0.5, hash12(id + 8.0)));
			clay = mix(clay, vec3(0.10, 0.22, 0.34), step(0.75, hash12(id + 11.0)) * step(0.5, fract(q.y * 7.0)));
			c = mix(wall * 0.7, clay * sqrt(max(1.0 - pow(q.x / prof, 2.0), 0.05)), pot);
			if (q.y < 0.05) { c = vec3(0.26, 0.17, 0.10); }
		} else if (shop && hit.y < 2.45) {
			float row = floor(hit.y / 0.42);
			float ry = fract(hit.y / 0.42);
			float n_items = 6.0 + floor(hash12(vec2(row, h * 91.0)) * 9.0) + 8.0;
			float ix = floor(along * n_items);
			vec2 id = vec2(ix + cell.x * 57.0, row + h * 31.0);
			float tall = 0.35 + 0.5 * hash12(id + 3.0);
			float inside = step(0.08, fract(along * n_items)) * step(ry, tall) * step(0.09, ry);
			vec3 hue = mix(vec3(0.42, 0.17, 0.10), vec3(0.62, 0.55, 0.42), step(0.35, hash12(id)));
			hue = mix(hue, vec3(0.12, 0.20, 0.24), step(0.72, hash12(id + 21.0)));
			c = mix(vec3(0.10, 0.065, 0.04), hue * (0.25 + 0.45 * hash12(id + 9.0)), inside);
			if (ry < 0.09) { c = vec3(0.30, 0.20, 0.12); }
		} else if (!shop) {
			vec2 f = vec2(along - 1.5, hit.y - 1.75);
			if (abs(f.x) < 0.42 && abs(f.y) < 0.3) { c = vec3(0.12, 0.08, 0.05) + 0.25 * hash12(floor(f * 9.0) + h * 40.0); }
			if (hit.y < 0.85) { c *= 0.45; }
		}
	}
	light_on = shop ? step(0.25, h) : step(0.72, h);
	vec2 to_lamp = vec2(hit.y - 2.7, hit.z - depth * 0.5);
	return c * (0.35 + 1.1 / (1.0 + dot(to_lamp, to_lamp)));
}

void fragment() {
	float edge = chronos_mask(v_wpos);
	if (edge < 0.0) {
		discard;
	}

	vec3 n = normalize(v_wnrm);
	vec3 an = abs(n);
	float big = fbm(v_wpos * 0.5);
	vec3 col = albedo;
	float rough = roughness_base;
	float ao = 1.0;
	vec3 wn = n;
	vec3 tint = vec3(1.0);
	float lamp = 0.0;

	if (textured) {
		vec3 c = vec3(0.0);
		vec3 arm = vec3(0.0);
		wn = vec3(0.0);
		float k = pattern_scale / tex_metres;
		if (triplanar) {
			vec3 w = pow(an, vec3(5.0));
			w /= w.x + w.y + w.z;
			if (w.x > 0.02) { project(vec2(v_wpos.z, -v_wpos.y) * k, vec3(0.0, 0.0, 1.0), vec3(0.0, 1.0, 0.0), n, w.x, c, arm, wn); }
			if (w.y > 0.02) { project(v_wpos.xz * k, vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, -1.0), n, w.y, c, arm, wn); }
			if (w.z > 0.02) { project(vec2(v_wpos.x, -v_wpos.y) * k, vec3(1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0), n, w.z, c, arm, wn); }
			float tw = step(0.02, w.x) * w.x + step(0.02, w.y) * w.y + step(0.02, w.z) * w.z;
			c /= tw;
			arm /= tw;
		} else if (pattern == 6) {
			float ang = atan(v_lpos.z, v_lpos.x);
			project(vec2(ang * 0.5 * k, -v_wpos.y * k), vec3(-n.z, 0.0, n.x), vec3(0.0, 1.0, 0.0), n, 1.0, c, arm, wn);
		} else if (pattern == 3 && an.y < 0.995 && an.y > 0.2) {
			// Roof tiles run down the slope, whichever way it faces.
			if (an.x > an.z) {
				project(vec2(v_wpos.z, sign(n.x) * v_wpos.x / an.y) * k, vec3(0.0, 0.0, 1.0), normalize(vec3(-sign(n.x), 0.6, 0.0)), n, 1.0, c, arm, wn);
			} else {
				project(vec2(v_wpos.x, sign(n.z) * v_wpos.z / an.y) * k, vec3(1.0, 0.0, 0.0), normalize(vec3(0.0, 0.6, -sign(n.z))), n, 1.0, c, arm, wn);
			}
		} else if (an.y > 0.6) {
			project(v_wpos.xz * k, vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, -1.0), n, 1.0, c, arm, wn);
		} else {
			vec3 T = an.x > an.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
			float h = dot(v_wpos, T);
			if (pattern == 4) { // boards stand upright on walls and doors
				project(vec2(v_wpos.y, h) * k, vec3(0.0, 1.0, 0.0), -T, n, 1.0, c, arm, wn);
			} else {
				project(vec2(h, -v_wpos.y) * k, T, vec3(0.0, 1.0, 0.0), n, 1.0, c, arm, wn);
			}
		}
		tint = mix(vec3(1.0), clamp(c / tex_mean, 0.0, 2.6), tex_contrast);
		ao = arm.r;
		rough = clamp(roughness_base * mix(0.75, 1.2, arm.g), 0.05, 1.0);
		wn = normalize(wn);
	}

	if (pattern == 0) { // plaster: repainted patches, street grime, rain streaks
		col = albedo * (0.86 + 0.26 * big);
		float patch_mask = smoothstep(0.60, 0.64, fbm(v_wpos * 0.9 + 7.0) + (tint.g - 1.0) * 0.05);
		col = mix(col, albedo2, patch_mask * 0.28);
		float grime = 1.0 - smoothstep(0.0, 1.3, v_wpos.y + (big - 0.5) * 1.4);
		col *= 1.0 - grime * 0.35;
		col *= 1.0 - 0.16 * smoothstep(0.55, 0.9, vnoise(vec3(v_wpos.x * 3.0, v_wpos.y * 0.25, v_wpos.z * 3.0)));
	} else if (pattern == 1) { // paving: worn, darker in the joints and by the walls
		col = mix(albedo, albedo2, smoothstep(0.35, 0.7, big) * 0.6);
		rough = clamp(rough - 0.12 * smoothstep(0.45, 0.7, fbm(v_wpos * 0.8 + 11.0)), 0.2, 1.0);
	} else if (pattern == 2 || pattern == 15) {
		col = mix(albedo, albedo2, smoothstep(0.35, 0.75, big) * 0.45);
	} else if (pattern == 3) {
		col = mix(albedo, albedo2, smoothstep(0.52, 0.72, big) * 0.45);
	} else if (pattern == 4) {
		col = mix(albedo, albedo2, smoothstep(0.3, 0.7, vnoise(v_wpos * vec3(2.0, 0.4, 2.0))) * 0.5);
	} else if (pattern == 5) { // cut stone with warm staining
		col = mix(albedo, albedo2, smoothstep(0.45, 0.75, fbm(v_wpos * vec3(1.3, 0.6, 1.3))) * 0.55) * 0.8;
	} else if (pattern == 6) { // Doric flutes, cut into the normal
		float x = atan(v_lpos.z, v_lpos.x) * 20.0 / TAU;
		float f = fract(x) * 2.0 - 1.0;
		float keep = 1.0 - smoothstep(0.15, 0.5, fwidth(v_wpos.y) * 4.0);
		vec3 T = normalize(vec3(-n.z, 0.0, n.x));
		wn = normalize(wn - T * f * 0.75 * keep);
		ao *= mix(0.86, 0.68 + 0.32 * f * f, keep);
		col = mix(albedo, albedo2, smoothstep(0.45, 0.75, fbm(v_wpos * vec3(1.3, 0.4, 1.3))) * 0.5) * 0.8;
	} else if (pattern == 7) {
		col = mix(albedo, albedo2, smoothstep(0.35, 0.75, big));
		if (era > 0.9) { // the Way: pale, packed by feet and wheels, edges lost in dust
			float off = abs(v_wpos.x - 0.8 - (v_wpos.z + 40.0) * 0.087);
			float way = 1.0 - smoothstep(2.6, 4.8, off + (fbm(v_wpos * 1.1) - 0.5) * 2.4);
			float ruts = smoothstep(0.16, 0.0, abs(off - 0.75) + (big - 0.5) * 0.12);
			col = mix(col, vec3(0.47, 0.35, 0.215) * (0.9 + 0.2 * big), way * 0.85) * (1.0 - ruts * 0.22);
		}
	} else if (pattern == 8) {
		col = albedo * (0.90 + 0.16 * big);
	} else if (pattern == 9) {
		col = mix(albedo * (0.85 + 0.2 * big), albedo2, smoothstep(0.55, 0.8, fbm(v_wpos * 2.0)));
	} else if (pattern == 10) { // window glass
		col = albedo * (0.9 + 0.2 * big);
		rough = min(roughness_base, 0.12);
		wn = normalize(n + (vec3(vnoise(v_wpos * 1.7), vnoise(v_wpos * 1.7 + 9.0), vnoise(v_wpos * 1.7 + 17.0)) - 0.5) * 0.03);
	} else if (pattern == 11) {
		col = mix(albedo, albedo2, smoothstep(0.3, 0.8, fbm(v_wpos * 2.5))) * (0.7 + 0.4 * vnoise(v_wpos * 9.0));
	} else if (pattern == 12) { // limestone: pale faces, dry grass where it is flat
		float strata = sin(v_wpos.y * 0.9 + fbm(v_wpos * 0.08) * 8.0) * 0.5 + 0.5;
		col = mix(albedo, albedo2, strata * 0.35 + big * 0.4);
		float flat_top = smoothstep(0.62, 0.86, wn.y + (big - 0.5) * 0.5);
		col = mix(col, vec3(0.20, 0.17, 0.075) * (0.7 + 0.6 * fbm(v_wpos * 0.21)), flat_top * 0.75);
	} else if (pattern == 13) { // canvas
		col = mix(albedo, albedo2, step(0.5, fract(v_wpos.z * pattern_scale))) * (0.86 + 0.2 * big);
	} else if (pattern == 14) { // railing bars (cut out)
		float along = an.x > an.z ? v_wpos.z : v_wpos.x;
		if (step(0.2, fract(along * 7.0)) > 0.5 && step(0.40, abs(v_lpos.y)) < 0.5) {
			discard;
		}
		col = mix(albedo * (0.85 + 0.2 * big), albedo2, smoothstep(0.6, 0.8, fbm(v_wpos * 3.0)));
	} else if (pattern == 16) { // distant apartment blocks: floors, windows, balconies
		col = albedo * (0.8 + 0.3 * big);
		if (an.y < 0.5) {
			vec2 f = vec2((an.x > an.z ? v_wpos.z : v_wpos.x) / 2.8, v_wpos.y / 3.1);
			vec2 id = floor(f);
			vec2 q = fract(f);
			float h = hash12(id + floor(v_wpos.xz * 0.05));
			float win = step(0.2, q.x) * step(q.x, 0.78) * step(0.28, q.y) * step(q.y, 0.86);
			float slab = 1.0 - step(0.10, q.y);
			col = mix(col, mix(vec3(0.05, 0.06, 0.07), vec3(0.20, 0.17, 0.12), h * h), win * 0.85);
			col *= 1.0 - slab * 0.35;
			rough = mix(rough, 0.25, win);
			lamp = win * step(0.95, h);
		} else {
			col *= 0.8;
		}
	} else if (pattern == 17) { // the wider basin: town or fields low, scrub on slopes
		vec2 cell = v_wpos.xz / 4.0;
		float h = hash12(floor(cell));
		float low = 1.0 - smoothstep(14.0, 46.0, v_wpos.y + (fbm(v_wpos * 0.012) - 0.5) * 50.0);
		float steep = smoothstep(0.90, 0.80, n.y);
		float town = low * (1.0 - steep) * step(0.35, h);
		vec3 land = mix(vec3(0.085, 0.10, 0.045), vec3(0.24, 0.20, 0.13), fbm(v_wpos * 0.03));
		col = mix(land, mix(albedo2, albedo, hash12(floor(cell) + 7.0)), town * 0.9);
	}

	vec3 inner = vec3(0.0);
	if (pattern == 18) {
		float on;
		vec3 ray = normalize(v_wpos - CAMERA_POSITION_WORLD);
		inner = room(v_wpos, n, ray, on);
		vec3 lampc = vec3(1.0, 0.72, 0.44);
		inner *= mix(vec3(0.10, 0.115, 0.13), lampc * 0.55, on);
		col = vec3(0.012);
		rough = 0.05;
		if (v_wpos.y > 3.3) { // painted casement and a curtain just behind the glass
			vec2 u = vec2((an.x > an.z ? v_lpos.z : v_lpos.x), v_lpos.y);
			float hw = hash12(floor(v_wpos.zy / vec2(0.9, 3.3)) + 5.0);
			float cover = 0.12 + 0.34 * hw;
			if (abs(u.x) > 0.47 - cover) {
				float fold = 0.65 + 0.35 * sin(u.x * 95.0 + sin(v_wpos.y * 2.0));
				inner = vec3(0.30, 0.27, 0.22) * fold * (0.35 + 0.5 * on);
			}
			if (abs(u.x) < 0.028 || abs(u.x) > 0.435 || abs(u.y) > 0.85 || abs(u.y - 0.42) < 0.025) {
				inner = vec3(0.0);
				col = vec3(0.52, 0.48, 0.40);
				rough = 0.6;
			}
		}
	} else if (pattern == 19) { // slatted shutters
		float s = fract(v_wpos.y * 15.0);
		col = mix(albedo, albedo2, smoothstep(0.5, 0.75, fbm(v_wpos * 1.7)) * 0.6) * (0.45 + 0.6 * smoothstep(0.0, 0.45, s));
		wn = normalize(wn + vec3(0.0, 0.6, 0.0) * (1.0 - s));
	} else if (pattern == 20) { // magazine covers and packets, clipped in rows
		vec2 g = vec2(an.x > an.z ? v_wpos.z : v_wpos.x, v_wpos.y) / vec2(0.19, 0.26);
		vec2 id = floor(g);
		vec2 q = fract(g);
		vec3 hue = 0.5 + 0.5 * cos(6.283 * (hash12(id) + vec3(0.0, 0.33, 0.67)));
		hue = mix(vec3(dot(hue, vec3(0.33))), hue, 0.45); // sun-faded print
		col = mix(hue * 0.42 + 0.04, vec3(0.5), step(0.74, q.y) * step(0.35, hash12(id + 4.0)));
		col = mix(col, vec3(0.32, 0.23, 0.18), step(length((q - vec2(0.5, 0.4)) * vec2(1.0, 0.8)), 0.24) * step(0.4, hash12(id + 8.0)));
		col *= step(0.05, q.x) * step(0.05, q.y) * 0.95 + 0.05;
		rough = 0.35;
	}

	ALBEDO = clamp(col * tint, 0.0, 0.95);
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = metallic_base;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = inner + emission_color * emission_energy + vec3(1.0, 0.62, 0.3) * lamp * 0.8 + chronos_glow(edge, NORMAL, VIEW);
}
