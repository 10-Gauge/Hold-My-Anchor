extends Control
## One keyboard key, drawn like the real thing seen from a little above and in
## front: a sculpted cap with its side and front walls showing, a dished top
## narrower than its foot, a bright rim along the top's front edge and a
## soft shadow under it. The main action's key is gold.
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
	custom_minimum_size = Vector2(_width(), px + px * 0.1)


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
	return int(px * (0.4 if _legend().length() <= 2 else 0.26))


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
	var h := px
	var r := h * 0.16
	var foot := Rect2(Vector2.ZERO, Vector2(w, h))
	# seen a little from above and in front, like a real board on a desk: the
	# sculpted top sits high and narrower, the front wall shows under it and
	# the two side walls slope in to it
	var top := Rect2(Vector2(h * 0.11, h * 0.045), Vector2(w - h * 0.22, h * 0.64))
	var c := _colours()
	# contact shadow, soft
	for i in 3:
		var grow := 1.0 + i * 2.0
		_poly(_rr(Rect2(foot.position + Vector2(-grow * 0.5, h * 0.06 + grow * 0.6), foot.size + Vector2(grow, grow * 0.3)), r + grow), Color(0, 0, 0, 0.16 - i * 0.04))
	# the body: its silhouette in the front wall's colour, shading down
	_grad(_rr(foot, r), foot, c["front_hi"], c["front_lo"])
	# the side walls, light from the upper left
	_poly(PackedVector2Array([foot.position + Vector2(r * 0.35, r * 0.5), top.position + Vector2(r * 0.25, r * 0.4),
		Vector2(top.position.x, top.end.y - r * 0.5), Vector2(foot.position.x + 0.5, foot.end.y - r)]), c["left"])
	_poly(PackedVector2Array([Vector2(top.end.x - r * 0.25, top.position.y + r * 0.4), Vector2(foot.end.x - r * 0.35, r * 0.5),
		Vector2(foot.end.x - 0.5, foot.end.y - r), Vector2(top.end.x, top.end.y - r * 0.5)]), c["right"])
	# the back wall, a sliver above the top
	_poly(PackedVector2Array([foot.position + Vector2(r, 0.6), Vector2(foot.end.x - r, 0.6), Vector2(top.end.x - r * 0.6, top.position.y), Vector2(top.position.x + r * 0.6, top.position.y)]), c["back"])
	# the top: dished, so darker under its far edge and brighter near you,
	# a bright rim along the front edge where it catches the light
	var tr := r * 0.8
	_grad(_rr(top, tr), top, c["top_dark"], c["top_light"])
	var dish := top.grow_individual(-top.size.x * 0.1, -top.size.y * 0.12, -top.size.x * 0.1, -top.size.y * 0.2)
	_grad(_rr(dish, tr * 0.8), dish, Color(c["top_dark"], 0.55), Color(c["top_light"], 0.0))
	draw_polyline(_rr(top, tr), Color(c["edge"], 0.9), 1.0, true)
	draw_line(Vector2(top.position.x + tr, top.end.y - 0.5), Vector2(top.end.x - tr, top.end.y - 0.5), Color(1, 1, 1, 0.75), 1.5, true)
	# outline round the whole key so it reads on bright water and sky
	draw_polyline(_rr(foot, r), Color(0.08, 0.07, 0.06, 0.85), 1.5, true)
	# the legend, printed on the top
	var fs := _font_size()
	var t := _legend()
	var tw := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := top.position.y + top.size.y * 0.5 + fs * 0.36
	draw_string(_font, Vector2(top.position.x + (top.size.x - tw) * 0.5, base), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c["legend"])


## The key's colours: pale grey-white PBT, or gold for the main action.
func _colours() -> Dictionary:
	if gold:
		return {"top_light": Color("ffe7a0"), "top_dark": Color("e9b84a"), "front_hi": Color("d29a2c"), "front_lo": Color("8c5f12"),
			"left": Color("e2ad40"), "right": Color("a87418"), "back": Color("f0c867"), "edge": Color("b8841f"), "legend": Color("2a1d08")}
	return {"top_light": Color("f6f3ec"), "top_dark": Color("d9d3c7"), "front_hi": Color("bdb6a7"), "front_lo": Color("8e877a"),
		"left": Color("d4cdbf"), "right": Color("a39c8e"), "back": Color("e6e1d6"), "edge": Color("b3ab9c"), "legend": Color("26231f")}


## The outline of a rounded rectangle, closed.
func _rr(r: Rect2, radius: float) -> PackedVector2Array:
	radius = minf(radius, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	var centres := [r.position + Vector2(r.size.x - radius, radius), r.end - Vector2(radius, radius),
		Vector2(r.position.x + radius, r.end.y - radius), r.position + Vector2(radius, radius)]
	for k in 4:
		for i in 5:
			var a := -PI / 2 + (k + i / 4.0) * PI / 2
			pts.append((centres[k] as Vector2) + Vector2(cos(a), sin(a)) * radius)
	pts.append(pts[0])
	return pts


func _poly(pts: PackedVector2Array, col: Color) -> void:
	if pts.size() > 2 and pts[0] == pts[pts.size() - 1]:
		pts.remove_at(pts.size() - 1)
	draw_colored_polygon(pts, col)


## Fills a shape shading from `a` at the top of `box` to `b` at its bottom.
func _grad(pts: PackedVector2Array, box: Rect2, a: Color, b: Color) -> void:
	if pts.size() > 2 and pts[0] == pts[pts.size() - 1]:
		pts.remove_at(pts.size() - 1)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(a.lerp(b, clampf((p.y - box.position.y) / maxf(box.size.y, 1.0), 0.0, 1.0)))
	draw_polygon(pts, cols)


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
