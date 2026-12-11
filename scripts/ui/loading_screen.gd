extends Control
## Boot loading screen: the logo over a dark sea, a ship's wheel turning, a
## rope that pays out as the models and textures load, and a salty tip.
## main.gd feeds it progress and fades it out when the title scene is built.

const TitleLogo := preload("res://scripts/ui/title_logo.gd")

## Everything loaded here stays referenced so later loads come from memory.
static var cache: Array = []

const BACKDROP := """
shader_type canvas_item;
uniform float time = 0.0;
void fragment() {
	vec2 uv = UV;
	vec3 top = vec3(0.05, 0.08, 0.13);
	vec3 bottom = vec3(0.02, 0.12, 0.15);
	vec3 col = mix(top, bottom, uv.y);
	// slow swell lines across the lower half
	float swell = sin(uv.x * 9.0 + time * 0.6 + sin(uv.y * 14.0 - time * 0.4) * 1.5);
	float band = smoothstep(0.55, 1.0, uv.y) * smoothstep(0.86, 1.0, swell) * 0.06;
	col += vec3(0.5, 0.75, 0.8) * band;
	float d = distance(uv * vec2(1.6, 1.0), vec2(0.8, 0.45));
	col *= 1.0 - smoothstep(0.4, 1.2, d) * 0.6;
	COLOR = vec4(col, 1.0);
}
"""

const TIPS := [
	"Long loads like cars and boats need hooking at both ends, or they slide out of the sling.",
	"Each sling holds about 1.4 tonnes. Heavy salvage wants a few of them.",
	"Dig round a buried wreck before you pull. The mud lets go a lot easier.",
	"Rain turns the flats to soup. Big salvage sucks down harder in a storm.",
	"Keep an eye on the fuel gauge. The harbour tug's tow fee is daylight robbery.",
	"Land a load level on the deck for a bonus.",
	"Empty your bag into the FINDS crate before it overflows.",
	"Every crew needs at least one peg leg. Them's the rules.",
	"The gulls are after your finds. The rack in the wheelhouse has an answer for that.",
	"Nothing's lost when the tide comes back in. Plan your next dig at high tide.",
]

var progress := 0.0
var _shown := 0.0
var _t := 0.0
var _bg: ShaderMaterial
var _wheel: _Wheel
var _rope: _Rope
var _status: Label
var _tip: Label
var _tip_i := 0
var _tip_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIKit.theme()

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BACKDROP
	_bg.shader = sh
	bg.material = _bg
	add_child(bg)

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(col)

	var logo_box := Control.new()
	logo_box.custom_minimum_size = Vector2(TitleLogo.WIDTH, 300) * 0.8
	logo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo_box)
	var logo: Control = TitleLogo.new()
	logo.scale = Vector2.ONE * 0.8
	logo_box.add_child(logo)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	_wheel = _Wheel.new()
	row.add_child(_wheel)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right)
	_status = UIKit.title("Loading the barge...", 24)
	_status.add_theme_color_override("font_color", Color(1.0, 0.92, 0.75))
	right.add_child(_status)
	_rope = _Rope.new()
	right.add_child(_rope)

	_tip = UIKit.label("", 17, Color(0.85, 0.9, 0.88))
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tip.custom_minimum_size = Vector2(760, 0)
	_tip.position.y -= 44
	add_child(_tip)
	_tip_i = randi() % TIPS.size()
	_tip.text = "Tip: " + TIPS[_tip_i]


func set_status(text: String) -> void:
	_status.text = text


func _process(delta: float) -> void:
	_t += delta
	_bg.set_shader_parameter("time", _t)
	_shown = move_toward(_shown, progress, delta * 1.5)
	_rope.k = _shown
	_rope.t = _t
	_wheel.spin += delta * (1.2 + 2.5 * absf(progress - _shown))
	_rope.queue_redraw()
	_wheel.queue_redraw()
	_tip_t += delta
	if _tip_t > 5.0:
		_tip_t = 0.0
		_tip_i = (_tip_i + 1) % TIPS.size()
		var tw := create_tween()
		tw.tween_property(_tip, "modulate:a", 0.0, 0.25)
		tw.tween_callback(func() -> void: _tip.text = "Tip: " + TIPS[_tip_i])
		tw.tween_property(_tip, "modulate:a", 1.0, 0.25)


## True once the rope has caught up with the real progress.
func caught_up() -> bool:
	return _shown >= progress - 0.001


## Loads every model and texture the title scene and the voyage use, on worker
## threads, reporting 0..1 through on_progress. Awaitable.
func preload_assets(on_progress: Callable) -> void:
	var paths: Array[String] = []
	for dir in ["res://models/", "res://textures/"]:
		_collect(dir, paths)
	for p in paths:
		ResourceLoader.load_threaded_request(p, "", true)
	var pending := paths.duplicate()
	while not pending.is_empty():
		var total := 0.0
		var still: Array[String] = []
		for p in paths:
			if not pending.has(p):
				total += 1.0
				continue
			var prog := [0.0]
			var st := ResourceLoader.load_threaded_get_status(p, prog)
			if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				total += float(prog[0])
				still.append(p)
			else:
				if st == ResourceLoader.THREAD_LOAD_LOADED:
					cache.append(ResourceLoader.load_threaded_get(p))
				total += 1.0
		pending = still
		on_progress.call(total / maxf(paths.size(), 1.0))
		await get_tree().process_frame


func _collect(dir: String, out: Array[String]) -> void:
	for name in ResourceLoader.list_directory(dir):
		if name.ends_with("/"):
			_collect(dir + name, out)
		elif name.get_extension().to_lower() in ["glb", "gltf", "png", "jpg"]:
			out.append(dir + name)


class _Wheel extends Control:
	var spin := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(74, 74)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var wood := Color(0.62, 0.4, 0.2)
		var dark := Color(0.3, 0.18, 0.09)
		for i in 8:
			var a := spin + i * TAU / 8.0
			var dir := Vector2(cos(a), sin(a))
			draw_line(c + dir * 8.0, c + dir * 36.0, dark, 7.0, true)
			draw_line(c + dir * 8.0, c + dir * 35.0, wood, 4.0, true)
			draw_circle(c + dir * 35.0, 4.0, wood)
		draw_arc(c, 24.0, 0.0, TAU, 40, dark, 8.0, true)
		draw_arc(c, 24.0, 0.0, TAU, 40, wood, 5.0, true)
		draw_circle(c, 8.0, dark)
		draw_circle(c, 5.0, Color(0.95, 0.76, 0.25))


class _Rope extends Control:
	var k := 0.0
	var t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(380, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := size.y * 0.5
		var w := size.x
		# the empty groove, then a twisted rope paying out along it
		draw_line(Vector2(0, y), Vector2(w, y), Color(0, 0, 0, 0.45), 10.0, true)
		var end := w * clampf(k, 0.0, 1.0)
		draw_line(Vector2(0, y), Vector2(end, y), Color(0.55, 0.42, 0.25), 8.0, true)
		var x := fposmod(-t * 18.0, 9.0)
		while x < end:
			draw_line(Vector2(x, y + 4), Vector2(minf(x + 6.0, end), y - 4), Color(0.78, 0.64, 0.4), 2.0, true)
			x += 9.0
		draw_circle(Vector2(end, y), 6.0, Color(0.78, 0.64, 0.4))
