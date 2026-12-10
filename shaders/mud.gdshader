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
// photo-scanned mud and damp sand (CC0, Poly Haven), blended at two scales
// so the repeat doesn't show across the flats
uniform bool use_tex = false;
uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_scale = 0.33;

// dig holes cut through the flats where big salvage is being dug out:
// xz centre, half-size along the item's own x and z, and its yaw
uniform vec4 holes[3];
uniform float hole_yaw[3];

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
	// open holes where the crew is digging, with a dark wet ring round each
	float rim = 0.0;
	for (int h = 0; h < 3; h++) {
		if (holes[h].z <= 0.0) {
			continue;
		}
		vec2 d = p - holes[h].xy;
		float c = cos(hole_yaw[h]);
		float s = sin(hole_yaw[h]);
		vec2 l = vec2(c * d.x - s * d.y, s * d.x + c * d.y);
		float e = length(l / holes[h].zw);
		if (e < 1.0) {
			discard;
		}
		rim = max(rim, 1.0 - smoothstep(1.0, 1.35, e));
	}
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

	vec3 tex_n = vec3(0.0, 0.0, 1.0);
	if (use_tex) {
		vec2 uv1 = p * tex_scale;
		vec2 uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * tex_scale * 0.37 + 0.31;
		float sand_k = smoothstep(0.58, 0.8, big + mid * 0.2);
		vec3 m1 = texture(mud_albedo, uv1).rgb / max(textureLod(mud_albedo, vec2(0.5), 12.0).rgb, vec3(0.02));
		vec3 m2 = texture(mud_albedo, uv2).rgb / max(textureLod(mud_albedo, vec2(0.5), 12.0).rgb, vec3(0.02));
		vec3 s1 = texture(sand_albedo, uv1).rgb / max(textureLod(sand_albedo, vec2(0.5), 12.0).rgb, vec3(0.02));
		vec3 detail_col = mix(m1 * 0.65 + m2 * 0.35, s1, sand_k);
		col *= clamp(detail_col, vec3(0.3), vec3(1.8));
		vec3 n1 = texture(mud_normal, uv1).rgb * 2.0 - 1.0;
		vec3 n2 = texture(mud_normal, uv2).rgb * 2.0 - 1.0;
		vec3 ns = texture(sand_normal, uv1).rgb * 2.0 - 1.0;
		tex_n = normalize(mix(n1 * 0.65 + n2 * 0.35, ns, sand_k));
	}

	// wet patches: darker and shiny
	float wet = smoothstep(0.45, 0.25, big + (mid - 0.5) * 0.4) * wetness;
	col *= 1.0 - wet * 0.25;

	// footprint-ish scuffs and a darker skirt around the barge
	float near_barge = 1.0 - smoothstep(6.0, 14.0, length((p - barge_center.xz) * vec2(1.0, 0.7)));
	col *= 1.0 - near_barge * 0.15;

	// freshly dug mud round a hole: darker and wetter
	col *= 1.0 - rim * 0.4;
	wet = max(wet, rim * 0.9);

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.12, wet);
	SPECULAR = mix(0.3, 0.7, wet);

	// fake ripple normal from the same pattern
	float d = 0.05;
	float r_x = sin((ripple_dir + d) * 4.0 + mid * 6.0) - sin((ripple_dir - d) * 4.0 + mid * 6.0);
	vec3 n = normalize(vec3(r_x * ripple_strength * 0.3 + tex_n.x, 1.0, r_x * ripple_strength - tex_n.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

