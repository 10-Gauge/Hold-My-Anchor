extends PanelContainer
## The end-of-tide card, mid-screen for a few seconds: the takings big with a
## coin, then a tile each for the big hauls, the small finds and what the sea
## took back, then anything the town paid out and the forecast as icons, and
## what to do next as two little pictures.

const StatRow := preload("res://scripts/ui/stat_row.gd")
const Glyphs := preload("res://scripts/ui/glyphs.gd")

const TEXT := Color(0.97, 0.95, 0.9)
const MUTED := Color(0.8, 0.82, 0.85, 0.8)
const ACCENT := Color(1.0, 0.8, 0.28)
const SEA := Color(0.55, 0.8, 1.0)
const LOST := Color(1.0, 0.5, 0.4)

var _box: VBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.09, 0.66)
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.1)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 20
	sb.content_margin_bottom = 22
	add_theme_stylebox_override("panel", sb)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)


## r: tide, earned, hauls, finds, lost, museum, bank (cash paid, 0 for none),
## forecast (-1 none, 0 fair, 1 rain, 2 storm).
func show_report(r: Dictionary) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_add_centred(StatRow.text_label("TIDE %d" % int(r.get("tide", 0)), 18, MUTED))
	var money := StatRow.new(40.0, 46)
	money.set_items([{"icon": "coin", "text": UIKit.cash(int(r.get("earned", 0))), "color": ACCENT, "text_color": ACCENT}])
	_add_centred(money)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 14)
	tiles.alignment = BoxContainer.ALIGNMENT_CENTER
	tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tiles.add_child(_tile("crate", int(r.get("hauls", 0)), Color(0.9, 0.7, 0.45)))
	tiles.add_child(_tile("shell", int(r.get("finds", 0)), Color(0.95, 0.9, 0.82)))
	tiles.add_child(_tile("wave", int(r.get("lost", 0)), LOST, true))
	_box.add_child(tiles)
	var extra: Array = []
	if int(r.get("museum", 0)) > 0:
		extra.append({"icon": "museum", "text": "+" + UIKit.cash(int(r["museum"])), "color": TEXT})
	if int(r.get("bank", 0)) > 0:
		extra.append({"icon": "bank", "text": "+" + UIKit.cash(int(r["bank"])), "color": ACCENT})
	var fc := int(r.get("forecast", -1))
	if fc >= 0:
		extra.append({"icon": ["sun", "rain", "storm"][clampi(fc, 0, 2)], "text": "Next tide", "color": [ACCENT, SEA, Color(0.75, 0.7, 1.0)][clampi(fc, 0, 2)]})
	if not extra.is_empty():
		var row := StatRow.new(24.0, 18)
		row.set_items(extra)
		_add_centred(row)
	var next := StatRow.new(22.0, 16)
	next.add_theme_constant_override("separation", 26)
	next.set_items([
		{"icon": "anchor", "text": "Spend it at the dock", "color": MUTED, "text_color": MUTED},
		{"icon": "bell", "text": "Ring for another go", "color": MUTED, "text_color": MUTED},
	])
	_add_centred(next)
	# sit dead centre whatever size it came out
	var ms := get_combined_minimum_size()
	offset_left = -ms.x * 0.5
	offset_right = ms.x * 0.5
	offset_top = -ms.y * 0.5 - 40.0
	offset_bottom = ms.y * 0.5 - 40.0


func _add_centred(c: Control) -> void:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(c)


## A square tile: the icon big, the number under it.
func _tile(icon: String, n: int, col: Color, lose := false) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	if lose and n == 0:
		p.modulate.a = 0.4
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := StatRow.Icon.new(icon, col, 34.0)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var l := StatRow.text_label(("-%d" if lose and n > 0 else "%d") % n, 26, col if lose else TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	p.add_child(v)
	p.custom_minimum_size = Vector2(92, 0)
	return p
