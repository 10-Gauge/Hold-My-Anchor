class_name Underwater
extends MeshInstance3D
## What you see with your head under the sea: everything sinks into a
## green-blue murk that thickens with distance, the light dims and turns
## bluer the deeper you go, and a ripple wobbles the picture. A screen-sized
## quad hung off the camera that only shows while the eye is below the
## surface, so it costs nothing on deck.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float depth_below = 1.0;   // how far the eye is under the surface (m)
uniform float clear_m = 22.0;      // you can make things out this far, give or take
uniform vec3 shallow_col : source_color = vec3(0.16, 0.42, 0.44);
uniform vec3 deep_col : source_color = vec3(0.04, 0.12, 0.2);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float t = TIME;
	vec2 uv = SCREEN_UV;
	uv += vec2(sin(uv.y * 24.0 + t * 1.7), cos(uv.x * 19.0 + t * 1.3)) * 0.0022;
	vec3 seen = textureLod(screen_tex, uv, 0.0).rgb;
	float z = textureLod(depth_tex, uv, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, z, 1.0);
	float dist = length(v.xyz / v.w);
	float dark = clamp(depth_below / 60.0, 0.0, 0.8);
	vec3 water = mix(shallow_col, deep_col, sqrt(dark));
	// the murk: near things keep their colour, far ones are gone into it
	float murk = 1.0 - exp(-dist / mix(clear_m, clear_m * 0.55, dark));
	// the water eats the reds first
	vec3 tinted = seen * mix(vec3(0.72, 0.95, 1.0), vec3(0.35, 0.6, 0.85), dark);
	tinted *= mix(1.0, 0.6, dark);
	vec3 col = mix(tinted, water, murk);
	// light shafts from above in the shallows
	float shaft = pow(max(sin(uv.x * 9.0 + uv.y * 3.0 + t * 0.4) * sin(uv.x * 5.3 - t * 0.27), 0.0), 3.0);
	col += vec3(0.5, 0.8, 0.8) * shaft * (1.0 - uv.y) * 0.08 * (1.0 - dark);
	// darker round the edges, like looking through a mask
	vec2 c = SCREEN_UV - 0.5;
	col *= 1.0 - dot(c, c) * 0.9;
	ALBEDO = col;
}
"""

var _mat: ShaderMaterial


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	mesh = q
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	visible = false


## Call every frame with where the eye is. The sea's surface rocks with the
## world round the barge (see World._tide_water), so far from her the plain
## water level is metres out: measure the eye against the rocked surface.
func follow_eye(world: Node, eye: Vector3) -> void:
	var rock: Transform3D = world.scenery.rock
	var local := rock.affine_inverse() * eye
	follow(local.y, float(world.get("_water_level")))


## The same with the eye's height and the sea's already in one frame.
func follow(eye_y: float, water_y: float) -> void:
	var under := eye_y < water_y - 0.08
	visible = under
	if under:
		_mat.set_shader_parameter("depth_below", water_y - eye_y)
