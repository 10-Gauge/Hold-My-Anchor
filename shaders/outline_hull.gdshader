shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;

// Ink outline for the sailors: a slightly inflated, inside-out copy of the
// mesh drawn as a second pass. Width grows a little with distance so the
// line stays readable.

uniform vec3 line_color : source_color = vec3(0.1, 0.07, 0.06);
uniform float width = 0.011;

void vertex() {
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float model_scale = max(length(MODEL_MATRIX[0].xyz), 0.001);
	VERTEX += normalize(NORMAL) * width * clamp(dist * 0.18, 0.7, 3.0) / model_scale;
}

void fragment() {
	ALBEDO = line_color;
}
