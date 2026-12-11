shader_type spatial;
render_mode unshaded;
// The crater lake: black crust plates drifting on glowing rock, cracks
// pulsing brighter.

uniform vec3 hot : source_color = vec3(1.0, 0.55, 0.1);
uniform vec3 core : source_color = vec3(1.0, 0.92, 0.5);
uniform vec3 crust : source_color = vec3(0.09, 0.05, 0.04);
varying vec2 lp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// distance to the nearest edge between cells: the cracks between plates
float cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash(i + g), hash(i + g + 17.0));
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}

void vertex() {
	lp = VERTEX.xz;
}

void fragment() {
	vec2 p = lp * 0.35 + vec2(TIME * 0.03, TIME * 0.017);
	float edge = cells(p + vec2(vnoise(p * 2.0 + TIME * 0.1)) * 0.4);
	float n = vnoise(lp * 0.8 + TIME * 0.2);
	float glow = 1.0 - smoothstep(0.02, 0.16 + n * 0.08, edge);
	float pulse = 0.75 + 0.25 * sin(TIME * 1.3 + n * 6.0);
	vec3 c = mix(crust * (0.7 + n * 0.6), hot * pulse, glow);
	c = mix(c, core, glow * glow * 0.6);
	// the rim cools to crust
	float r = length(lp) / 21.0;
	c = mix(c, crust, smoothstep(0.85, 1.0, r) * 0.8);
	ALBEDO = c * 1.6;
}
