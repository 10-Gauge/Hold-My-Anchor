shader_type spatial;
// White water lying on the sea: foam that's thick and creamy when it's made,
// then tears into lace and streaks and is gone, over a pale turquoise of
// churned-up water. Used for the wake patches (age set per patch) and for
// the foam particles (age read from how far the particle has faded).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D detail_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 foam_color : source_color = vec4(0.96, 0.98, 1.0, 1.0);
uniform vec4 churn_color : source_color = vec4(0.62, 0.88, 0.88, 1.0);
uniform float churn = 0.32;

instance uniform float age = 0.0;
instance uniform float seed = 0.0;
instance uniform float stretch = 1.0;

void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float r = length(c);
	float edge = 1.0 - smoothstep(0.3, 1.0, r);
	// particles fade their colour out as they die: that's their age
	float a = clamp(age + (1.0 - COLOR.a), 0.0, 1.0);
	vec2 nuv = UV * vec2(1.0, stretch) * 0.55 + vec2(seed, seed * 1.73);
	float n = texture(noise_tex, nuv).r;
	float d = texture(detail_tex, nuv * 3.3 + vec2(a * 0.06, 0.0)).r;
	float f = (n * 0.62 + d * 0.38) * (0.5 + edge * 0.7);
	float t = mix(0.22, 0.8, a);
	float foam = smoothstep(t, t + 0.1, f) * edge;
	float milk = edge * edge * churn * (1.0 - a);
	ALBEDO = mix(churn_color.rgb, foam_color.rgb, clamp(foam * 1.4, 0.0, 1.0));
	ALPHA = clamp(max(foam * (1.0 - a * 0.5), milk), 0.0, 1.0);
}
