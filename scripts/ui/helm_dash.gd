extends Control
## The helm's instruments, bottom left while you're at the wheel, drawn rather
## than written:
## - an engine telegraph: a half dial from astern to full ahead with its
##   needle on the order, the order's name small under it;
## - speed, big, and a compass tape with the heading;
## - where she's headed: an arrow turned the way to steer, the place and how
##   far (or the mooring, or why she can't sail);
## - fuel: a can and a bar that goes red when it's low; the swell, if any;
## - anything that needs doing now, as a chip above it all with its keys.

const Glyphs := preload("res://scripts/ui/glyphs.gd")
const KeycapScript := preload("res://scripts/ui/keycap.gd")

const W := 380.0
const H := 132.0
const GLASS := Color(0.05, 0.07, 0.09, 0.6)
const TEXT := Color(0.97, 0.95, 0.9)
const MUTED := Color(0.8, 0.82, 0.85, 0.75)
const ACCENT := Color(1.0, 0.8, 0.28)
const GOOD := Color(0.48, 0.92, 0.45)
const BAD := Color(1.0, 0.4, 0.3)
const SHADOW := Color(0, 0, 0, 0.6)

## sectors of the telegraph, astern to full ahead
const ORDERS := ["ASTERN", "STOP", "SLOW", "HALF", "FULL"]
const ORDER_COLS := [Color(0.95, 0.42, 0.32), Color(0.75, 0.75, 0.75), Color(0.6, 0.85, 0.55),
	Color(0.48, 0.9, 0.45), Color(0.35, 0.95, 0.5)]

var _s: Dictionary = {}
var _needle := 1.0
var _font: Font
var _alert: HBoxContainer
var _alert_sig := ""
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	_font = UIKit.heading_font()
	_alert = HBoxContainer.new()
	_alert.add_theme_constant_override("separation", 6)
	_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert.position = Vector2(0, -50)
	add_child(_alert)
	visible = false


## World.helm_state(); empty hides it.
func set_state(s: Dictionary) -> void:
	visible = not s.is_empty()
	if s.is_empty():
		_s = {}
		return
	if _s.is_empty():
		_needle = float(int(s.get("throttle", 0)) + 1)
	_s = s
	_set_alert(s.get("alert_chip", {}))


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_needle = lerpf(_needle, float(int(_s.get("throttle", 0)) + 1), 1.0 - exp(-delta * 7.0))
	queue_redraw()


## The chip: {icon, keys: [[key, words], ...], text, bad}.
func _set_alert(chip: Dictionary) -> void:
	var sig := var_to_str(chip)
	if sig == _alert_sig:
		return
	_alert_sig = sig
	for c in _alert.get_children():
		_alert.remove_child(c)
		c.queue_free()
	if chip.is_empty():
		return
	var col: Color = BAD if bool(chip.get("bad", false)) else ACCENT
	var StatRow := preload("res://scripts/ui/stat_row.gd")
	_alert.add_child(StatRow.Icon.new(str(chip.get("icon", "warn")), col, 26.0))
	var t := str(chip.get("text", ""))
	if not t.is_empty():
		_alert.add_child(StatRow.text_label(t, 19, col))
	for k in chip.get("keys", []):
		var pair: Array = k
		var gap := Control.new()
		gap.custom_minimum_size.x = 6
		_alert.add_child(gap)
		_alert.add_child(KeycapScript.new(str(pair[0]), false, 34.0))
		_alert.add_child(StatRow.text_label(str(pair[1]), 18))


func _draw() -> void:
	if _s.is_empty():
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = GLASS
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.1)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	_telegraph(Vector2(66, 72), 50.0)
	# speed, big, and the compass tape beside it
	var x0 := 136.0
	var kn := str(int(round(float(_s.get("knots", 0.0)))))
	_text(Vector2(x0, 44), kn, 36, TEXT)
	var kw := _font.get_string_size(kn, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	_text(Vector2(x0 + kw + 4, 44), "kn", 16, MUTED)
	_tape(Rect2(x0 + 78, 14, W - x0 - 78 - 14, 36), float(_s.get("heading", 0.0)))
	# where she's headed
	var y := 74.0
	var tgt: Dictionary = _s.get("target", {})
	if not tgt.is_empty():
		var rel := deg_to_rad(float(tgt.get("rel", 0.0)))
		_turned_arrow(Vector2(x0 + 10, y - 6), rel, 20.0, ACCENT if bool(tgt.get("to", false)) else TEXT)
		var nm := str(tgt.get("name", ""))
		var d := "%d m" % int(tgt.get("dist", 0))
		_text(Vector2(x0 + 28, y), _fit(nm, 16, W - x0 - 28 - 70), 16, TEXT)
		var dw := _font.get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_text(Vector2(W - 14 - dw, y), d, 16, MUTED)
	else:
		var why := str(_s.get("status", ""))
		Glyphs.draw(self, str(_s.get("status_icon", "anchor")), Vector2(x0 + 10, y - 6), 18.0, MUTED)
		_text(Vector2(x0 + 28, y), _fit(why, 15, W - x0 - 42), 15, MUTED)
	# fuel and swell
	y = 106.0
	var fuel := float(_s.get("fuel", 0.0))
	var fmax := maxf(float(_s.get("fuel_max", 1.0)), 1.0)
	var k := clampf(fuel / fmax, 0.0, 1.0)
	var fcol := BAD if k < 0.2 else ACCENT
	if k < 0.2:
		fcol.a = 0.6 + 0.4 * sin(_t * 6.0)
	Glyphs.draw(self, "fuel", Vector2(x0 + 10, y), 18.0, fcol)
	var bar := Rect2(x0 + 28, y - 4, 92, 8)
	draw_rect(Rect2(bar.position + Vector2(0, 2), bar.size), Color(0, 0, 0, 0.4))
	draw_rect(bar, Color(1, 1, 1, 0.14))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), fcol)
	_text(Vector2(bar.end.x + 8, y + 6), "%d L" % int(fuel), 14, MUTED)
	var swell := float(_s.get("swell", 0.0))
	if swell > 0.04:
		var sw := "%.1f m" % swell
		var sx := W - 14 - _font.get_string_size(sw, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		Glyphs.draw(self, "swell", Vector2(sx - 16, y), 18.0, Color(0.6, 0.85, 1.0))
		_text(Vector2(sx, y + 6), sw, 14, MUTED)


## The engine telegraph: five sectors over a half circle, astern on the left.
func _telegraph(c: Vector2, r: float) -> void:
	var n := ORDERS.size()
	var a0 := PI
	var step := PI / n
	draw_circle(c + Vector2(0, 2), r + 4.0, Color(0, 0, 0, 0.25))
	for i in n:
		var col: Color = ORDER_COLS[i]
		var on := absf(_needle - i) < 0.5
		col.a = 0.95 if on else 0.3
		draw_arc(c, r - 6.0, a0 + step * i + 0.04, a0 + step * (i + 1) - 0.04, 10, col, 10.0, true)
	# the needle
	var a := a0 + step * (_needle + 0.5)
	var tip := c + Vector2(cos(a), sin(a)) * (r - 2.0)
	draw_line(c + Vector2(0, 2), tip + Vector2(0, 2), SHADOW, 5.0, true)
	draw_line(c, tip, TEXT, 3.5, true)
	draw_circle(c, 6.0, TEXT)
	draw_circle(c, 2.5, Color(0.1, 0.1, 0.1))
	var order := str(_s.get("order", ""))
	var fs := 14
	while fs > 10 and _font.get_string_size(order, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r * 2.4:
		fs -= 1
	var ow := _font.get_string_size(order, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var idx := clampi(int(round(_needle)), 0, n - 1)
	_text(Vector2(c.x - ow * 0.5, c.y + 24), order, fs, ORDER_COLS[idx] if order.ends_with("AHEAD") or order == "ASTERN" else TEXT)


## A compass tape: ticks every 15°, letters at the quarters, the heading
## marked in the middle with its number over it.
func _tape(r: Rect2, heading: float) -> void:
	draw_rect(r, Color(0, 0, 0, 0.25))
	var span := 90.0
	var mid := r.position.x + r.size.x * 0.5
	var px_per := r.size.x / span
	var first := int(floor((heading - span * 0.5) / 15.0)) * 15
	for d in range(first, int(heading + span * 0.5) + 15, 15):
		var x := mid + (d - heading) * px_per
		if x < r.position.x + 2 or x > r.end.x - 2:
			continue
		var dd := wrapi(d, 0, 360)
		var big := dd % 90 == 0
		draw_line(Vector2(x, r.end.y - (12 if big else 6)), Vector2(x, r.end.y), Color(1, 1, 1, 0.7 if big else 0.35), 1.5)
		if big:
			var letter: String = ["N", "E", "S", "W"][dd / 90]
			var lw := _font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			_text(Vector2(x - lw * 0.5, r.end.y - 14), letter, 13, ACCENT if letter == "N" else TEXT)
	var hs := "%03d°" % int(wrapf(heading, 0.0, 360.0))
	var hw := _font.get_string_size(hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_text(Vector2(mid - hw * 0.5, r.position.y + 13), hs, 14, TEXT)
	draw_colored_polygon(PackedVector2Array([Vector2(mid - 5, r.end.y + 6), Vector2(mid + 5, r.end.y + 6), Vector2(mid, r.end.y)]), ACCENT)


func _turned_arrow(c: Vector2, ang: float, s: float, col: Color) -> void:
	draw_set_transform(c, ang, Vector2.ONE)
	Glyphs.draw(self, "arrow", Vector2.ZERO, s, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _text(at: Vector2, t: String, fs: int, col: Color) -> void:
	draw_string_outline(_font, at + Vector2(0, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.45))
	draw_string(_font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _fit(t: String, fs: int, w: float) -> String:
	if _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 3 and _font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"
