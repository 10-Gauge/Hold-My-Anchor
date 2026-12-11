shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Still, clear spring water: a green-blue tint deepening to the middle,
// slow ripples and a bright rim where it laps the sand.

uniform vec3 shallow : source_color = vec3(0.32, 0.62, 0.55);
uniform vec3 deep : source_color = vec3(0.05, 0.26, 0.28);
varying vec2 lp;

void vertex() {
	lp = VERTEX.xz;
}

void fragment() {
	float r = length(lp) / 11.0;
	float t = TIME * 0.6;
	vec2 rip = vec2(sin(lp.x * 2.3 + t) + sin(lp.y * 3.1 - t * 1.3), cos(lp.y * 2.7 + t * 0.8) + cos(lp.x * 1.7 - t));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(rip.x * 0.04, 0.0, rip.y * 0.04, 0.0)).xyz);
	ALBEDO = mix(deep, shallow, smoothstep(0.75, 1.0, r));
	ALPHA = mix(0.88, 0.25, smoothstep(0.85, 1.0, r));
	ROUGHNESS = 0.04;
	METALLIC = 0.2;
	SPECULAR = 0.8;
}
