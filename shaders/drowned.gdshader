shader_type spatial;
// Laid over a building that spent a century under the sea: everything goes
// grey-green, a dark tide stain climbs up from the mud with a sharp line on
// top, and streaks of rust and weed run down the walls.
render_mode blend_mul, unshaded, cull_back, depth_draw_never, fog_disabled;

uniform float stain_top = 2.4;
uniform vec3 soak = vec3(0.72, 0.78, 0.72);
uniform vec3 stain = vec3(0.42, 0.36, 0.27);

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = world_pos.x + world_pos.z;
	float wobble = noise(vec2(along * 0.6, 0.0)) * 0.5;
	float line = stain_top + wobble;
	float below = 1.0 - smoothstep(line - 0.05, line + 0.05, world_pos.y);
	// streaks dripping down from the windows
	float streak = smoothstep(0.62, 0.9, noise(vec2(along * 3.0, world_pos.y * 0.15))) * 0.35;
	vec3 c = soak * (1.0 - streak * vec3(0.3, 0.45, 0.6));
	c = mix(c, stain * (0.85 + 0.3 * noise(world_pos.xz * 2.0)), below);
	// a bright crust of dried salt just above the line
	float salt = (1.0 - smoothstep(0.0, 0.12, abs(world_pos.y - line - 0.1))) * 0.25;
	ALBEDO = min(c + vec3(salt), vec3(1.0));
}
