extends Control
## The sea chart. Shows the salvage spots, which ones the crew has opened up,
## where the barge is and which way she's pointing, and lets anyone mark a
## course for whoever's at the wheel.

signal sail_requested(site_id: int)
signal closed

var _current := 0
var _hauls := 0
var _can_sail := true
var _status := ""
var _course := -1
var _boat_pos := Vector2.ZERO
var _boat_yaw := 0.0
var _chart: _Chart
var _list: VBoxContainer
var _status_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.theme()
	add_child(UIKit.backdrop(Color(0, 0, 0, 0.5)))
	var p := UIKit.panel(820)
	add_child(UIKit.centered(p))
	var box := UIKit.vbox(8)
	p.add_child(box)
	box.add_child(UIKit.title("Sea Chart", 34))

	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", UIKit.paper_style())
	box.add_child(paper)
	_chart = _Chart.new()
	_chart.custom_minimum_size = Vector2(740, 270)
	paper.add_child(_chart)

	_status_label = UIKit.label("", 15, UIKit.ACCENT)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status_label)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 230)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = UIKit.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	box.add_child(UIKit.button("Close the chart  [M]", close, 18))
	_rebuild()


## status is shown when sailing isn't allowed right now (empty if it is).
func refresh(current: int, hauls: int, status: String) -> void:
	_current = current
	_hauls = hauls
	_status = status
	_can_sail = status.is_empty()
	if is_inside_tree():
		_rebuild()


## Where the barge is on the sea, her heading, and the marked course (-1 for none).
func set_boat(pos: Vector2, yaw: float, course: int) -> void:
	_course = course
	_boat_pos = pos
	_boat_yaw = yaw
	if is_inside_tree():
		_rebuild()


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact") or event.is_action_pressed("chart"):
		get_viewport().set_input_as_handled()
		close()


func _rebuild() -> void:
	_chart.current = _current
	_chart.hauls = _hauls
	_chart.boat_pos = _boat_pos
	_chart.boat_yaw = _boat_yaw
	_chart.course = _course
	_chart.queue_redraw()
	_status_label.text = _status if not _can_sail else "Mark a course and whoever's at the wheel gets a heading for it. The red arrow is us."
	for c in _list.get_children():
		c.queue_free()
	for site in Sites.SITES:
		_list.add_child(_row(site))


func _row(site: Dictionary) -> Control:
	var id := int(site["id"])
	var open := Sites.unlocked(id, _hauls)
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.07) if id == _current else Color(1, 1, 1, 0.03)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	row.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	row.add_child(h)
	var info := UIKit.vbox(1)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	var pay := int(roundf((float(site["pay"]) - 1.0) * 100.0))
	var extra := "" if pay == 0 else "   big hauls pay +%d%%" % pay
	info.add_child(UIKit.label("%s%s" % [site["name"], extra], 18, UIKit.TEXT if open else UIKit.MUTED))
	info.add_child(UIKit.label(str(site["blurb"]), 13, UIKit.MUTED))
	if not open:
		info.add_child(UIKit.label(Sites.gate_reason(id, _hauls), 13, Color(1.0, 0.6, 0.45)))
	var label := "Mark course"
	if id == _current:
		label = "Moored here"
	elif id == _course:
		label = "Course set"
	elif not open:
		label = "Locked"
	var press := func() -> void:
		sail_requested.emit(id)
		close()
	var btn := UIKit.button(label, press, 16)
	btn.custom_minimum_size = Vector2(150, 42)
	btn.disabled = id == _current or id == _course or not open or not _can_sail
	h.add_child(btn)
	return row


## Ink drawing of the coast and the spots on old paper.
class _Chart extends Control:
	var current := 0
	var hauls := 0
	var boat_pos := Vector2.ZERO
	var boat_yaw := 0.0
	var course := -1
	const INK := Color(0.25, 0.15, 0.07)
	const INK_FAINT := Color(0.25, 0.15, 0.07, 0.35)
	const SEA := Color(0.35, 0.5, 0.55, 0.16)
	const LAND := Color(0.55, 0.6, 0.35, 0.45)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var font := UIKit.heading_font()
		draw_rect(Rect2(0, 0, w, h), SEA)
		# wavy sea lines
		for row in 7:
			var y := 18.0 + row * 36.0
			var pts := PackedVector2Array()
			for k in 9:
				var x0 := 30.0 + k * 85.0 + (row % 2) * 40.0
				pts.clear()
				for s in 6:
					var t := s / 5.0
					pts.append(Vector2(x0 + t * 22.0, y + sin(t * TAU) * 2.5))
				draw_polyline(pts, INK_FAINT, 1.2, true)
		# the coast and harbour along the bottom
		var coast := PackedVector2Array()
		coast.append(Vector2(0, h))
		for k in 25:
			var t := k / 24.0
			coast.append(Vector2(t * w, h * 0.9 + sin(t * 11.0) * 5.0 + sin(t * 29.0) * 2.0))
		coast.append(Vector2(w, h))
		draw_colored_polygon(coast, LAND)
		draw_polyline(coast.slice(1, coast.size() - 1), INK, 2.0, true)
		draw_string(font, Vector2(w * 0.5 - 30, h - 6), "HARBOUR", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
		# compass rose
		var c := Vector2(w - 60, 52)
		for k in 8:
			var a := TAU * k / 8.0 - PI / 2
			var r := 30.0 if k % 2 == 0 else 16.0
			var tip := c + Vector2(cos(a), sin(a)) * r
			var side := Vector2(cos(a + PI / 2), sin(a + PI / 2)) * 5.0
			draw_colored_polygon(PackedVector2Array([c + side, tip, c - side]), INK if k % 2 == 0 else INK_FAINT)
		draw_string(font, c + Vector2(-5, -34), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
		# the marked course, from where we are
		var here := _sea_to_chart(boat_pos)
		if course >= 0:
			_dashed(here, _pos(course), Color(0.65, 0.12, 0.08))
		# spots
		var taken: Array[Rect2] = []
		for site in Sites.SITES:
			var id := int(site["id"])
			var p := _pos(id)
			var open := Sites.unlocked(id, hauls)
			var col := INK if open else INK_FAINT
			if open:
				draw_line(p + Vector2(-8, -8), p + Vector2(8, 8), Color(0.65, 0.12, 0.08), 3.0, true)
				draw_line(p + Vector2(-8, 8), p + Vector2(8, -8), Color(0.65, 0.12, 0.08), 3.0, true)
			else:
				draw_circle(p, 6.0, col, false, 2.0, true)
			if id == current:
				draw_arc(p, 17.0, 0, TAU, 32, Color(0.65, 0.12, 0.08), 2.5, true)
			var text := str(site["name"])
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var at := _label_at(p, tw, c, taken)
			taken.append(Rect2(at - Vector2(0, 14), Vector2(tw, 18)))
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
			if not open:
				# a small "locked" tucked under the faded name keeps the label narrow
				var lw := font.get_string_size("locked", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				draw_string(font, at + Vector2((tw - lw) * 0.5, 13), "locked", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
				taken[taken.size() - 1].size.y += 12
			if id == current:
				draw_string(font, p + Vector2(-34, -22), "YOU ARE HERE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.65, 0.12, 0.08))
		# the barge: a red arrow pointing the way her bow faces
		var fwd := Vector2(sin(boat_yaw), cos(boat_yaw))
		var fwd_px := Vector2(fwd.x * size.x, fwd.y * size.y).normalized()
		var side := Vector2(-fwd_px.y, fwd_px.x)
		draw_colored_polygon(PackedVector2Array([here + fwd_px * 14.0, here - fwd_px * 8.0 + side * 7.0, here - fwd_px * 4.0, here - fwd_px * 8.0 - side * 7.0]), Color(0.75, 0.12, 0.08))

	## Under the mark, but kept on the paper and clear of the compass rose:
	## names out by the edges were cut off or ran over it.
	func _label_at(p: Vector2, tw: float, rose: Vector2, taken: Array[Rect2]) -> Vector2:
		var rose_box := Rect2(rose - Vector2(36, 40), Vector2(72, 76))
		var best := Vector2(-1, -1)
		# under the mark, then above it, then further out; centred on the mark,
		# then hanging left or right of it: the first spot that's clear wins
		for dy: float in [32.0, -14.0, 48.0, -30.0, 64.0]:
			for ax: float in [0.5, 1.0, 0.0]:
				var at := Vector2(clampf(p.x - tw * ax, 6.0, size.x - tw - 6.0), p.y + dy)
				if at.y > size.y - 4.0 or at.y < 16.0:
					continue
				var box := Rect2(at - Vector2(0, 14), Vector2(tw, 18))
				if box.intersects(rose_box):
					continue
				if best.x < 0.0:
					best = at
				var clear := true
				for t in taken:
					if t.grow(2.0).intersects(box):
						clear = false
						break
				if clear:
					return at
		if best.x < 0.0:
			best = Vector2(rose_box.position.x - tw - 4.0, p.y + 32.0)
		return best

	func _sea_to_chart(p: Vector2) -> Vector2:
		var c := p / Sites.SEA_SCALE + Vector2(0.5, 0.5)
		return Vector2(c.x * size.x, c.y * size.y)

	func _pos(id: int) -> Vector2:
		var c: Vector2 = Sites.get_site(id)["chart"]
		return Vector2(c.x * size.x, c.y * size.y)

	func _dashed(a: Vector2, b: Vector2, col: Color) -> void:
		var d := b - a
		var n := int(d.length() / 12.0)
		for k in n:
			if k % 2 == 0:
				draw_line(a + d * (float(k) / n), a + d * (float(k + 1) / n), col, 2.0, true)
