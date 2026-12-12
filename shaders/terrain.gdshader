shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

// Island ground and seabed: sand on the beaches and under the sea, grass (or
// none) inland, bare rock wherever it's steep, ash up a volcano, and painted
// paths. Sunlight ripples over everything under the surface.
//
// Everything's sampled in the mesh's own space, which is the spot's own space,
// so the textures don't swim as the sea rocks the scenery.

uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bed_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bed_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 sand_tint = vec3(1.0);
uniform vec3 grass_tint = vec3(1.0);
uniform vec3 rock_tint = vec3(1.0);
uniform vec3 bed_tint = vec3(1.0);
uniform vec3 path_tint = vec3(1.0);
uniform vec3 ash_tint = vec3(0.3, 0.29, 0.28);

uniform float sand_scale = 0.22;
uniform float grass_scale = 0.18;
uniform float rock_scale = 0.07;
uniform float bed_scale = 0.16;
uniform float path_scale = 0.3;

uniform float sea_y = 1.35;
// sand up to about here, then grass (where it's flat enough to hold)
uniform float beach_top = 3.4;
uniform float grass_amount = 1.0;
// how upright the ground has to be (normal y) for grass, and below which it's rock
uniform float grass_flat = 0.86;
uniform float rock_flat = 0.7;
// ash above here (the volcano's upper slopes)
uniform float ash_from = 1000.0;
// under the sea the seabed texture takes over below this
uniform float bed_below = 0.0;
uniform float caustics = 1.0;
// brighter spots of sunlight dancing on the bottom fade out this deep
uniform float caustic_depth = 18.0;

varying vec3 v_pos;
varying vec3 v_nrm;
varying vec4 v_col;

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
	v_col = COLOR;
}

// A tileable water caustic (after joltz0r's classic): bright wobbly lines.
float caustic(vec2 uv, float t) {
	vec2 p = mod(uv * 6.28318, 6.28318) - 250.0;
	vec2 i = p;
	float c = 1.0;
	float inten = 0.005;
	for (int n = 0; n < 4; n++) {
		float tt = t * (1.0 - (3.5 / float(n + 1)));
		i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / inten), p.y / (cos(i.y + tt) / inten)));
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return pow(abs(c), 8.0);
}

vec3 tri_sample(sampler2D tex, vec3 p, vec3 w, float scale) {
	vec3 x = texture(tex, p.zy * scale).rgb;
	vec3 y = texture(tex, p.xz * scale).rgb;
	vec3 z = texture(tex, p.xy * scale).rgb;
	return x * w.x + y * w.y + z * w.z;
}

void fragment() {
	vec3 n = normalize(v_nrm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	float h = v_pos.y;
	vec2 top = v_pos.xz;
	// big soft patches so the repeats don't show
	float breakup = texture(sand_tex, top * 0.011).r - 0.5;

	vec3 sand = texture(sand_tex, top * sand_scale).rgb * sand_tint;
	sand *= 1.0 + breakup * 0.35;
	vec3 grass = texture(grass_tex, top * grass_scale).rgb * grass_tint;
	grass *= 1.0 + (texture(grass_tex, top * 0.017).g - 0.5) * 0.6;
	vec3 bed = texture(bed_tex, top * bed_scale).rgb * bed_tint;
	bed *= 1.0 + breakup * 0.4;
	// bare rock where it's too steep for anything to sit (only sampled there)
	float r = smoothstep(rock_flat + 0.06, rock_flat - 0.08, n.y);
	vec3 rock = vec3(0.0);
	if (r > 0.001) {
		rock = tri_sample(rock_tex, v_pos, w, rock_scale) * rock_tint;
		rock *= 1.0 + (tri_sample(rock_tex, v_pos, w, 0.013).r - 0.5) * 0.5;
	}
	vec3 path = texture(path_tex, top * path_scale).rgb * path_tint;

	// where the grass starts (with a ragged edge), and how flat it needs to be
	float edge = beach_top + breakup * 1.6;
	float g = smoothstep(edge - 0.2, edge + 0.6, h) * smoothstep(grass_flat - 0.08, grass_flat + 0.04, n.y) * grass_amount * v_col.g;
	vec3 col = mix(sand, grass, g);
	// the seabed
	float b = smoothstep(bed_below + 0.5, bed_below - 0.8, h + breakup * 1.2);
	col = mix(col, bed, b);
	// volcanic ash on the upper slopes
	float ash = smoothstep(ash_from - 4.0, ash_from + 6.0, h + breakup * 6.0);
	col = mix(col, col * 0.35 + ash_tint * 0.65, ash);
	col = mix(col, rock, r);
	// paths and clearings painted into the vertex colour (red), and where grass
	// may grow (green)
	col = mix(col, path, v_col.r * (1.0 - r));

	// damp sand at the waterline, wet and dark just under it
	float wet = smoothstep(sea_y + 0.6, sea_y - 0.1, h);
	col *= mix(1.0, 0.72, wet * (1.0 - ash));

	vec3 nm = texture(sand_nrm, top * sand_scale).rgb;
	nm = mix(nm, texture(grass_nrm, top * grass_scale).rgb, g * (1.0 - r));
	nm = mix(nm, texture(bed_nrm, top * bed_scale).rgb, b * (1.0 - r));
	nm = mix(nm, vec3(0.5, 0.5, 1.0), r * 0.7);
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 0.8;

	// sunlight through the waves
	float depth = sea_y - h;
	if (caustics > 0.0 && depth > 0.0) {
		float fade = smoothstep(0.0, 0.8, depth) * (1.0 - smoothstep(caustic_depth * 0.35, caustic_depth, depth));
		float c = caustic(top * 0.045 + vec2(TIME * 0.006, 0.0), TIME * 0.45);
		c += caustic(top * 0.071 - vec2(0.0, TIME * 0.004), TIME * 0.38 + 3.0) * 0.6;
		col += col * c * fade * caustics * clamp(n.y, 0.0, 1.0) * 1.4;
	}
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.45, wet * (1.0 - r));
	SPECULAR = 0.25;
}
