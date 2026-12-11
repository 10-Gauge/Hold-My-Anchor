extends HBoxContainer
## The controls for whatever you're driving, laid out like the keyboard: the
## movement keys as a real W-over-ASD cluster with what each does written at
## its side (above W, left of A, right of D, below S), the other keys of the
## job as caps beside it, and the ways out stacked to the right. No panel
## behind it, just shadowed type.

const KeycapScript := preload("res://scripts/ui/keycap.gd")

const CAP := 54.0
const GAP := 7.0
const BOTTOM := 28.0

var _was := ""


## layout: "cluster" {W, A, S, D: label}, "extra" [[key, label], ...],
## "secondary" [[key, label], ...], "left" (sit at the bottom left instead
## of centred, clear of the crane's gauges), "shift" (pixels right of centre,
## clear of the helm card). Empty hides it.
func set_layout(layout: Dictionary) -> void:
	var sig := var_to_str(layout)
	if sig == _was:
		return
	_was = sig
	for c in get_children():
		remove_child(c)
		c.queue_free()
	visible = not layout.is_empty()
	if layout.is_empty():
		return
	add_theme_constant_override("separation", 26)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cl: Dictionary = layout.get("cluster", {})
	if not cl.is_empty():
		add_child(_cluster(cl))
	var extra: Array = layout.get("extra", [])
	if not extra.is_empty():
		add_child(_column(extra, 48.0))
	var sec: Array = layout.get("secondary", [])
	if not sec.is_empty():
		var col := _column(sec, 40.0)
		col.size_flags_vertical = Control.SIZE_SHRINK_END
		add_child(col)
	# sit centred, its bottom a little up from the bottom of the screen
	var ms := get_combined_minimum_size()
	if bool(layout.get("left", false)):
		set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		offset_left = 24.0
		offset_right = 24.0 + ms.x
	else:
		set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		var shift := float(layout.get("shift", 0.0))
		offset_left = -ms.x * 0.5 + shift
		offset_right = ms.x * 0.5 + shift
	offset_top = -BOTTOM - ms.y
	offset_bottom = -BOTTOM


func _cluster(cl: Dictionary) -> Control:
	var side := 120.0  # room for the labels left and right
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := side * 2.0 + CAP * 3.0 + GAP * 2.0
	var h := 28.0 + (CAP + GAP) * 2.0 + 32.0
	box.custom_minimum_size = Vector2(w, h)
	var x0 := side
	var y0 := 28.0
	var spots := {
		"W": Vector2(x0 + CAP + GAP, y0),
		"A": Vector2(x0, y0 + CAP + GAP),
		"S": Vector2(x0 + CAP + GAP, y0 + CAP + GAP),
		"D": Vector2(x0 + (CAP + GAP) * 2.0, y0 + CAP + GAP),
	}
	for k in ["W", "A", "S", "D"]:
		var cap := KeycapScript.new(k, false, CAP)
		cap.position = spots[k]
		cap.modulate.a = 1.0 if cl.has(k) else 0.45
		box.add_child(cap)
	# the labels, each on the side of the cluster its key points to
	if cl.has("W"):
		_place(box, str(cl["W"]), Vector2(spots["W"].x + CAP * 0.5, 0.0), 0.5)
	if cl.has("S"):
		_place(box, str(cl["S"]), Vector2(spots["S"].x + CAP * 0.5, spots["S"].y + CAP + 8.0), 0.5)
	if cl.has("A"):
		_place(box, str(cl["A"]), Vector2(spots["A"].x - 8.0, spots["A"].y + CAP * 0.5 - 11.0), 1.0)
	if cl.has("D"):
		_place(box, str(cl["D"]), Vector2(spots["D"].x + CAP + 8.0, spots["D"].y + CAP * 0.5 - 11.0), 0.0)
	return box


## A label whose anchor point sits at `at`: 0 = its left end, 0.5 = its
## middle, 1 = its right end.
func _place(box: Control, text: String, at: Vector2, align: float) -> void:
	var l := _text(text, 21)
	box.add_child(l)
	var w := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	l.position = Vector2(at.x - w * align, at.y)


func _column(rows: Array, cap: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for r in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in str(r[0]).split("/"):
			row.add_child(KeycapScript.new(k, false, cap))
		var l := _text(str(r[1]), 21 if cap >= 48.0 else 19)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		col.add_child(row)
	return col


func _text(text: String, size_px: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UIKit.heading_font())
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", Color(0.97, 0.95, 0.9))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 4)
	return l
