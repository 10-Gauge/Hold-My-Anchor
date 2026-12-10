shader_type spatial;
render_mode cull_back;

// Material for the sailors: soft wrapped lighting with a gentle terminator,
// slightly cool shadows, a faint rim and a soft highlight, on top of the
// same procedural surface detail as everything else. Painted rather than
// inked: no hard bands.

#define CEL
#include "res://shaders/surface.gdshaderinc"

uniform vec4 shadow_tint : source_color = vec4(0.55, 0.55, 0.68, 1.0);

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// wrapped diffuse: light creeps a little round the form like soft cloth
	float wrap = clamp((ndl + 0.35) / 1.35, 0.0, 1.0);
	wrap = wrap * wrap * (3.0 - 2.0 * wrap);
	float atten = ATTENUATION;
	float lit = wrap * atten;
	// shaded side picks up a slightly cool tint instead of going grey
	vec3 shade = mix(shadow_tint.rgb * 0.45, vec3(1.0), lit);
	DIFFUSE_LIGHT += LIGHT_COLOR * shade / PI;

	// soft highlight, stronger on shinier things
	vec3 h = normalize(LIGHT + VIEW);
	float shine = 1.0 - roughness;
	float spec = pow(max(dot(NORMAL, h), 0.0), mix(6.0, 70.0, shine));
	SPECULAR_LIGHT += LIGHT_COLOR * spec * shine * 0.35 * atten;
	// faint rim on the lit side to lift the silhouette off the background
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0) * smoothstep(-0.1, 0.4, ndl);
	SPECULAR_LIGHT += LIGHT_COLOR * rim * 0.08 * atten;
}
