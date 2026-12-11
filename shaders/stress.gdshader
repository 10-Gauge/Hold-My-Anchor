shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

// Laid over lifting gear (chain links, wire, fittings, the hoist cable) as a
// second coat: nothing at all while the steel's within its working load,
// then a dull amber warming through orange to white-hot as it nears breaking,
// throbbing faster the worse it gets, with bright flecks crawling over it at
// the very end. The gear's own material underneath is left as it is.
//
// One mesh: set `heat` (and `ends_hot` to cool the middle of a long piece).
// A MultiMesh: turn on `per_instance` and give each instance custom data
// (heat at its foot, heat at its head, a random seed, 1 to blend along y).

uniform float heat = 0.0;
uniform float ends_hot = 0.0;
uniform bool per_instance = false;
uniform float y_from = -0.5;
uniform float y_to = 0.5;
uniform float grow = 0.0015;

varying float v_heat;
varying float v_seed;
varying vec3 v_at;

void vertex() {
	float t = clamp((VERTEX.y - y_from) / max(y_to - y_from, 0.0001), 0.0, 1.0);
	if (per_instance) {
		v_heat = mix(INSTANCE_CUSTOM.r, INSTANCE_CUSTOM.g, INSTANCE_CUSTOM.a > 0.5 ? t : 0.5);
		v_seed = INSTANCE_CUSTOM.b;
	} else {
		float ends = pow(abs(t * 2.0 - 1.0), 1.5);
		v_heat = heat * mix(1.0, 0.72 + 0.28 * ends, ends_hot);
		v_seed = 0.0;
	}
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// a hair proud of the steel, so the two coats never fight
	VERTEX += NORMAL * grow / max(length(MODEL_MATRIX[0].xyz), 0.01);
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void fragment() {
	float h = clamp(v_heat, 0.0, 1.0);
	// the throb: slow and faint when it's only warm, quick and deep at the end
	float beat = sin(TIME * mix(3.0, 15.0, h) + v_seed * 6.2832) * 0.5 + 0.5;
	float throb = mix(1.0, 0.72 + 0.28 * beat, smoothstep(0.3, 0.9, h));
	vec3 amber = vec3(0.95, 0.52, 0.06);
	vec3 red = vec3(1.0, 0.16, 0.03);
	vec3 yellow = vec3(1.0, 0.8, 0.3);
	vec3 white = vec3(1.0, 0.97, 0.85);
	vec3 col = mix(amber, red, smoothstep(0.3, 0.6, h));
	col = mix(col, yellow, smoothstep(0.62, 0.85, h));
	col = mix(col, white, smoothstep(0.88, 1.0, h) * 0.8);
	// brighter face-on, like metal lit from inside, and never so bright the
	// shape of the thing is lost
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float glow = mix(1.0, 1.7, smoothstep(0.5, 1.0, h)) * mix(0.62, 1.08, face) * throb;
	// flakes of scale flashing off it just before it lets go
	float fleck = step(0.93, hash(floor(v_at * 90.0) + floor(TIME * 9.0))) * smoothstep(0.7, 0.95, h);
	col = mix(col, white, fleck);
	glow += fleck * 1.2;
	ALBEDO = col * glow;
	ALPHA = clamp(smoothstep(0.04, 0.5, h) * 0.86 * mix(0.85, 1.0, throb) + fleck, 0.0, 1.0);
}
