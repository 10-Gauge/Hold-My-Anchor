shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_draw_opaque, shadows_disabled;

// The sea's surface from underneath. Straight up you see the sky through a
// bright, wobbling window; further over, the surface turns into a dark mirror
// of the water below.

uniform vec4 window_color : source_color = vec4(0.75, 0.95, 1.0, 1.0);
uniform vec4 mirror_color : source_color = vec4(0.05, 0.3, 0.38, 1.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 to_cam = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// how straight up we're looking at this bit of surface (1 = overhead)
	float up = clamp(-to_cam.y, 0.0, 1.0);
	vec2 p = world_pos.xz;
	float ripple = sin(p.x * 0.9 + TIME * 1.3) * sin(p.y * 0.7 - TIME * 1.1) + sin((p.x + p.y) * 0.45 + TIME * 0.8);
	float window = smoothstep(0.6, 0.72, up + ripple * 0.025);
	vec3 col = mix(mirror_color.rgb, window_color.rgb * (1.1 + ripple * 0.12), window);
	// a bright rim right at the edge of the window
	col += window_color.rgb * 0.35 * (1.0 - abs(window - 0.5) * 2.0);
	ALBEDO = col;
	ALPHA = mix(0.92, 0.75, window);
}
