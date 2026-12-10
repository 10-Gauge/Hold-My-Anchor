shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Low-tide mudflat: patchy colour, wet glossy streaks, sand ripples and the
// odd shell fleck. All procedural so it tiles across any size of ground.

uniform vec4 mud_dark : source_color = vec4(0.32, 0.25, 0.18, 1.0);
uniform vec4 mud_light : source_color = vec4(0.58, 0.48, 0.35, 1.0);
uniform vec4 sand : source_color = vec4(0.72, 0.63, 0.47, 1.0);
uniform vec4 algae : source_color = vec4(0.28, 0.35, 0.18, 1.0);
uniform float wetness = 0.6;
uniform float ripple_strength = 0.15;
uniform vec3 barge_center = vec3(0.0, 0.0, 0.0);

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += noise(p) * a;
		p = p * 2.03 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float big = fbm(p * 0.04);
	float mid = fbm(p * 0.25 + 3.0);
	float fine = noise(p * 4.0);

	// sand ripples running roughly across the flats
	float ripple_dir = dot(p, normalize(vec2(0.3, 1.0)));
	float ripple = sin(ripple_dir * 4.0 + mid * 6.0) * 0.5 + 0.5;

	vec3 col = mix(mud_dark.rgb, mud_light.rgb, smoothstep(0.3, 0.7, big));
	col = mix(col, sand.rgb, smoothstep(0.62, 0.8, big + mid * 0.2) * 0.8);
	col = mix(col, algae.rgb, smoothstep(0.62, 0.75, mid) * (1.0 - smoothstep(0.5, 0.7, big)) * 0.6);
	col *= 0.95 + ripple * 0.05 + fine * 0.05;

	// little white shell flecks
	vec2 cell = floor(p * 14.0);
	float shell = step(0.9975, hash(cell));
	float in_cell = 1.0 - smoothstep(0.15, 0.3, length(fract(p * 14.0) - 0.5));
	col = mix(col, vec3(0.88, 0.84, 0.76), shell * in_cell * 0.7);

	// pebbles and crab holes
	vec2 pc = floor(p * 5.0);
	float pr = hash(pc + 3.7);
	float pd = length(fract(p * 5.0) - 0.5 - (vec2(hash(pc + 1.1), hash(pc + 2.3)) - 0.5) * 0.5);
	float pebble = step(0.97, pr) * (1.0 - smoothstep(0.07, 0.1, pd));
	col = mix(col, vec3(0.5, 0.47, 0.42) * (0.8 + hash(pc) * 0.4), pebble);
	float hole = step(0.985, hash(pc + 9.0)) * (1.0 - smoothstep(0.03, 0.05, pd));
	col = mix(col, vec3(0.12, 0.09, 0.06), hole);

	// wet patches: darker and shiny
	float wet = smoothstep(0.45, 0.25, big + (mid - 0.5) * 0.4) * wetness;
	col *= 1.0 - wet * 0.25;

	// footprint-ish scuffs and a darker skirt around the barge
	float near_barge = 1.0 - smoothstep(6.0, 14.0, length((p - barge_center.xz) * vec2(1.0, 0.7)));
	col *= 1.0 - near_barge * 0.15;

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.12, wet);
	SPECULAR = mix(0.3, 0.7, wet);

	// fake ripple normal from the same pattern
	float d = 0.05;
	float r_x = sin((ripple_dir + d) * 4.0 + mid * 6.0) - sin((ripple_dir - d) * 4.0 + mid * 6.0);
	vec3 n = normalize(vec3(r_x * ripple_strength * 0.3, 1.0, r_x * ripple_strength));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

uniform vec4 shadow_tint : source_color = vec4(0.42, 0.42, 0.62, 1.0);

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.02, 0.06, ndl) * 0.55 + smoothstep(0.32, 0.38, ndl) * 0.25 + smoothstep(0.66, 0.72, ndl) * 0.2;
	float atten = LIGHT_IS_DIRECTIONAL ? smoothstep(0.25, 0.45, ATTENUATION) : ATTENUATION;
	float lit = band * atten;
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(shadow_tint.rgb * 0.35, vec3(1.0), lit) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float shine = 1.0 - ROUGHNESS;
	float spec = smoothstep(0.55, 0.6, pow(max(dot(NORMAL, h), 0.0), mix(6.0, 60.0, shine)));
	SPECULAR_LIGHT += LIGHT_COLOR * spec * shine * 0.5 * lit;
}
