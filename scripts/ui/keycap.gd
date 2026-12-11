extends Control
## One keyboard key, drawn like the real thing: a dark charcoal skirt with a
## heavier lip along the bottom and a soft shadow under it, and a pale dished
## top with the legend in bold. The main action's key has a golden top.
## Mouse buttons ("LMB", "RMB", "Hold click") are drawn as a little mouse
## with the button to press lit up.

const SKIRT_TOP := Color("3a3d42")
const SKIRT_BOTTOM := Color("1f2125")
const LIP := Color("121315")
const TOP_LIGHT := Color("f4f1ea")
const TOP_DARK := Color("c9c3b6")
const GOLD_LIGHT := Color("ffe08a")
const GOLD_DARK := Color("d9a332")
const LEGEND := Color("1d1b18")

var key := "E"
var gold := false
var px := 44.0
var _font: Font


func _init(k: String = "E", primary: bool = false, size_px: float = 44.0) -> void:
	key = k
	gold = primary
	px = size_px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_font = UIKit.heading_font()
	custom_minimum_size = Vector2(_width(), px + px * 0.14)


func _is_mouse() -> bool:
	var k := key.to_lower()
	return k in ["lmb", "rmb", "mmb", "click", "hold click", "right click", "hold lmb"]


func _legend() -> String:
	var k := key.to_upper()
	match k:
		"SPACE":
			return "SPACE"
		"SHIFT", "CTRL", "TAB", "ESC", "ENTER":
			return k
		"UP":
			return "↑"
		"DOWN":
			return "↓"
		"LEFT":
			return "←"
		"RIGHT":
			return "→"
	return k


func _font_size() -> int:
	return int(px * (0.46 if _legend().length() <= 2 else 0.3))


func _width() -> float:
	if _is_mouse():
		return px * 0.78
	var text_w := _font.get_string_size(_legend(), HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x
	return maxf(px, text_w + px * 0.5)


func _draw() -> void:
	if _is_mouse():
		_draw_mouse()
		return
	var w := _width()
	var lip := px * 0.12
	var r := px * 0.18
	# drop shadow
	_round_rect(Rect2(Vector2(1.0, lip + 2.0), Vector2(w - 2.0, px)), r, Color(0, 0, 0, 0.35))
	# the skirt, darker towards the bottom, with its lip
	_round_rect(Rect2(Vector2(0, lip), Vector2(w, px)), r, LIP)
	_round_rect_grad(Rect2(Vector2.ZERO, Vector2(w, px)), r, SKIRT_TOP, SKIRT_BOTTOM)
	# the dished top, inset, lighter in the middle
	var inset := px * 0.11
	var top := Rect2(Vector2(inset, inset * 0.55), Vector2(w - inset * 2.0, px - inset * 2.1))
	var lite := GOLD_LIGHT if gold else TOP_LIGHT
	var dark := GOLD_DARK if gold else TOP_DARK
	_round_rect_grad(top, r * 0.75, lite, dark)
	_round_rect(Rect2(top.position + Vector2(top.size.x * 0.12, top.size.y * 0.1), Vector2(top.size.x * 0.76, top.size.y * 0.4)), r * 0.6, Color(1, 1, 1, 0.22))
	# the legend
	var fs := _font_size()
	var t := _legend()
	var tw := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := top.position.y + top.size.y * 0.5 + fs * 0.36
	draw_string(_font, Vector2(top.position.x + (top.size.x - tw) * 0.5, base), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, LEGEND)


func _draw_mouse() -> void:
	var w := _width()
	var h := px
	var body := Rect2(Vector2(w * 0.08, 0.0), Vector2(w * 0.84, h))
	_round_rect(Rect2(body.position + Vector2(1, 3), body.size), w * 0.4, Color(0, 0, 0, 0.35))
	_round_rect_grad(body, w * 0.4, TOP_LIGHT, TOP_DARK)
	var mid := body.position.x + body.size.x * 0.5
	var split := body.position.y + h * 0.42
	var k := key.to_lower()
	var right := k.begins_with("r")
	# light up the button to press
	var btn := Rect2(Vector2(mid if right else body.position.x + 2.0, 2.0), Vector2(body.size.x * 0.5 - 2.0, split - 3.0))
	_round_rect(btn, w * 0.25, GOLD_DARK if k != "mmb" else TOP_DARK)
	draw_line(Vector2(mid, 1.0), Vector2(mid, split), SKIRT_BOTTOM, 1.5, true)
	draw_line(Vector2(body.position.x + 2.0, split), Vector2(body.end.x - 2.0, split), SKIRT_BOTTOM, 1.5, true)
	if k.begins_with("hold"):
		var fs := int(px * 0.2)
		var t := "HOLD"
		var tw := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, Vector2(mid - tw * 0.5, split + (h - split) * 0.62), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, LEGEND)


func _round_rect(r: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


## A rounded rectangle shading from `a` at the top to `b` at the bottom, built
## from a few horizontal slices under a rounded mask of solid colour.
func _round_rect_grad(r: Rect2, radius: float, a: Color, b: Color) -> void:
	_round_rect(r, radius, b)
	var steps := 6
	for i in steps:
		var k := float(i) / steps
		var slice := Rect2(r.position + Vector2(0, 0), Vector2(r.size.x, r.size.y * (1.0 - k)))
		_round_rect(slice, radius, b.lerp(a, (k + 1.0 / steps) * 0.9 + 0.1).lerp(a, 0.0))
