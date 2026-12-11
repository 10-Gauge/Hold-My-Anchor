extends HBoxContainer
## A row of little readouts, each a drawn icon then a short value (a number,
## a time, a name) and, if it has one, a small bar. Takes the place of a line
## of text: set_items([{icon, text, color, bar, bar_w, dim}, ...]).
## icon: a Glyphs name. text: kept short. color: the icon's (and the bar's)
## colour. bar: 0..1 shows a bar that full. dim: shown faded.

const Glyphs := preload("res://scripts/ui/glyphs.gd")
const TEXT := Color(0.97, 0.95, 0.9)

var icon_px := 20.0
var font_px := 17
var _was := ""


class Icon:
	extends Control
	var what := "coin"
	var col := Color.WHITE
	var px := 20.0

	func _init(w: String, c: Color, p: float) -> void:
		what = w
		col = c
		px = p
		custom_minimum_size = Vector2(p + 4.0, p + 4.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		Glyphs.draw(self, what, size * 0.5, px, col)


class Bar:
	extends Control
	var k := 0.0
	var col := Color.WHITE

	func _init(v: float, c: Color, w: float) -> void:
		k = v
		col = c
		custom_minimum_size = Vector2(w, 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Color(0, 0, 0, 0.4))
		draw_rect(r, Color(1, 1, 1, 0.14))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), col)


func _init(icon_size := 20.0, text_size := 17) -> void:
	icon_px = icon_size
	font_px = text_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 14)


func set_items(items: Array) -> void:
	var sig := var_to_str(items)
	if sig == _was:
		return
	_was = sig
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for it in items:
		var d: Dictionary = it
		var group := HBoxContainer.new()
		group.add_theme_constant_override("separation", 5)
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col: Color = d.get("color", TEXT)
		if bool(d.get("dim", false)):
			group.modulate.a = 0.5
		group.add_child(Icon.new(str(d.get("icon", "coin")), col, icon_px))
		var t := str(d.get("text", ""))
		if not t.is_empty():
			group.add_child(text_label(t, font_px, d.get("text_color", TEXT)))
		if d.has("bar"):
			group.add_child(Bar.new(float(d["bar"]), col, float(d.get("bar_w", 70.0))))
		add_child(group)
	visible = not items.is_empty()


static func text_label(t: String, px: int, col: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_font_override("font", UIKit.heading_font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 4)
	return l
