shader_type spatial;
render_mode cull_back;

// Cartoon material for the sailors: banded light with a soft terminator,
// cool-tinted shadows, a rim light and a chunky highlight, on top of the
// same procedural surface detail as everything else.

#define CEL
#include "res://shaders/surface.gdshaderinc"

uniform vec4 shadow_tint : source_color = vec4(0.42, 0.42, 0.62, 1.0);

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// two bands and a soft terminator
	float band = smoothstep(-0.02, 0.06, ndl) * 0.55 + smoothstep(0.32, 0.38, ndl) * 0.25 + smoothstep(0.66, 0.72, ndl) * 0.2;
	float atten = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		atten = smoothstep(0.25, 0.45, ATTENUATION);
	}
	float lit = band * atten;
	// shaded side picks up a cool tint instead of just going dark
	vec3 shade = mix(shadow_tint.rgb * 0.35, vec3(1.0), lit);
	DIFFUSE_LIGHT += LIGHT_COLOR * shade / PI;

	// chunky highlight, bigger on rougher things
	vec3 h = normalize(LIGHT + VIEW);
	float shine = 1.0 - roughness;
	if (shine > 0.45) {
		float spec = smoothstep(0.5, 0.52, pow(max(dot(NORMAL, h), 0.0), mix(8.0, 90.0, shine)));
		SPECULAR_LIGHT += LIGHT_COLOR * spec * shine * 0.45 * lit;
	}
	// rim light on the lit side for that cel look
	float rim = smoothstep(0.62, 0.68, 1.0 - max(dot(NORMAL, VIEW), 0.0)) * smoothstep(0.0, 0.3, ndl);
	SPECULAR_LIGHT += LIGHT_COLOR * rim * 0.14 * atten;
}
