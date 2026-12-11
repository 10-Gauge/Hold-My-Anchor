shader_type spatial;
// Laid over a building that spent a century under the sea. Mostly solid grime
// rather than a tint, so bright paint can't shine through: grey-green silt all
// over, a dark brown tide stain up from the mud with a sharp line on top, weed
// hanging below it, rust down the walls and pale salt just above the line.
render_mode blend_mix, cull_back, depth_draw_never;

uniform float stain_top = 2.4;
uniform vec3 silt : source_color = vec3(0.3, 0.36, 0.28);
uniform vec3 stain : source_color = vec3(0.25, 0.165, 0.085);
uniform vec3 weed : source_color = vec3(0.15, 0.2, 0.07);
uniform vec3 rust : source_color = vec3(0.36, 0.2, 0.09);
uniform vec3 salt : source_color = vec3(0.7, 0.71, 0.64);
uniform float silt_cover = 0.8;
uniform float stain_cover = 0.95;

varying vec3 world_pos;
varying vec3 world_normal;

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
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float along = world_pos.x + world_pos.z;
	float y = world_pos.y;
	float wall = 1.0 - smoothstep(0.5, 0.8, abs(world_normal.y));
	float blotch = noise(vec2(along * 0.9, y * 0.8)) * 0.6 + noise(vec2(along * 3.1, y * 2.7)) * 0.4;
	float line = stain_top + noise(vec2(along * 0.6, 0.0)) * 0.5 + noise(vec2(along * 4.0, 7.0)) * 0.12;
	float below = 1.0 - smoothstep(line - 0.05, line + 0.05, y);

	vec3 c = silt * (0.7 + 0.6 * blotch);
	float a = silt_cover + (blotch - 0.5) * 0.3;
	// rust running down from the sills and gutters
	float streak = smoothstep(0.62, 0.88, noise(vec2(along * 5.0, y * 0.15))) * wall;
	c = mix(c, rust, streak * 0.75);
	a = mix(a, 0.85, streak * 0.75);
	// dried salt in a thin crust over the tide line
	float crust = (1.0 - smoothstep(0.0, 0.14, abs(y - line - 0.12))) * wall * (0.4 + 0.6 * blotch);
	c = mix(c, salt, crust * 0.7);
	// everything the tide still reaches, weedier towards the mud
	vec3 low = mix(stain, weed, smoothstep(0.45, 0.8, noise(vec2(along * 2.2, y * 0.5)) * (1.2 - 0.35 * y)));
	c = mix(c, low * (0.75 + 0.5 * blotch), below);
	a = mix(a, stain_cover, below);

	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 0.97);
	ROUGHNESS = mix(0.95, 0.5, below);
	SPECULAR = 0.3;
}
