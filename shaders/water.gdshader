shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

// Stylised sea / tide pool water: gentle waves, fresnel, shoreline foam.

uniform vec4 shallow_color : source_color = vec4(0.32, 0.62, 0.62, 1.0);
uniform vec4 deep_color : source_color = vec4(0.08, 0.27, 0.38, 1.0);
uniform vec4 foam_color : source_color = vec4(0.95, 0.95, 0.9, 1.0);
uniform float wave_height = 0.12;
uniform float wave_scale = 0.08;
uniform float wave_speed = 0.6;
uniform float depth_fade = 2.5;
uniform float foam_width = 0.6;
// how much of the edge foam to draw: a thin sheet just over the flats is
// shallow everywhere, so full edge foam turned the whole of it white
uniform float shore_foam = 1.0;
uniform float clarity = 0.65;
// how strongly the water colours what's seen through it (1: fully, 0: not at all)
uniform float tint = 1.0;
uniform float sparkle = 1.0;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

// where the barge is on the open sea: the barge stays put in the scene and
// the sea slides past, so the waves are sampled in sea coordinates
uniform vec2 sea_offset = vec2(0.0);
uniform float sea_yaw = 0.0;

// The swell: four long waves, set from Waves.apply so the surface drawn here
// is the one the hull floats on. One component per swell.
uniform vec4 swell_kx = vec4(0.0);
uniform vec4 swell_kz = vec4(0.0);
uniform vec4 swell_omega = vec4(0.0);
uniform vec4 swell_phase = vec4(0.0);
uniform vec4 swell_share = vec4(0.0);
uniform float swell_amp = 0.0;
uniform float sea_time = 0.0;

// the hull's footprint (half beam, stern z, bow z) in the scene: no water is
// drawn inside it, so a wave or a pitch never shows the sea up through the deck
uniform vec3 hull_box = vec3(0.0);

varying vec3 world_pos;
varying vec2 sea_xz;

vec2 to_sea(vec2 r) {
	float c = cos(sea_yaw);
	float s = sin(sea_yaw);
	return vec2(r.x * c + r.y * s, -r.x * s + r.y * c) + sea_offset;
}

vec2 from_sea_dir(vec2 d) {
	float c = cos(sea_yaw);
	float s = sin(sea_yaw);
	return vec2(d.x * c - d.y * s, d.x * s + d.y * c);
}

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

float waves(vec2 p, float t) {
	float h = 0.0;
	h += sin(p.x * 0.9 + t * 1.1) * 0.5;
	h += sin(p.y * 1.3 - t * 0.8) * 0.35;
	h += sin((p.x + p.y) * 2.1 + t * 1.7) * 0.15;
	h += (noise(p * 1.5 + t * 0.3) - 0.5) * 0.6;
	return h;
}

float swell(vec2 sea) {
	vec4 ph = swell_kx * sea.x + swell_kz * sea.y - swell_omega * sea_time + swell_phase;
	return dot(swell_share, sin(ph)) * swell_amp;
}

// rise per metre along sea x and sea z
vec2 swell_slope(vec2 sea) {
	vec4 ph = swell_kx * sea.x + swell_kz * sea.y - swell_omega * sea_time + swell_phase;
	vec4 c = swell_share * cos(ph);
	return vec2(dot(c, swell_kx), dot(c, swell_kz)) * swell_amp;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sea_xz = to_sea(world_pos.xz);
	float t = TIME * wave_speed;
	vec2 p = sea_xz * wave_scale * 10.0;
	VERTEX.y += waves(p, t) * wave_height + swell(sea_xz);
}

void fragment() {
	if (hull_box.x > 0.0 && abs(world_pos.x) < hull_box.x - 0.05 && world_pos.z > hull_box.y + 0.05 && world_pos.z < hull_box.z - 0.05) {
		discard;
	}
	float t = TIME * wave_speed;
	vec2 p = sea_xz * wave_scale * 10.0;

	// normal from the wave function
	float e = 0.15;
	float hx = waves(p + vec2(e, 0.0), t) - waves(p - vec2(e, 0.0), t);
	float hz = waves(p + vec2(0.0, e), t) - waves(p - vec2(0.0, e), t);
	// metres of sea across one pixel: detail finer than a couple of pixels
	// can't be drawn, it only sparkles on and off from frame to frame, so each
	// layer fades out before it gets that fine
	float px = max(length(dFdx(sea_xz)), length(dFdy(sea_xz)));
	float chop = mix(0.35, 1.0, 1.0 - smoothstep(0.25, 0.6, px * 1.2));
	vec2 lean = swell_slope(sea_xz);
	vec3 n_world = normalize(vec3(-hx * wave_height * 4.0 * chop - lean.x, 1.0, -hz * wave_height * 4.0 * chop - lean.y));
	// small ripples on top
	float r1 = noise(sea_xz * 3.0 + vec2(t * 0.7, t * 0.4));
	float r2 = noise(sea_xz * 5.0 - vec2(t * 0.5, t * 0.9));
	float dist_fade = 1.0 - smoothstep(15.0, 120.0, -VERTEX.z);
	float fine1 = 1.0 - smoothstep(0.3, 0.6, px * 3.0);
	float fine2 = 1.0 - smoothstep(0.3, 0.6, px * 5.0);
	n_world = normalize(n_world + vec3((r1 - 0.5) * fine1, 0.0, (r2 - 0.5) * fine2) * 0.25 * dist_fade);
	n_world.xz = from_sea_dir(n_world.xz);
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// how deep is the water behind this pixel?
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth_raw = depth_raw * 2.0 - 1.0;
#endif
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 view_behind = INV_PROJECTION_MATRIX * ndc;
	view_behind.xyz /= view_behind.w;
	float water_depth = clamp(-view_behind.z - (-VERTEX.z), 0.0, 100.0);

	float depth_t = clamp(water_depth / depth_fade, 0.0, 1.0);
	vec3 water = mix(shallow_color.rgb, deep_color.rgb, depth_t);

	// let some of the seabed show through in the shallows
	vec2 refr_uv = SCREEN_UV + n_world.xz * 0.01;
	vec3 behind = texture(screen_tex, refr_uv).rgb;
	vec3 seen = behind * mix(vec3(1.0), shallow_color.rgb * 1.4, tint);
	water = mix(seen, water, clamp(depth_t + (1.0 - clarity), 0.0, 1.0));

	// foam along the edges where it meets mud, hulls, rocks
	float foam_noise = noise(sea_xz * 2.5 + vec2(t * 0.6, -t * 0.4));
	float foam = 1.0 - smoothstep(0.0, foam_width * (0.6 + foam_noise * 0.8), water_depth);
	foam *= step(0.35, foam_noise + foam * 0.6 * shore_foam);
	foam *= shore_foam;
	// white horses on the crests once the sea gets up
	float crest = swell(sea_xz) / max(swell_amp, 0.001);
	float caps = smoothstep(0.42, 0.85, crest + (foam_noise - 0.5) * 0.5) * smoothstep(0.3, 0.6, swell_amp);
	caps *= step(0.45, noise(sea_xz * 1.3 + vec2(-t * 0.5, t * 0.3)));
	foam = max(foam, caps * 0.8);
	water = mix(water, foam_color.rgb, clamp(foam, 0.0, 1.0) * 0.85);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = water;
	ROUGHNESS = mix(mix(0.25, 0.08, dist_fade), 0.4, foam);
	METALLIC = 0.0;
	SPECULAR = 0.5 * sparkle;
	ALPHA = clamp(0.82 + fresnel * 0.18 + foam * 0.2, 0.0, 1.0);
	EMISSION = water * 0.05;
}
