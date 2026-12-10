extends Control
## The game's logo: "HOLD MY ANCHOR" in chunky carved letters over a big
## rusty anchor, with a ribbon banner underneath. Everything is laid out on
## one centre line (WIDTH / 2) so the menu board can hang straight below it.

const WIDTH := 620.0
const RIBBON_Y := 246.0
const RIBBON_H := 38.0

var _t := 0.0
var _words: Array[Label] = []
var _ribbon_text: Label


func _ready() -> void:
	custom_minimum_size = Vector2(620, 330)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lines := [["HOLD MY", 86, 0.0], ["ANCHOR", 118, 78.0]]
	for l in lines:
		var lab := UIKit.title(l[0], l[1])
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.position = Vector2(0, l[2])
		lab.size = Vector2(WIDTH, l[1] * 1.3)
		lab.add_theme_color_override("font_color", Color(1.0, 0.8, 0.22))
		lab.add_theme_constant_override("outline_size", int(l[1] / 4.5))
		lab.add_theme_constant_override("shadow_outline_size", int(l[1] / 4.5))
		lab.add_theme_constant_override("shadow_offset_y", 9)
		add_child(lab)
		_words.append(lab)
	_ribbon_text = UIKit.title("Plan at high tide. Race the sea at low tide.", 22)
	_ribbon_text.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	_ribbon_text.add_theme_constant_override("outline_size", 0)
	_ribbon_text.add_theme_constant_override("shadow_outline_size", 0)
	_ribbon_text.add_theme_constant_override("shadow_offset_y", 2)
	_ribbon_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ribbon_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ribbon_text.position = Vector2(0, RIBBON_Y - 4)
	_ribbon_text.size = Vector2(WIDTH, RIBBON_H)
	add_child(_ribbon_text)


func _process(delta: float) -> void:
	_t += delta
	# bob like it's floating
	for i in _words.size():
		_words[i].rotation = sin(_t * 1.1 + i * 0.9) * 0.015
		_words[i].pivot_offset = _words[i].size * 0.5
	queue_redraw()


func _draw() -> void:
	var cx := WIDTH * 0.5
	# a big anchor standing behind the words, rocking very slightly
	_anchor(Vector2(cx, -10), sin(_t * 0.9) * 0.025, 2.2, 0.55)

	# ribbon banner under the words, symmetric about the centre line
	var y := RIBBON_Y
	var half := 255.0
	var x0 := cx - half
	var x1 := cx + half
	var ribbon := Color(0.62, 0.16, 0.12)
	var tail := Color(0.42, 0.1, 0.08)
	for sx in [-1.0, 1.0]:
		var e: float = cx + sx * half
		draw_colored_polygon(PackedVector2Array([Vector2(e + sx * 40, y + 10), Vector2(e, y + 6), Vector2(e, y + RIBBON_H + 6), Vector2(e + sx * 40, y + RIBBON_H + 10), Vector2(e + sx * 24, y + RIBBON_H * 0.5 + 8)]), tail)
		# little fold shadow where the tail tucks behind
		draw_colored_polygon(PackedVector2Array([Vector2(e, y + RIBBON_H), Vector2(e, y + RIBBON_H + 6), Vector2(e - sx * 10, y + RIBBON_H)]), Color(0.2, 0.04, 0.03))
	var band := PackedVector2Array()
	var steps := 24
	for i in steps + 1:
		var k := float(i) / steps
		band.append(Vector2(lerpf(x0, x1, k), y + sin(k * PI) * -5.0))
	for i in range(steps, -1, -1):
		var k := float(i) / steps
		band.append(Vector2(lerpf(x0, x1, k), y + RIBBON_H + sin(k * PI) * -5.0))
	draw_colored_polygon(band, ribbon)
	var line_top := band.slice(0, steps + 1)
	var line_bot := band.slice(steps + 1)
	draw_polyline(line_top, Color(0.85, 0.35, 0.25, 0.8), 2.0, true)
	draw_polyline(band, Color(0.25, 0.06, 0.04), 3.0, true)
	draw_polyline(line_bot, Color(0.25, 0.06, 0.04), 3.0, true)


## Where the menu ropes tie on: the ribbon's bottom edge at offset dx from centre.
func rope_point(dx: float) -> Vector2:
	var k := (dx + 255.0) / 510.0
	return Vector2(WIDTH * 0.5 + dx, RIBBON_Y + RIBBON_H + sin(k * PI) * -5.0 - 2.0)


func _rope(a: Vector2, b: Vector2, w: float) -> void:
	draw_line(a, b, Color(0.3, 0.2, 0.1), w + 3.0, true)
	draw_line(a, b, Color(0.82, 0.68, 0.44), w, true)
	var n := int(a.distance_to(b) / 7.0)
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		draw_line(p - side * w * 0.5 - dir * 2.0, p + side * w * 0.5 + dir * 2.0, Color(0.55, 0.42, 0.24), 1.5, true)


func _anchor(top: Vector2, angle: float, s: float, alpha: float = 1.0) -> void:
	draw_set_transform(top, angle, Vector2(s, s))
	var iron := Color(0.36, 0.3, 0.27, alpha)
	var dark := Color(0.12, 0.08, 0.06, alpha)
	var hi := Color(0.62, 0.42, 0.25, alpha)
	# ring
	draw_arc(Vector2(0, 6), 11, 0, TAU, 20, dark, 9, true)
	draw_arc(Vector2(0, 6), 11, 0, TAU, 20, iron, 5, true)
	# stock (crossbar)
	draw_rect(Rect2(-30, 22, 60, 10), dark)
	draw_rect(Rect2(-28, 24, 56, 6), iron)
	# shank
	draw_rect(Rect2(-7, 18, 14, 78), dark)
	draw_rect(Rect2(-4.5, 20, 9, 74), iron)
	draw_rect(Rect2(-4.5, 20, 3, 74), hi)
	# arms and flukes
	var arm := PackedVector2Array()
	for i in 17:
		var a := lerpf(0.15, PI - 0.15, i / 16.0)
		arm.append(Vector2(cos(a) * 40, 64 + sin(a) * 34))
	draw_polyline(arm, dark, 15, true)
	draw_polyline(arm, iron, 9, true)
	for sx in [-1, 1]:
		var tip := Vector2(sx * 39, 70)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(sx * 12, -24), tip + Vector2(-sx * 10, 4), tip + Vector2(sx * 6, 10)]), dark)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(sx * 9, -18), tip + Vector2(-sx * 6, 3), tip + Vector2(sx * 4, 6)]), iron)
	# rust streaks
	draw_circle(Vector2(-2, 50), 3, Color(0.6, 0.3, 0.12, 0.8))
	draw_circle(Vector2(20, 92), 4, Color(0.6, 0.3, 0.12, 0.7))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
