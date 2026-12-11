shader_type canvas_item;

// Over the screen while your head's under: the picture wobbles a touch, goes
// the colour of the water, and darkens round the edges and with depth.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.1, 0.5, 0.55, 1.0);
// 1 near the surface, less as the light gives out
uniform float light = 1.0;
uniform float depth = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 wob = vec2(sin(uv.y * 22.0 + TIME * 1.7), cos(uv.x * 19.0 + TIME * 1.3)) * 0.0025;
	vec3 col = texture(screen_tex, uv + wob).rgb;
	// water soaks up the reds first, then the greens
	vec3 absorb = mix(vec3(1.0), tint.rgb * 1.6 + vec3(0.12), clamp(0.55 + depth * 0.02, 0.0, 0.9));
	col *= absorb;
	col = mix(col, tint.rgb * light, 0.12);
	// darker round the edges, and darker still deep down
	float vig = smoothstep(1.05, 0.35, length(uv - vec2(0.5)) * 1.35);
	col *= mix(0.55, 1.0, vig) * mix(0.55, 1.0, light);
	COLOR = vec4(col, 1.0);
}
