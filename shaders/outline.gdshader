shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

// Full-screen ink lines. Draws on a quad that covers the screen for whatever
// camera is rendering, finding edges in the depth and normal buffers.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec3 line_color : source_color = vec3(0.13, 0.09, 0.08);
uniform float strength = 0.85;
uniform float depth_threshold = 0.08;
uniform float normal_threshold = 0.45;
uniform float fade_start = 35.0;
uniform float fade_end = 110.0;
uniform int debug_view = 0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

vec3 view_normal(vec2 uv) {
	return normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0);
}

void fragment() {
	vec2 px = (1.0 / VIEWPORT_SIZE) * max(1.0, VIEWPORT_SIZE.y / 900.0);
	vec2 uv = SCREEN_UV;
	float c = linear_depth(uv, INV_PROJECTION_MATRIX);
	float l = linear_depth(uv - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float r = linear_depth(uv + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float u = linear_depth(uv - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float d = linear_depth(uv + vec2(0.0, px.y), INV_PROJECTION_MATRIX);

	// silhouettes: inverse depth is linear across a flat surface, so a
	// kink in it means one thing is in front of another
	float ic = 1.0 / max(c, 0.001);
	float kink = max(abs(1.0 / max(l, 0.001) + 1.0 / max(r, 0.001) - 2.0 * ic),
			abs(1.0 / max(u, 0.001) + 1.0 / max(d, 0.001) - 2.0 * ic)) / ic;
	float depth_edge = smoothstep(depth_threshold, depth_threshold * 2.0, kink);

	vec3 n = view_normal(uv);
	float crease = 0.0;
	crease = max(crease, 1.0 - dot(n, view_normal(uv + vec2(px.x, 0.0))));
	crease = max(crease, 1.0 - dot(n, view_normal(uv + vec2(0.0, px.y))));
	float normal_edge = smoothstep(normal_threshold, normal_threshold + 0.2, crease);

	float edge = max(depth_edge, normal_edge * 0.8);
	edge *= 1.0 - smoothstep(fade_start, fade_end, c);
	if (c > 2000.0) {
		edge = 0.0;
	}
	ALBEDO = line_color;
	ALPHA = edge * strength;
	if (debug_view == 1) {
		ALBEDO = vec3(1.0, 0.0, 1.0);
		ALPHA = 1.0;
	} else if (debug_view == 2) {
		ALBEDO = vec3(depth_edge, normal_edge, clamp(c / 50.0, 0.0, 1.0));
		ALPHA = 1.0;
	}
}
