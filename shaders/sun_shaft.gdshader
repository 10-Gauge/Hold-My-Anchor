shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

// A shaft of sunlight slanting down from the surface: brightest at the top,
// fading out with depth and at its edges, flickering with the waves.

uniform vec4 tint : source_color = vec4(0.7, 0.95, 1.0, 1.0);
uniform float strength = 0.5;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying float along;

void vertex() {
	// the cylinder runs y -15..15 about its middle: 0 at the top, 1 at the bottom
	along = clamp(0.5 - VERTEX.y / 30.0, 0.0, 1.0);
}

void fragment() {
	float edge = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float fade = (1.0 - along) * (1.0 - along) * smoothstep(0.0, 0.04, along);
	float flick = 0.75 + 0.25 * sin(TIME * 1.7 + along * 6.0);
	// gone in the murk further off, and soft right up close
	float dist = length(VERTEX);
	float seen = smoothstep(0.5, 3.0, dist) * (1.0 - smoothstep(8.0, 34.0, dist));
	// where it runs into the seabed or a wreck, fade out softly instead of
	// stopping at a hard cut-off line
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth_raw = depth_raw * 2.0 - 1.0;
#endif
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	behind.xyz /= behind.w;
	float soft = smoothstep(0.0, 2.5, -behind.z + VERTEX.z);
	ALBEDO = tint.rgb * strength * edge * fade * flick * seen * soft * 0.3;
}
