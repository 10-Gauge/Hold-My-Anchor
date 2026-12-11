extends HBoxContainer
## The controls for whatever you're driving, shown as a slice of the real
## keyboard: every key in the slice sits where it is on a QWERTY board, the
## ones that do something drawn as full keycaps and the rest as faint ghosts
## fading out towards the edges, so your hand knows where to go without
## reading. What each key does hangs off it on a thin leader line: above the
## board for the top row, below it for the rest, out to the side for the
## keys at the ends of the home row. Mouse buttons sit to the right.

const KeycapScript := preload("res://scripts/ui/keycap.gd")

const CAP := 50.0
const GAP := 6.0
const U := CAP + GAP
const BOTTOM := 24.0
const TEXT := 20
const RAIL := 30.0       # from the board's edge to the first row of labels

## The letter rows and how far each is staggered, in key widths.
const ROWS := ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
const STAGGER := [0.0, 0.25, 0.75]

var _was := ""


## layout: "cluster" {W, A, S, D: label}, "extra" [[key, label], ...],
## "secondary" [[key, label], ...], "left" (sit at the bottom left instead
## of centred), "shift" (pixels right of centre). Empty hides it.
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
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var used: Array = []  # [key, label]
	var cl: Dictionary = layout.get("cluster", {})
	for k in ["W", "A", "S", "D"]:
		if cl.has(k):
			used.append([k, str(cl[k])])
	for r: Array in layout.get("extra", []) + layout.get("secondary", []):
		for k in str(r[0]).split("/"):
			used.append([k, str(r[1])])
	add_child(Board.new(used))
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


class Board extends Control:
	var _caps: Array = []      # [key, top-left, width, used]
	var _labels: Array = []    # [Label, point on the key, label anchor, side]
	var _mouse: Array = []

	## Where a key sits, in pixels from Q's top-left; null for keys that
	## aren't on the board (the mouse buttons).
	static func spot(k: String) -> Variant:
		k = k.to_upper()
		if k.length() == 1:
			for row in ROWS.size():
				var i: int = (ROWS[row] as String).find(k)
				if i >= 0:
					return Vector2((i + float(STAGGER[row])) * U, row * U)
		match k:
			"SPACE":
				return Vector2(2.75 * U, 3.0 * U)
			"SHIFT":
				return Vector2(-0.75 * U, 2.0 * U)
			"CTRL":
				return Vector2(-0.75 * U, 3.0 * U)
			"TAB":
				return Vector2(-1.5 * U, 0.0)
		return null

	static func key_w(k: String) -> float:
		match k:
			"SPACE":
				return U * 5.0 - GAP
			"SHIFT", "CTRL", "TAB":
				return U * 1.4 - GAP
		return CAP

	static func _by_x(a: String, b: String) -> bool:
		return (spot(a) as Vector2).x < (spot(b) as Vector2).x

	func _init(used: Array) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var keys := {}
		for u: Array in used:
			var k := str(u[0]).to_upper()
			if spot(k) == null:
				_mouse.append(u)
			else:
				keys[k] = str(u[1])
		if keys.is_empty():
			_build()
			return
		# the slice of the board: the letter keys round the used ones
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for k: String in keys:
			var p: Vector2 = spot(k)
			lo = lo.min(p)
			hi = hi.max(p + Vector2(key_w(k), CAP))
		var span_lo := lo.x - U * 0.6
		var span_hi := hi.x + U * 0.6
		for row in ROWS.size():
			if row * U + CAP < lo.y - 1.0 or row * U > hi.y + 1.0:
				continue
			var keys_row: String = ROWS[row]
			for i in keys_row.length():
				var k := keys_row[i]
				var at: Vector2 = spot(k)
				if at.x + CAP < span_lo or at.x > span_hi or keys.has(k):
					continue
				_caps.append([k, at, CAP, false])
		for k: String in keys:
			_caps.append([k, spot(k), key_w(k), true])
		# which side of the board each label hangs off
		var home: Array = []
		for k: String in keys:
			if is_equal_approx((spot(k) as Vector2).y, U):
				home.append(k)
		home.sort_custom(_by_x)
		var top: Array = []
		var bottom: Array = []
		for k: String in keys:
			var p: Vector2 = spot(k)
			var row := int(round(p.y / U))
			if row == 0:
				top.append(k)
			elif row == 1 and home.size() > 1 and k == home[0] and not _cap_beside(p, -1.0):
				var l := _text(keys[k])
				var lw := _w(l)
				_labels.append([l, p + Vector2(0, CAP * 0.5), Vector2(span_lo - 12.0 - lw, p.y + CAP * 0.5), "left"])
			elif row == 1 and home.size() > 1 and k == home[home.size() - 1] and not _cap_beside(p, 1.0):
				_labels.append([_text(keys[k]), p + Vector2(key_w(k), CAP * 0.5), Vector2(span_hi + 12.0, p.y + CAP * 0.5), "right"])
			elif row == 1 and not _used_near(keys, p, -1.0):
				top.append(k)
			else:
				bottom.append(k)
		_rail(top, keys, true, lo.y)
		_rail(bottom, keys, false, hi.y)
		_build()

	## Is there any key (ghost or not) right next to `p` in its row, to the
	## left (-1) or right (+1)?
	func _cap_beside(p: Vector2, dir: float) -> bool:
		for c: Array in _caps:
			var q: Vector2 = c[1]
			if absf(q.y - p.y) < 1.0 and (q.x - p.x) * dir > 1.0:
				return true
		return false

	## Is a used key in the row above (-1) or below (+1) overlapping `p`'s column?
	func _used_near(keys: Dictionary, p: Vector2, dir: float) -> bool:
		for k: String in keys:
			var q: Vector2 = spot(k)
			if is_equal_approx(q.y, p.y + dir * U) and absf(q.x - p.x) < CAP * 0.9:
				return true
		return false

	## Lays a row of labels along the top or bottom of the board, each as
	## near over or under its key as it can get, pushed sideways to clear its
	## neighbours, its leader line stepping across to it.
	func _rail(ks: Array, keys: Dictionary, above: bool, edge: float) -> void:
		ks.sort_custom(_by_x)
		var items: Array = []  # [key, label, width, want x, x]
		for k: String in ks:
			var p: Vector2 = spot(k)
			var l := _text(keys[k])
			var lw := _w(l)
			var cx := p.x + key_w(k) * 0.5
			items.append([k, l, lw, cx, cx])
		# push apart left to right, then ease the whole run back to centre
		for pass_i in 3:
			for i in range(1, items.size()):
				var a: Array = items[i - 1]
				var b: Array = items[i]
				var need := float(a[4]) + float(a[2]) * 0.5 + 22.0 + float(b[2]) * 0.5
				if float(b[4]) < need:
					b[4] = need
			if pass_i < 2 and items.size() > 1:
				var drift := 0.0
				for it: Array in items:
					drift += float(it[4]) - float(it[3])
				drift /= items.size()
				for it: Array in items:
					it[4] = float(it[4]) - drift
		for it: Array in items:
			var k: String = it[0]
			var p: Vector2 = spot(k)
			var y := edge - RAIL if above else edge + RAIL
			_labels.append([it[1], Vector2(float(it[3]), p.y if above else p.y + CAP), Vector2(float(it[4]), y), "top" if above else "bottom"])

	## How wide a label's text is, shadow included.
	func _w(l: Label) -> float:
		return UIKit.heading_font().get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT).x + 6.0

	func _text(t: String) -> Label:
		var l := Label.new()
		l.text = t
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", UIKit.heading_font())
		l.add_theme_font_size_override("font_size", TEXT)
		l.add_theme_color_override("font_color", Color(0.98, 0.96, 0.9))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 5)
		return l

	func _label_rect(e: Array, sz: Vector2) -> Rect2:
		var a: Vector2 = e[2]
		match str(e[3]):
			"top":
				return Rect2(Vector2(a.x - sz.x * 0.5, a.y - sz.y), sz)
			"bottom":
				return Rect2(Vector2(a.x - sz.x * 0.5, a.y), sz)
		return Rect2(Vector2(a.x, a.y - sz.y * 0.5), sz)

	## Makes the keys and labels, everything moved so the top-left is 0, 0.
	func _build() -> void:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for c: Array in _caps:
			lo = lo.min(c[1])
			hi = hi.max((c[1] as Vector2) + Vector2(c[2], CAP + 6.0))
		for e: Array in _labels:
			var r := _label_rect(e, (e[0] as Label).get_combined_minimum_size())
			lo = lo.min(r.position)
			hi = hi.max(r.end)
		if _caps.is_empty():
			lo = Vector2.ZERO
			hi = Vector2.ZERO
		var off := -lo
		# the ghosts fade out away from the keys that do something
		var centre := Vector2.ZERO
		var n := 0
		for c: Array in _caps:
			if c[3]:
				centre += (c[1] as Vector2) + Vector2(c[2], CAP) * 0.5
				n += 1
		centre /= maxf(n, 1)
		var reach := 0.0
		for c: Array in _caps:
			if c[3]:
				reach = maxf(reach, ((c[1] as Vector2) + Vector2(c[2], CAP) * 0.5 - centre).length())
		for c: Array in _caps:
			var cap := KeycapScript.new(str(c[0]), false, CAP)
			cap.position = (c[1] as Vector2) + off
			if not c[3]:
				var d := ((c[1] as Vector2) + Vector2(CAP, CAP) * 0.5 - centre).length()
				var a := clampf(0.4 * (1.0 - (d - reach * 0.5) / (reach + U * 1.5)), 0.08, 0.4)
				cap.modulate = Color(0.62, 0.66, 0.7, a)
			add_child(cap)
		for e: Array in _labels:
			var l: Label = e[0]
			l.position = _label_rect(e, l.get_combined_minimum_size()).position + off
			e[1] = (e[1] as Vector2) + off
			e[2] = (e[2] as Vector2) + off
			add_child(l)
		var size_now := hi - lo
		var mx := size_now.x + (28.0 if not _caps.is_empty() else 0.0)
		for i in _mouse.size():
			var m: Array = _mouse[i]
			var cap := KeycapScript.new(str(m[0]), false, CAP)
			cap.position = Vector2(mx, off.y + U * 0.5 + i * U * 1.25)
			add_child(cap)
			var l := _text(str(m[1]))
			l.position = cap.position + Vector2(cap.custom_minimum_size.x + 10.0, CAP * 0.5 - l.get_combined_minimum_size().y * 0.5)
			add_child(l)
			size_now.x = maxf(size_now.x, l.position.x + l.get_combined_minimum_size().x)
			size_now.y = maxf(size_now.y, cap.position.y + CAP + 6.0)
		custom_minimum_size = size_now
		queue_redraw()

	## The leader lines, drawn under the keys: from the edge of each key out
	## to its label, with a dot where it leaves the key.
	func _draw() -> void:
		var line := Color(0.98, 0.95, 0.85, 0.9)
		var shade := Color(0, 0, 0, 0.45)
		for e: Array in _labels:
			var a: Vector2 = e[1]
			var b: Vector2 = e[2]
			var pts: PackedVector2Array
			match str(e[3]):
				"top", "bottom":
					var dir := -1.0 if e[3] == "top" else 1.0
					var end := Vector2(b.x, b.y - dir * 3.0)
					if absf(a.x - b.x) < 2.0:
						pts = PackedVector2Array([a, end])
					else:
						# straight out of the board, across, then to the label
						var turn := end.y - dir * 9.0
						pts = PackedVector2Array([a, Vector2(a.x, turn), Vector2(b.x, turn), end])
				"left":
					pts = PackedVector2Array([a, Vector2(b.x + (e[0] as Label).get_combined_minimum_size().x + 5.0, b.y)])
				_:
					pts = PackedVector2Array([a, Vector2(b.x - 5.0, b.y)])
			var sh := PackedVector2Array()
			for q in pts:
				sh.append(q + Vector2(0, 1.5))
			draw_polyline(sh, shade, 3.5, true)
			draw_polyline(pts, line, 2.0, true)
			draw_circle(a, 4.5, shade)
			draw_circle(a, 3.2, line)
