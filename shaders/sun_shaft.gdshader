shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// A shaft of sunlight slanting down from the surface: brightest at the top,
// fading out with depth and at its edges, flickering with the waves.

uniform vec4 tint : source_color = vec4(0.7, 0.95, 1.0, 1.0);
uniform float strength = 0.5;

varying float along;

void vertex() {
	// the cylinder runs y -15..15 about its middle: 0 at the top, 1 at the bottom
	along = clamp(0.5 - VERTEX.y / 30.0, 0.0, 1.0);
}

void fragment() {
	float edge = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float fade = (1.0 - along) * (1.0 - along) * smoothstep(0.0, 0.04, along);
	float flick = 0.75 + 0.25 * sin(TIME * 1.7 + along * 6.0);
	ALBEDO = tint.rgb * strength * edge * fade * flick * 0.35;
}
