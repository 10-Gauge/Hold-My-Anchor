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
uniform vec4 mud_mean : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 sand_mean : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float tex_scale = 0.33;

// the diggable patch round the barge is its own mesh (DigField): this flag
// turns that mesh's vertices into the dug heights, and the flat ground leaves
// a rectangle out for it (in the spot's own space)
uniform bool field_mesh = false;
uniform sampler2D field_height : filter_linear, repeat_disable;
uniform vec2 field_size = vec2(48.0, 40.0);
uniform vec4 field_cut = vec4(0.0);
uniform vec2 cut_offset = vec2(0.0);
// the field draws only the chunks that have been dug, each its own mesh: where
// this one sits in the field. The flats leave out just those chunks (mask).
instance uniform vec2 chunk_offset = vec2(0.0);
uniform bool use_field_mask = false;
uniform sampler2D field_mask : filter_nearest, repeat_disable;
// the soft mud (spot space): darker and wetter, with a ragged natural edge
uniform vec4 soft_rect = vec4(0.0);
// tops of buried salvage that have been dug clear: don't draw mud over them.
// xz centre and half size, then yaw, the height of the top, and 1 once it's
// been dug down to (before that the mud over it just shows rust stains)
uniform vec4 lid_rect[4];
uniform vec4 lid_info[4];

varying vec3 world_pos;
varying vec2 local_xz;
varying float dug;
varying vec3 base_n;
varying vec2 field_uv;
varying vec2 field_xz;

// Whole-number hash. The usual fract(sin()) one rounds differently on either
// side of a grid line on some cards, which drew hard straight edges on the mud.
float hash(vec2 p) {
	ivec2 q = ivec2(round(p * 10.0));
	uint h = uint(q.x) * 374761393u + uint(q.y) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = (h ^ (h >> 16u)) * 2246822519u;
	return float((h ^ (h >> 13u)) >> 8u) / 16777216.0;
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
	dug = 0.0;
	field_uv = vec2(0.0);
	field_xz = vec2(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	if (field_mesh) {
		vec2 ts = vec2(textureSize(field_height, 0));
		vec2 fxz = VERTEX.xz + chunk_offset;
		vec2 uv = fxz / field_size + 0.5;
		vec2 tuv = (uv * (ts - 1.0) + 0.5) / ts;
		vec2 e = 1.0 / ts;
		float h = textureLod(field_height, tuv, 0.0).r;
		float hl = textureLod(field_height, tuv - vec2(e.x, 0.0), 0.0).r;
		float hr = textureLod(field_height, tuv + vec2(e.x, 0.0), 0.0).r;
		float hd = textureLod(field_height, tuv - vec2(0.0, e.y), 0.0).r;
		float hu = textureLod(field_height, tuv + vec2(0.0, e.y), 0.0).r;
		vec2 cell = field_size / (ts - 1.0);
		n = normalize(vec3((hl - hr) / (2.0 * cell.x), 1.0, (hd - hu) / (2.0 * cell.y)));
		VERTEX.y += h;
		NORMAL = n;
		dug = h;
		field_uv = tuv;
		field_xz = fxz;
	}
	local_xz = (field_mesh ? field_xz : VERTEX.xz) + cut_offset;
	base_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	if (field_cut.z > field_cut.x && local_xz.x > field_cut.x && local_xz.x < field_cut.z
			&& local_xz.y > field_cut.y && local_xz.y < field_cut.w) {
		if (!use_field_mask) {
			discard;
		}
		vec2 muv = (local_xz - field_cut.xy) / (field_cut.zw - field_cut.xy);
		if (textureLod(field_mask, muv, 0.0).r > 0.5) {
			discard;
		}
	}
	float stain = 0.0;
	if (field_mesh) {
		for (int l = 0; l < 4; l++) {
			if (lid_rect[l].z <= 0.0) {
				continue;
			}
			vec2 d = p - lid_rect[l].xy;
			float c = cos(lid_info[l].x);
			float s = sin(lid_info[l].x);
			vec2 q = abs(vec2(c * d.x - s * d.y, s * d.x + c * d.y));
			vec2 out_d = max(q - lid_rect[l].zw, vec2(0.0));
			// rust bleeding up through the mud over something buried
			float near_it = 1.0 - smoothstep(0.0, 1.2, length(out_d));
			stain = max(stain, near_it * (0.55 + 0.45 * fbm(p * 1.7 + float(l) * 7.0)));
			// only the skin of mud lying on its top is cut away; the walls dug
			// down beside it stay solid, or you'd see out under the world
			if (lid_info[l].z > 0.5 && world_pos.y <= lid_info[l].y + 0.07 && world_pos.y >= lid_info[l].y - 0.06
					&& q.x < lid_rect[l].z - 0.03 && q.y < lid_rect[l].w - 0.03) {
				discard;
			}
		}
	}
	// how far down this bit of mud has been dug (or heaped up), and how steep
	float below = clamp(-dug / 0.6, 0.0, 1.0);
	// a dark smudge on the flats just round the lip of a hole
	float lip = 0.0;
	if (field_mesh && dug > -0.06) {
		vec2 e = 2.0 / vec2(textureSize(field_height, 0));
		float lo = min(min(textureLod(field_height, field_uv + vec2(e.x, 0.0), 0.0).r,
				textureLod(field_height, field_uv - vec2(e.x, 0.0), 0.0).r),
				min(textureLod(field_height, field_uv + vec2(0.0, e.y), 0.0).r,
				textureLod(field_height, field_uv - vec2(0.0, e.y), 0.0).r));
		lip = smoothstep(-0.03, -0.25, lo);
	}
	float heaped = clamp(dug / 0.3, 0.0, 1.0);
	float steep = 1.0 - smoothstep(0.55, 0.95, base_n.y);
	float rim = clamp(abs(dug) * 12.0, 0.0, 1.0);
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
		vec3 m1 = texture(mud_albedo, uv1).rgb / max(mud_mean.rgb, vec3(0.02));
		vec3 m2 = texture(mud_albedo, uv2).rgb / max(mud_mean.rgb, vec3(0.02));
		vec3 s1 = texture(sand_albedo, uv1).rgb / max(sand_mean.rgb, vec3(0.02));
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

	// freshly turned mud is darker; deeper down it's wet, cold grey clay;
	// thrown-up spoil is lumpier and a touch lighter where it's drying
	col *= 1.0 - rim * 0.18;
	col = mix(col, col * vec3(0.45, 0.43, 0.45), below);
	col *= 1.0 - lip * 0.3;
	col = mix(col, col * vec3(1.15, 0.72, 0.45), stain * 0.55);
	col *= 1.0 - steep * 0.22;
	// the soft mud the crew can dig is wetter and darker than the packed flats,
	// with a cut line round its edge
	// the soft mud the crew can dig is wetter and darker than the packed flats;
	// it peters out raggedly, like a real patch of silt, rather than at a line
	float soft_edge = 0.0;
	if (soft_rect.z > soft_rect.x) {
		vec2 lo = local_xz - soft_rect.xy;
		vec2 hi = soft_rect.zw - local_xz;
		float inside_m = min(min(lo.x, lo.y), min(hi.x, hi.y));
		float wob = (fbm(local_xz * 0.05 + 11.0) - 0.5) * 8.0 + (noise(local_xz * 0.6) - 0.5) * 1.2;
		float e = inside_m - 3.0 + wob;
		soft_edge = smoothstep(-1.0, 4.0, e);
		col = mix(col, col * vec3(0.8, 0.76, 0.74), soft_edge);
		// drier, paler sand where it gives way to the packed flats
		float fringe = (1.0 - smoothstep(0.0, 3.0, abs(e + 1.5))) * (1.0 - below);
		col = mix(col, col * vec3(1.12, 1.08, 1.0), fringe * 0.4);
		wet *= 1.0 - fringe * 0.5;
	}
	col = mix(col, col * vec3(1.08, 1.04, 1.0), heaped * 0.5);
	wet = max(wet, max(below * 0.95, rim * 0.5));
	wet = max(wet, steep * 0.6);
	wet = max(wet, soft_edge * 0.45);
	wet = max(wet, max(stain * 0.7, lip * 0.5));

	ALBEDO = col;
	// wet, but not a mirror: the sun blew out to white on the walls of a hole
	ROUGHNESS = mix(0.95, 0.42, wet);
	SPECULAR = mix(0.3, 0.5, wet);

	// fake ripple normal from the same pattern
	float d = 0.05;
	float r_x = sin((ripple_dir + d) * 4.0 + mid * 6.0) - sin((ripple_dir - d) * 4.0 + mid * 6.0);
	float flat_k = 1.0 - rim;
	vec3 n = normalize(base_n + vec3((r_x * ripple_strength * 0.3 * flat_k + tex_n.x) * base_n.y, 0.0, (r_x * ripple_strength * flat_k - tex_n.y) * base_n.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

