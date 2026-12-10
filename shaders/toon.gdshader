shader_type spatial;
render_mode cull_back;

// Shared cartoon material. Banded lighting with a soft terminator, a rim
// light, a chunky highlight on shiny things, and procedural surface detail
// (wood grain, rust, fabric, chipped paint...) so nothing needs UVs or
// texture files. Detail is in object space so it sticks to moving things.

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
// 0 plain, 1 wood, 2 rust, 3 fabric, 4 painted metal, 5 stone, 6 skin, 7 rope,
// 8 striped jumper (fabric with off-white bands)
uniform int pattern = 0;
uniform float pattern_scale = 1.0;
uniform float detail = 1.0;
uniform bool use_vertex_color = false;
uniform vec4 shadow_tint : source_color = vec4(0.42, 0.42, 0.62, 1.0);

varying vec3 obj_pos;
varying vec3 obj_nrm;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x),
			mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
			mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += noise3(p) * a;
		p = p * 2.07 + vec3(11.3, 5.7, 3.1);
		a *= 0.5;
	}
	return v;
}

// 2D coordinates on the face, picked from the dominant normal axis
vec2 face_uv(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y >= a.x && a.y >= a.z) return p.xz;
	if (a.x >= a.z) return p.zy;
	return p.xy;
}

vec3 surface(vec3 base, vec3 p, vec3 n, out float rough_out) {
	rough_out = roughness;
	vec3 col = base;
	vec2 uv = face_uv(p, n);
	float mott = fbm3(p * 1.3);
	if (pattern == 1) {
		// wood: long fibres, growth lines, the odd knot, darker plank seams
		vec2 w = uv * pattern_scale;
		float fibre = fbm3(vec3(w.x * 0.7, w.y * 9.0, 0.5));
		float lines = sin(w.y * 26.0 + fibre * 9.0) * 0.5 + 0.5;
		float knot = smoothstep(0.82, 0.9, noise3(vec3(w.x * 1.2, w.y * 4.0, 7.0)));
		float seam = smoothstep(0.035, 0.0, abs(fract(w.y * 4.0) - 0.5) - 0.465);
		col *= 0.82 + fibre * 0.32;
		col = mix(col, base * 0.62, lines * 0.28);
		col = mix(col, base * 0.45, knot * 0.6);
		col *= 1.0 - seam * 0.35;
	} else if (pattern == 2) {
		// rust: blotchy orange and brown with dark pits
		float blot = fbm3(p * 2.4 * pattern_scale);
		float pits = smoothstep(0.7, 0.78, noise3(p * 18.0 * pattern_scale));
		col = mix(base * 0.7, base * vec3(1.25, 1.05, 0.85), smoothstep(0.35, 0.65, blot));
		col = mix(col, vec3(0.75, 0.38, 0.12), smoothstep(0.62, 0.72, mott) * 0.45);
		col *= 1.0 - pits * 0.4;
		rough_out = 0.95;
	} else if (pattern == 3) {
		// knitted / woven cloth: fine rows plus a bit of grime
		vec2 k = uv * 42.0 * pattern_scale;
		float knit = abs(sin(k.x + sin(k.y * 0.5) * 0.8)) * abs(sin(k.y));
		col *= 0.9 + knit * 0.12;
		col *= 0.92 + mott * 0.14;
		rough_out = 1.0;
	} else if (pattern == 4) {
		// painted steel: chips showing rust, drips of grime running down
		float chip = fbm3(p * 3.2 * pattern_scale);
		float streak = fbm3(vec3(p.x * 5.0, p.y * 0.6, p.z * 5.0) * pattern_scale);
		col *= 0.94 + mott * 0.1;
		col = mix(col, col * 0.72, smoothstep(0.55, 0.75, streak) * 0.6);
		float chipped = smoothstep(0.68, 0.7, chip);
		col = mix(col, vec3(0.42, 0.22, 0.12), chipped * 0.85);
		col = mix(col, base * 1.15, smoothstep(0.64, 0.68, chip) * (1.0 - chipped) * 0.5);
		rough_out = mix(roughness, 0.95, chipped);
	} else if (pattern == 5) {
		// stone: speckles and blotches
		float speck = noise3(p * 22.0 * pattern_scale);
		col *= 0.8 + mott * 0.35;
		col *= 0.92 + speck * 0.14;
		col = mix(col, col * 0.6, smoothstep(0.78, 0.84, fbm3(p * 4.0 * pattern_scale)));
	} else if (pattern == 6) {
		// skin: rosy blotches and a hint of stubble-grime
		col = mix(col, col * vec3(1.08, 0.86, 0.84), smoothstep(0.45, 0.75, mott) * 0.5);
		col *= 0.96 + noise3(p * 30.0) * 0.06;
		rough_out = 0.6;
	} else if (pattern == 8) {
		vec2 k = uv * 42.0;
		float knit = abs(sin(k.x + sin(k.y * 0.5) * 0.8)) * abs(sin(k.y));
		float band = smoothstep(0.47, 0.53, fract(p.y * 7.0 * pattern_scale));
		col = mix(col, vec3(0.93, 0.91, 0.85), band);
		col *= 0.9 + knit * 0.12;
		col *= 0.93 + mott * 0.12;
		rough_out = 1.0;
	} else if (pattern == 7) {
		// rope: twisted strands
		float twist = sin((p.y * 30.0 + atan(p.x, p.z) * 3.0) * pattern_scale) * 0.5 + 0.5;
		col *= 0.75 + twist * 0.35;
	} else {
		// plain: soft mottling so flat colours don't look like plastic
		col *= 0.93 + mott * 0.12;
		col *= 0.97 + noise3(p * 16.0) * 0.05;
	}
	return mix(base, col, detail);
}

void vertex() {
	obj_pos = VERTEX;
	obj_nrm = NORMAL;
}

void fragment() {
	vec3 base = albedo.rgb;
	if (use_vertex_color) {
		base *= COLOR.rgb;
	}
	float r;
	ALBEDO = surface(base, obj_pos, obj_nrm, r);
	ROUGHNESS = r;
	METALLIC = 0.0;
	SPECULAR = 0.25 + metallic * 0.3;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// two bands and a soft terminator
	float band = smoothstep(-0.02, 0.06, ndl) * 0.55 + smoothstep(0.32, 0.38, ndl) * 0.25 + smoothstep(0.66, 0.72, ndl) * 0.2;
	float atten = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		atten = smoothstep(0.25, 0.45, ATTENUATION);
	}
	float lit = band * atten;
	// shaded side picks up a cool tint instead of just going dark
	vec3 shade = mix(shadow_tint.rgb * 0.35, vec3(1.0), lit);
	DIFFUSE_LIGHT += LIGHT_COLOR * shade / PI;

	// chunky highlight, bigger on rougher things
	vec3 h = normalize(LIGHT + VIEW);
	float shine = 1.0 - roughness;
	if (shine > 0.45) {
		float spec = smoothstep(0.5, 0.52, pow(max(dot(NORMAL, h), 0.0), mix(8.0, 90.0, shine)));
		SPECULAR_LIGHT += LIGHT_COLOR * spec * shine * 0.45 * lit;
	}
	// rim light on the lit side for that cel look
	float rim = smoothstep(0.62, 0.68, 1.0 - max(dot(NORMAL, VIEW), 0.0)) * smoothstep(0.0, 0.3, ndl);
	SPECULAR_LIGHT += LIGHT_COLOR * rim * 0.14 * atten;
}
