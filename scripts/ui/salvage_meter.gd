extends Control
## The buried piece you're looking at, drawn round the crosshair with no
## panel behind it:
## - a ring round the crosshair fills as you dig it out (amber while it's
##   stuck, green once the crew could lift it), with a notch on the ring for
##   each hook point, lit gold once it's clear of the mud;
## - under the ring, the lift check: a weight that's green when the slings
##   and the crane can take it and red when they can't, then one hook per
##   sling it would hang from (lit), with the slings it needs but the rigging
##   hasn't got drawn red;
## - for a long piece, a bar with an end at each side that lights when both
##   ends are showing;
## - the piece's name, small, over the ring.

const TRACK := Color(0.0, 0.0, 0.0, 0.35)
const DIM := Color(1, 1, 1, 0.35)
const LIT := Color(1.0, 0.8, 0.28)
const GOOD := Color(0.48, 0.92, 0.45)
const BAD := Color(1.0, 0.4, 0.3)
const TEXT := Color(0.97, 0.95, 0.9)
const SHADOW := Color(0, 0, 0, 0.55)

const RING := 44.0
const THICK := 7.0
const W := 240.0
const H := 210.0

var _s: Dictionary = {}
var _shown_dig := 0.0
var _font: Font
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	_font = UIKit.heading_font()
	visible = false


## name, dig (0..1), points (how many), exposed (how many showing), slings
## (it would hang from), max_slings (the rigging has), needed (slings it
## needs), need_kg (stuck weight), limit_kg (what can pull it), long (needs
## both ends hooked), ends (both ends showing). Empty hides it.
func set_state(s: Dictionary) -> void:
	if s.is_empty():
		visible = false
		_s = {}
		return
	if not visible or str(s.get("name", "")) != str(_s.get("name", "")):
		_shown_dig = float(s.get("dig", 0.0))
	_s = s
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_shown_dig = lerpf(_shown_dig, float(_s.get("dig", 0.0)), 1.0 - exp(-delta * 8.0))
	queue_redraw()


func _draw() -> void:
	if _s.is_empty():
		return
	var ok := float(_s.get("need_kg", 0.0)) <= float(_s.get("limit_kg", 0.0))
	var is_long := bool(_s.get("long", false))
	var long_ok := not is_long or bool(_s.get("ends", false))
	var can := ok and long_ok
	var c := size * 0.5
	# the ring: a soft dark track, then the dug part over it
	var tone := GOOD if can else LIT
	draw_arc(c + Vector2(0, 2), RING, 0.0, TAU, 64, SHADOW, THICK + 3.0, true)
	draw_arc(c, RING, 0.0, TAU, 64, TRACK, THICK + 2.0, true)
	var dug := clampf(_shown_dig, 0.0, 1.0)
	if dug > 0.005:
		draw_arc(c, RING, -PI / 2, -PI / 2 + TAU * dug, 64, tone, THICK, true)
	if can:
		# ready to lift: a slow glow round the outside
		var a := 0.25 + 0.2 * sin(_t * 4.0)
		draw_arc(c, RING + THICK + 2.0, 0.0, TAU, 64, Color(GOOD, a), 3.0, true)
	# a notch on the ring per hook point, gold once it's out of the mud
	var n := int(_s.get("points", 0))
	var shown := int(_s.get("exposed", 0))
	for i in n:
		var ang := -PI / 2 + TAU * (float(i) + 0.5) / maxf(n, 1)
		_ring_hook(c + Vector2(cos(ang), sin(ang)) * RING, i < shown)
	# the name, small and shadowed, over the ring
	var nm := str(_s.get("name", "")).to_upper()
	var fs := 16
	while fs > 11 and _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > W - 8.0:
		fs -= 1
	var tw := _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var np := Vector2(c.x - tw * 0.5, c.y - RING - THICK - 12.0)
	draw_string_outline(_font, np, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, SHADOW)
	draw_string(_font, np, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TEXT)
	# the lift check under the ring: weight, then the slings
	var have := int(_s.get("max_slings", 1))
	var used := int(_s.get("slings", 1))
	var needed := int(_s.get("needed", 1))
	var slots := maxi(have, needed)
	var row_w := 36.0 + slots * 18.0 + (40.0 if is_long else 0.0)
	var x := c.x - row_w * 0.5
	var y := c.y + RING + THICK + 24.0
	_weight(Vector2(x + 12.0, y), GOOD if ok else BAD)
	x += 36.0
	for i in slots:
		var col := LIT if i < used else (BAD if i >= have else DIM)
		_hook(Vector2(x + 9.0, y), col, i < used)
		x += 18.0
	if is_long:
		# a long piece wants both ends hooked
		var col2 := GOOD if long_ok else DIM
		x += 8.0
		draw_line(Vector2(x, y + 2), Vector2(x + 26.0, y + 2), SHADOW, 6.0, true)
		draw_line(Vector2(x, y), Vector2(x + 26.0, y), col2, 4.0, true)
		draw_circle(Vector2(x, y), 4.5, col2)
		draw_circle(Vector2(x + 26.0, y), 4.5, col2)


## A hook-point notch sitting on the ring: a dark disc, gold once it's
## showing.
func _ring_hook(p: Vector2, lit: bool) -> void:
	draw_circle(p + Vector2(0, 2), 9.0, SHADOW)
	draw_circle(p, 8.0, Color(0.1, 0.11, 0.12, 0.9))
	if lit:
		draw_circle(p, 6.5, LIT)
		draw_arc(p, 3.0, 0.0, TAU, 12, Color(0.15, 0.1, 0.02), 2.0, true)
	else:
		draw_arc(p, 3.0, 0.0, TAU, 12, DIM, 1.6, true)


## A little crane hook, filled or just outlined, with a shadow.
func _hook(at: Vector2, col: Color, filled: bool) -> void:
	for pass_i in 2:
		var o := Vector2(0, 2) if pass_i == 0 else Vector2.ZERO
		var cc := SHADOW if pass_i == 0 else col
		var w := 3.5 if pass_i == 0 else 2.4
		draw_line(at + o + Vector2(0, -10), at + o + Vector2(0, 2), cc, w, true)
		draw_arc(at + o + Vector2(-4.5, 2), 4.5, 0.0, PI, 10, cc, w, true)
		draw_line(at + o + Vector2(-9, 2), at + o + Vector2(-9, -2), cc, w, true)
		if filled:
			draw_circle(at + o + Vector2(0, -11), 3.0, cc)
		else:
			draw_arc(at + o + Vector2(0, -11), 2.6, 0.0, TAU, 10, cc, 1.6, true)


## A weight with its handle, with a shadow.
func _weight(at: Vector2, col: Color) -> void:
	for pass_i in 2:
		var o := Vector2(0, 2) if pass_i == 0 else Vector2.ZERO
		var cc := SHADOW if pass_i == 0 else col
		var pts := PackedVector2Array([at + o + Vector2(-10, 8), at + o + Vector2(10, 8), at + o + Vector2(6, -5), at + o + Vector2(-6, -5)])
		draw_colored_polygon(pts, cc)
		draw_arc(at + o + Vector2(0, -8), 3.6, PI, TAU, 10, cc, 2.4, true)
