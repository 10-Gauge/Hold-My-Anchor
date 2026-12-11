extends Control
## A little instrument by the crosshair for the buried salvage you're looking
## at: how far it's dug out (the ring), which hook points are showing (pips
## round the inside, filled when clear of the mud), the slings it would hang
## from (filled hooks) against what it needs, and its weight stuck in the mud
## against what those slings and the crane can lift (green once they can).

const GLASS := Color(0.05, 0.07, 0.09, 0.62)
const EDGE := Color(1, 1, 1, 0.1)
const DIM := Color(1, 1, 1, 0.22)
const LIT := Color(1.0, 0.82, 0.3)
const GOOD := Color(0.45, 0.9, 0.45)
const BAD := Color(1.0, 0.42, 0.32)
const TEXT := Color(0.95, 0.93, 0.88)

const RING := 26.0
const W := 236.0
const H := 76.0

var _s: Dictionary = {}
var _shown_dig := 0.0
var _shown_load := 0.0
var _font: Font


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
		_shown_load = _load_k(s)
	_s = s
	visible = true


func _load_k(s: Dictionary) -> float:
	return clampf(float(s.get("need_kg", 0.0)) / maxf(float(s.get("limit_kg", 1.0)), 1.0), 0.0, 1.6)


func _process(delta: float) -> void:
	if not visible:
		return
	_shown_dig = lerpf(_shown_dig, float(_s.get("dig", 0.0)), 1.0 - exp(-delta * 8.0))
	_shown_load = lerpf(_shown_load, _load_k(_s), 1.0 - exp(-delta * 8.0))
	queue_redraw()


func _draw() -> void:
	if _s.is_empty():
		return
	var ok := float(_s.get("need_kg", 0.0)) <= float(_s.get("limit_kg", 0.0))
	var long_ok := not bool(_s.get("long", false)) or bool(_s.get("ends", false))
	var can := ok and long_ok
	draw_style_box(_glass(), Rect2(Vector2.ZERO, size))
	# the dig ring, round a circle of hook-point pips
	var c := Vector2(10.0 + RING + 4.0, H * 0.5)
	draw_arc(c, RING, 0.0, TAU, 48, Color(1, 1, 1, 0.12), 6.0, true)
	if _shown_dig > 0.005:
		draw_arc(c, RING, -PI / 2, -PI / 2 + TAU * clampf(_shown_dig, 0.0, 1.0), 48, GOOD if can else LIT, 6.0, true)
	var n := maxi(int(_s.get("points", 0)), 1)
	var shown := int(_s.get("exposed", 0))
	for i in n:
		var a := -PI / 2 + TAU * float(i) / n
		var p := c + Vector2(cos(a), sin(a)) * (RING - 13.0)
		if i < shown:
			draw_circle(p, 4.2, TEXT)
		else:
			draw_arc(p, 4.0, 0.0, TAU, 12, DIM, 1.6, true)
	# the name, small
	var x0 := c.x + RING + 14.0
	var nm := str(_s.get("name", "")).to_upper()
	var fs := 15
	while fs > 10 and _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > W - x0 - 10.0:
		fs -= 1
	draw_string_outline(_font, Vector2(x0, 22), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.6))
	draw_string(_font, Vector2(x0, 22), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TEXT)
	# slings: one hook per sling the rigging has, filled for those it'd hang
	# from; the ones it needs but the rigging hasn't got are drawn red
	var have := int(_s.get("max_slings", 1))
	var used := int(_s.get("slings", 1))
	var needed := int(_s.get("needed", 1))
	var slots := maxi(have, needed)
	for i in slots:
		var hp := Vector2(x0 + 7.0 + i * 17.0, 40.0)
		var col := TEXT if i < used else (BAD if i >= have else DIM)
		_hook(hp, col, i < used)
	if bool(_s.get("long", false)):
		# a long piece wants both ends hooked: two little end marks
		var ex := x0 + 10.0 + slots * 17.0
		var col2 := GOOD if bool(_s.get("ends", false)) else LIT
		draw_line(Vector2(ex, 40), Vector2(ex + 22.0, 40), col2, 2.0, true)
		draw_circle(Vector2(ex, 40), 3.0, col2)
		draw_circle(Vector2(ex + 22.0, 40), 3.0, col2)
	# stuck weight against what can lift it: the bar fills with the weight,
	# the tick is the limit; green once the slings and crane can take it
	var bar := Rect2(x0, 56.0, W - x0 - 12.0, 8.0)
	draw_rect(bar, Color(1, 1, 1, 0.1))
	var k := clampf(_shown_load / 1.6, 0.0, 1.0)
	var fill := Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y))
	draw_rect(fill, GOOD if ok else BAD.lerp(LIT, clampf(1.6 - _shown_load, 0.0, 1.0)))
	var tick := bar.position.x + bar.size.x / 1.6
	draw_line(Vector2(tick, bar.position.y - 4.0), Vector2(tick, bar.end.y + 4.0), TEXT, 2.0)
	_weight(Vector2(x0 - 1.0, 60.0) + Vector2(-11.0, 0.0), GOOD if ok else BAD)


func _glass() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = GLASS
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(1)
	sb.border_color = EDGE
	return sb


## A little crane hook, filled or just outlined.
func _hook(at: Vector2, col: Color, filled: bool) -> void:
	draw_line(at + Vector2(0, -8), at + Vector2(0, 1), col, 2.0, true)
	draw_arc(at + Vector2(-3.5, 1), 3.5, 0.0, PI, 10, col, 2.0, true)
	draw_line(at + Vector2(-7, 1), at + Vector2(-7, -2), col, 2.0, true)
	if filled:
		draw_circle(at + Vector2(0, -9), 2.4, col)
	else:
		draw_arc(at + Vector2(0, -9), 2.2, 0.0, TAU, 10, col, 1.4, true)


## A little weight, for the load bar.
func _weight(at: Vector2, col: Color) -> void:
	var pts := PackedVector2Array([at + Vector2(-5, 5), at + Vector2(5, 5), at + Vector2(3, -3), at + Vector2(-3, -3)])
	draw_colored_polygon(pts, col)
	draw_arc(at + Vector2(0, -5), 2.2, PI, TAU, 8, col, 1.5, true)
