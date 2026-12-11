class_name CraneGauge
extends Control
## The crane's instrument cluster: a board of brass instruments in the corner
## of the operator's screen. A load dial with its working and breaking loads
## banded on the face, the strain meter, a hook for every sling, warning
## lamps, the load chart with the boom's reach plotted on it, and a bubble
## for the barge's list. What's wrong and what to do about it goes on a note
## pinned above. Anyone standing near a hard lift gets a pocket version.
##
## Everything's drawn here from the numbers in set_state() (see
## Crane.gauge_state()), eased so needles swing and lamps fade.

const BOARD := Vector2(548, 226)
const POCKET := Vector2(268, 96)
const NOTE_W := 400.0
const DRAWN := 0.9  # the whole cluster's drawn at this size
const BRASS := Color(0.8, 0.62, 0.26)
const BRASS_DARK := Color(0.4, 0.27, 0.09)
const BRASS_LIGHT := Color(1.0, 0.88, 0.5)
const FACE := Color(0.95, 0.9, 0.76)
const GREEN := Color(0.33, 0.6, 0.28)
const AMBER := Color(0.95, 0.65, 0.12)
const RED := Color(0.84, 0.19, 0.12)
const STEEL := Color(0.62, 0.64, 0.66)
const RECESS := Color(0.09, 0.07, 0.05)
const DIAL_FROM := 150.0   # degrees, clockwise from east: the needle's rest
const DIAL_SWEEP := 240.0

var compact := false
var _d := {}
var _live := false
var _show := 0.0
var _t := 0.0
# what's drawn, easing toward what's so
var _kg := 0.0
var _kg_v := 0.0
var _work := 2000.0
var _parts := 3000.0
var _top := 4000.0
var _strain := 0.0
var _list := 0.0
var _boom := 8.0
var _about := 0.0
var _lamps := {}       # name -> brightness
var _note := 0.0
var _note_head := ""
var _note_body := ""
var _lost := 0
var _notes := PackedStringArray()
var _jolt := 0.0
var _rigged_was := 0
var _board_box: StyleBox
var _paper_box: StyleBoxTexture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_board_box = UIKit.board_style()
	_paper_box = UIKit.paper_style()


## d: Crane.gauge_state(), plus "lost" (slings gone for good) and "notes"
## (extra lines for the pinned note). Empty puts the cluster away.
func set_state(d: Dictionary, pocket := false) -> void:
	_live = not d.is_empty()
	if not _live:
		return
	if not visible or pocket != compact:
		# straight to the truth when it first comes up: no needle sweeping in
		_kg = d["load_kg"]
		_kg_v = 0.0
		_work = d["work_kg"]
		_parts = d["break_kg"]
		_top = _scale_top(_parts)
		_strain = d["strain"]
		_list = d["list_deg"]
		_boom = d["boom"]
		_rigged_was = d["rigged"]
	compact = pocket
	if int(d["rigged"]) < _rigged_was and float(d["strain"]) > 0.05:
		# one's just gone: the whole board jumps
		_jolt = 1.0
	_rigged_was = d["rigged"]
	_d = d
	_lost = d.get("lost", 0)
	_notes = d.get("notes", PackedStringArray())
	visible = true


static func _scale_top(parts_at: float) -> float:
	# a round number of tonnes with room past the breaking load
	var want := parts_at * 1.18
	for step: float in [1000.0, 2000.0, 2500.0, 4000.0, 5000.0, 8000.0, 10000.0, 12000.0, 16000.0, 20000.0, 30000.0, 40000.0, 60000.0, 80000.0]:
		if step >= want:
			return step
	return ceilf(want / 20000.0) * 20000.0


func _process(delta: float) -> void:
	_t += delta
	_show = move_toward(_show, 1.0 if _live else 0.0, delta * 5.0)
	if _show <= 0.0 and not _live:
		visible = false
		return
	if _d.is_empty():
		return
	var fast := 1.0 - exp(-10.0 * delta)
	var slow := 1.0 - exp(-4.0 * delta)
	# the needle's on a spring: it overshoots a touch and settles
	var want: float = _d["load_kg"]
	_kg_v += ((want - _kg) * 90.0 - _kg_v * 13.0) * minf(delta, 0.05)
	_kg += _kg_v * minf(delta, 0.05)
	_work = lerpf(_work, _d["work_kg"], slow)
	_parts = lerpf(_parts, _d["break_kg"], slow)
	_top = lerpf(_top, _scale_top(_d["break_kg"]), slow)
	_strain = lerpf(_strain, _d["strain"], fast)
	_list = lerpf(_list, _d["list_deg"], slow)
	_boom = lerpf(_boom, _d["boom"], fast)
	_about = move_toward(_about, 1.0 if float(_d["strain"]) >= float(_d["warn"]) else 0.0, delta * 6.0)
	_jolt = move_toward(_jolt, 0.0, delta * 2.5)
	var over: bool = float(_d["load_kg"]) > float(_d["rated_kg"]) + 1.0 and float(_d["rated_kg"]) < float(_d["cap_kg"]) - 1.0
	var list: float = absf(_d["list_deg"])
	var short: bool = _d["attached"] and int(_d["needed"]) > int(_d["rigged"])
	_lamp("stall", _d["stalled"] or float(_d["cable_out"]) > 0.0, delta)
	_lamp("reach", over or (_d["fix"] as String).contains("load chart") or (_d["fix"] as String).contains("boom in"), delta)
	_lamp("slings", short, delta)
	_lamp("list", list >= float(_d["list_caution"]), delta)
	var head: String = _d["head"]
	var body := (_d["fix"] as String).replace("\n", " ")
	for n in _notes:
		body = n if body.is_empty() else "%s  %s" % [body, n]
	if float(_d["cable_out"]) > 0.0:
		var wait := "A new hook's being reeved: %d s." % int(ceilf(_d["cable_out"]))
		body = wait if body.is_empty() else "%s  %s" % [wait, body]
	if head.is_empty() and not body.is_empty():
		head = "NOTE"
	var noted := not body.is_empty() and not compact
	if noted:
		_note_head = head
		_note_body = body
	_note = move_toward(_note, 1.0 if noted else 0.0, delta * 5.0)
	modulate.a = 1.0 - pow(1.0 - _show, 3.0)
	queue_redraw()


func _lamp(lamp: String, on: bool, delta: float) -> void:
	_lamps[lamp] = move_toward(float(_lamps.get(lamp, 0.0)), 1.0 if on else 0.0, delta * 7.0)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if _d.is_empty():
		return
	var board := POCKET if compact else BOARD
	# sits in the bottom right corner of whatever it's given, sliding up into view
	var ease_in := 1.0 - pow(1.0 - _show, 3.0)
	var at := size - board * DRAWN + Vector2(0, (1.0 - ease_in) * 40.0)
	if _jolt > 0.0:
		at += Vector2(sin(_t * 70.0), cos(_t * 83.0)) * 3.0 * _jolt * _jolt
	draw_set_transform(at, 0.0, Vector2.ONE * DRAWN)
	if compact:
		_draw_pocket()
		return
	if _note > 0.0:
		_draw_note(at)
		draw_set_transform(at, 0.0, Vector2.ONE * DRAWN)
	_board(Rect2(Vector2.ZERO, BOARD))
	_dial(Vector2(100, 116), 82.0, true)
	_strain_meter(Rect2(202, 36, 184, 18), true)
	_slings(Rect2(202, 80, 184, 40), 1.0)
	_lamp_row(Vector2(202, 141), 184.0)
	_windows(Rect2(202, 180, 184, 28))
	_chart(Rect2(402, 22, 130, 92))
	_level(Rect2(402, 136, 130, 70))


func _board(r: Rect2) -> void:
	# a soft shadow under it, then the stained board with its nails
	for k in 4:
		draw_rect(r.grow(2.0 + k * 2.0).abs(), Color(0, 0, 0, 0.09))
	draw_style_box(_board_box, r)
	# glows red round the edge when it's about to go
	if _about > 0.0:
		var beat := 0.5 + 0.5 * sin(_t * 12.0)
		for k in 3:
			draw_rect(r.grow(-2.0 - k * 2.0), Color(1.0, 0.2, 0.1, _about * (0.5 - k * 0.14) * (0.45 + 0.55 * beat)), false, 2.5)


func _ang(k: float) -> float:
	return deg_to_rad(DIAL_FROM + DIAL_SWEEP * clampf(k, -0.02, 1.03))


func _dial(c: Vector2, r: float, full: bool) -> void:
	var face_r := r - (9.0 if full else 5.0)
	# brass bezel: dark rim, bright lip, turned face
	draw_circle(c + Vector2(0, 2.5), r + 1.5, Color(0, 0, 0, 0.45))
	draw_circle(c, r, BRASS_DARK)
	draw_circle(c, r - 1.5, BRASS)
	draw_arc(c, r - 3.0, deg_to_rad(190), deg_to_rad(300), 24, BRASS_LIGHT, 2.0, true)
	draw_arc(c, r - 3.0, deg_to_rad(20), deg_to_rad(120), 24, BRASS_DARK.lerp(BRASS, 0.4), 2.0, true)
	draw_circle(c, face_r + 1.5, BRASS_DARK)
	draw_texture_rect(UIArt.dial_face(int(face_r) * 2), Rect2(c - Vector2.ONE * face_r, Vector2.ONE * face_r * 2.0), false)
	var top := maxf(_top, 1.0)
	var band_r := face_r - (9.0 if full else 6.0)
	var band_w := 9.0 if full else 6.0
	var a_work := _ang(_work / top)
	var a_parts := _ang(_parts / top)
	draw_arc(c, band_r, _ang(0.0), a_work, 40, GREEN, band_w, true)
	draw_arc(c, band_r, a_work, a_parts, 24, AMBER, band_w, true)
	draw_arc(c, band_r, a_parts, _ang(1.0), 16, RED, band_w, true)
	# the red end of the scale throbs once the needle's in it
	if _kg > _work:
		var k := clampf((_kg - _work) / maxf(_parts - _work, 1.0), 0.0, 1.0)
		draw_arc(c, band_r, a_parts, _ang(1.0), 16, Color(1.0, 0.5, 0.3, k * (0.4 + 0.4 * sin(_t * 10.0))), band_w, true)
	# ticks: a long one on every whole step, short ones between
	var step := _tick_step(top)
	var minor := step / (5.0 if full else 2.0)
	var n := int(floor(top / minor + 0.001))
	var numerals := UIKit.heading_font()
	for i in n + 1:
		var v := i * minor
		var whole := absf(fmod(v + step * 0.5, step) - step * 0.5) < 1.0
		var a := _ang(v / top)
		var dir := Vector2(cos(a), sin(a))
		var outer := band_r + band_w * 0.5
		var inner := outer - (band_w + 5.0 if whole else band_w * 0.6)
		draw_line(c + dir * inner, c + dir * outer, UIKit.INK, 2.0 if whole else 1.0, true)
		if whole and full:
			var label := _tonnes(v)
			_text(c + dir * (inner - 10.0) + Vector2(0, 5.0), label, 13, UIKit.INK, numerals)
	# marked where it matters
	if full:
		_flag(c, band_r + band_w * 0.5 + 1.0, a_work, GREEN.darkened(0.35))
		_flag(c, band_r + band_w * 0.5 + 1.0, a_parts, RED.darkened(0.2))
		_text(c + Vector2(0, 27.0), "LOAD", 10, UIKit.INK.lerp(FACE, 0.3), UIKit.body_font())
		# what it reads, in the gap at the foot of the dial
		var reading := RED.darkened(0.25) if _kg > _work else UIKit.INK
		_text(c + Vector2(0, 48.0), "%.2f t" % (maxf(_kg, 0.0) / 1000.0), 20, reading, numerals)
		_text(c + Vector2(0, 61.0), "safe %.1f t" % (_work / 1000.0), 11, UIKit.INK.lerp(FACE, 0.2), UIKit.body_font())
	# the needle, shivering when the gear's suffering or the winch has stalled
	var shiver := (sin(_t * 61.0) + sin(_t * 37.0 + 1.3)) * 0.5
	var shake := shiver * (0.012 + 0.045 * _strain) if (_strain > 0.03 or bool(_d["stalled"])) else 0.0
	var a_needle := _ang(_kg / top) + shake
	_needle(c, a_needle, band_r + 1.0, 3.2 if full else 2.2)
	# glass
	draw_arc(c, face_r - 3.0, deg_to_rad(200), deg_to_rad(250), 12, Color(1, 1, 1, 0.22), 2.0, true)


func _needle(c: Vector2, a: float, length: float, half: float) -> void:
	var dir := Vector2(cos(a), sin(a))
	var side := Vector2(-dir.y, dir.x)
	var shadow := Vector2(1.5, 2.5)
	var shape := PackedVector2Array([c - dir * length * 0.2 + side * half, c + dir * length, c - dir * length * 0.2 - side * half])
	var under := PackedVector2Array()
	for p in shape:
		under.append(p + shadow)
	draw_colored_polygon(under, Color(0, 0, 0, 0.3))
	draw_colored_polygon(shape, Color(0.7, 0.1, 0.06))
	draw_line(c - dir * length * 0.2, c + dir * length, Color(0.95, 0.35, 0.25), 1.0, true)
	draw_circle(c, half * 2.2, BRASS_DARK)
	draw_circle(c, half * 1.8, BRASS)
	draw_circle(c - Vector2(0.8, 0.8) * half * 0.5, half * 0.7, BRASS_LIGHT)


func _flag(c: Vector2, r: float, a: float, color: Color) -> void:
	var dir := Vector2(cos(a), sin(a))
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([c + dir * r, c + dir * (r + 7.0) + side * 4.0, c + dir * (r + 7.0) - side * 4.0]), color)


static func _tick_step(top: float) -> float:
	for step: float in [500.0, 1000.0, 2000.0, 5000.0, 10000.0, 20000.0]:
		if top / step <= 6.01:
			return step
	return 20000.0


static func _tonnes(kg: float) -> String:
	var t := kg / 1000.0
	return ("%d" % int(roundf(t))) if absf(t - roundf(t)) < 0.01 else ("%.1f" % t)


## A glass tube in a brass frame that fills as the gear's overworked.
func _strain_meter(r: Rect2, full: bool) -> void:
	var warn: float = _d["warn"]
	var flash := _about * (0.5 + 0.5 * sin(_t * 14.0))
	if full:
		if _about > 0.5:
			# the label gives way to a red plate that won't be ignored
			var plate := Rect2(r.position + Vector2(0, -20.0), Vector2(r.size.x, 17.0))
			draw_rect(plate, RED.lerp(Color(1.0, 0.45, 0.3), flash))
			draw_rect(plate, Color(0.25, 0.03, 0.02), false, 1.5)
			_text(plate.get_center() + Vector2(0, 5.0), "ABOUT TO GO", 14, Color(1.0, 0.96, 0.85), UIKit.heading_font())
		else:
			_engraved(r.position + Vector2(0, -6.0), "STRAIN", 12)
			var weak := "slings" if _d["weak"] == "sling" else "cable"
			if _strain > 0.03:
				_engraved(r.position + Vector2(r.size.x, -6.0), weak, 11, AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	# frame and the dark tube inside it
	draw_rect(r.grow(2.5), BRASS_DARK)
	draw_rect(r.grow(1.5), BRASS)
	draw_rect(r, RECESS)
	var inner := r.grow(-2.0)
	var fill := clampf(_strain, 0.0, 1.0)
	if fill > 0.004:
		# amber below the mark, red past it, drawn a slice at a time
		var slices := 36
		for i in slices:
			var u0 := float(i) / slices
			if u0 >= fill:
				break
			var u1 := minf(float(i + 1) / slices, fill)
			var hue := GREEN.lerp(AMBER, smoothstep(0.05, 0.35, u0)).lerp(RED, smoothstep(warn - 0.15, warn + 0.05, u0))
			hue = hue.lerp(Color(1.0, 0.8, 0.6), flash * 0.5)
			draw_rect(Rect2(inner.position.x + inner.size.x * u0, inner.position.y, inner.size.x * (u1 - u0) + 0.5, inner.size.y), hue)
		# the bright leading edge
		draw_rect(Rect2(inner.position.x + inner.size.x * fill - 1.5, inner.position.y, 1.5, inner.size.y), Color(1, 1, 0.9, 0.8))
	# glass shine, then the graduations over the top
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.35)), Color(1, 1, 1, 0.12))
	for i in range(1, 10):
		var x := inner.position.x + inner.size.x * i / 10.0
		var long := i == 5
		draw_line(Vector2(x, r.position.y), Vector2(x, r.position.y + (r.size.y * (0.55 if long else 0.32))), Color(0, 0, 0, 0.55), 1.0)
	# where it starts shouting
	var wx := inner.position.x + inner.size.x * warn
	draw_line(Vector2(wx, r.position.y - 2.0), Vector2(wx, r.end.y + 2.0), Color(1.0, 0.3, 0.2), 1.5)
	draw_colored_polygon(PackedVector2Array([Vector2(wx, r.end.y + 1.0), Vector2(wx - 4.0, r.end.y + 7.0), Vector2(wx + 4.0, r.end.y + 7.0)]), RED)


## A hook for every sling the crew owns: bright when it's on the load and
## warming with it, dull when it's spare, an empty outline where one more is
## wanted, and cracked through when it's been lost.
func _slings(r: Rect2, k: float) -> void:
	var owned: int = _d["slings"]
	var rigged: int = _d["rigged"]
	var needed: int = _d["needed"] if _d["attached"] else 0
	var heats: PackedFloat32Array = _d["leg_heats"]
	var count := maxi(owned, needed) + _lost
	if k >= 1.0:
		_engraved(r.position + Vector2(0, -4.0), "SLINGS", 12)
		if _d["attached"]:
			_engraved(r.position + Vector2(r.size.x, -4.0), "%d on, wants %d" % [rigged, maxi(needed, 1)], 11,
				AMBER if needed > rigged else Color(0.75, 0.9, 0.7), HORIZONTAL_ALIGNMENT_RIGHT)
	var pitch := minf(30.0 * k, r.size.x / maxf(count, 1.0))
	var y := r.position.y + r.size.y * 0.5 + (4.0 if k >= 1.0 else 0.0)
	for i in count:
		var c := Vector2(r.position.x + pitch * (i + 0.5), y)
		var s := minf(k, pitch / 30.0)
		if i < rigged:
			var heat := heats[i] if i < heats.size() else float(_d["sling_heat"])
			var hot := BRASS_LIGHT.lerp(AMBER, smoothstep(0.1, 0.4, heat)).lerp(Color(1.0, 0.25, 0.12), smoothstep(0.4, 0.7, heat)).lerp(Color(1.0, 0.95, 0.8), smoothstep(0.8, 1.0, heat))
			if heat > 0.45:
				var beat := 0.5 + 0.5 * sin(_t * (6.0 + heat * 10.0) + i)
				draw_circle(c, 15.0 * s, Color(1.0, 0.3, 0.1, 0.16 + 0.2 * beat * heat))
			_hook_icon(c, s, hot, true)
		elif i < owned:
			_hook_icon(c, s, STEEL.darkened(0.35), true)
		elif i < maxi(owned, needed):
			# one the lift wants and the crew hasn't got
			_hook_icon(c, s, Color(AMBER, 0.45 + 0.4 * sin(_t * 5.0)), false)
		else:
			_hook_icon(c, s, Color(0.32, 0.3, 0.28), true)
			var crack := PackedVector2Array([c + Vector2(-9, -13) * s, c + Vector2(-2, -4) * s, c + Vector2(-6, 1) * s, c + Vector2(3, 6) * s, c + Vector2(0, 14) * s])
			draw_polyline(crack, RECESS, 4.0 * s, true)
			draw_polyline(crack, RED, 1.8 * s, true)


func _hook_icon(c: Vector2, s: float, color: Color, solid: bool) -> void:
	var w := (4.2 if solid else 1.6) * s
	var dark := Color(0, 0, 0, 0.55 * color.a)
	# eye, shank, and the hook curling round under it
	for pass_i in 2:
		var o := Vector2(1.0, 1.5) * s if pass_i == 0 else Vector2.ZERO
		var col := dark if pass_i == 0 else color
		if pass_i == 0 and not solid:
			continue
		draw_arc(c + o + Vector2(2.5, -11.5) * s, 3.4 * s, 0.0, TAU, 14, col, w * 0.65, true)
		draw_line(c + o + Vector2(2.5, -8.0) * s, c + o + Vector2(2.5, 1.5) * s, col, w, true)
		draw_arc(c + o + Vector2(-3.4, 3.2) * s, 6.2 * s, deg_to_rad(-18.0), deg_to_rad(215.0), 18, col, w, true)
		# the point of it, drawn out fine
		var tip := c + o + Vector2(-3.4, 3.2) * s + Vector2(cos(deg_to_rad(215.0)), sin(deg_to_rad(215.0))) * 6.2 * s
		draw_line(tip, tip + Vector2(1.2, -3.6) * s, col, w * 0.55, true)


func _lamp_row(at: Vector2, width: float) -> void:
	var lamps := [["stall", "STALL", RED], ["reach", "TOO FAR", AMBER], ["slings", "SLINGS", AMBER],
		["list", "LIST", RED if absf(_d["list_deg"]) >= float(_d["list_warn"]) else AMBER]]
	var pitch := width / lamps.size()
	for i in lamps.size():
		var c := at + Vector2(pitch * (i + 0.5), 0)
		var lit: float = _lamps.get(lamps[i][0], 0.0)
		# a lit lamp winks, all of them together
		var wink := 0.55 + 0.45 * (1.0 if fmod(_t * (4.0 if _about > 0.5 else 2.0), 1.0) < 0.5 else 0.0)
		_jewel(c, 8.0, lamps[i][2], lit * wink)
		_engraved(c + Vector2(0, 22.0), lamps[i][1], 10, Color(0.92, 0.85, 0.7, 0.55 + 0.45 * lit), HORIZONTAL_ALIGNMENT_CENTER)


func _jewel(c: Vector2, r: float, color: Color, lit: float) -> void:
	if lit > 0.02:
		for k in 3:
			draw_circle(c, r + 3.0 + k * 3.5, Color(color, lit * (0.22 - k * 0.06)))
	draw_circle(c + Vector2(0, 1.0), r + 2.5, Color(0, 0, 0, 0.5))
	draw_circle(c, r + 2.0, BRASS_DARK)
	draw_circle(c, r + 1.0, BRASS)
	draw_circle(c, r, color.darkened(0.72).lerp(color.lightened(0.15), lit))
	draw_circle(c + Vector2(-0.3, -0.3) * r, r * 0.38, Color(1, 1, 1, 0.18 + 0.5 * lit))


## Little windows with the boom, the rope and how well it's slung.
func _windows(r: Rect2) -> void:
	var items := [["BOOM", "%.1f m" % float(_d["boom"])], ["ROPE", "%.1f m" % float(_d["rope"])]]
	var balance: float = _d["balance"]
	if balance >= 0.0:
		items.append(["BALANCE", "%d%%" % int(balance * 100.0)])
	else:
		items.append(["SAFE", "%.1f t" % (float(_d["rated_kg"]) / 1000.0)])
	var w := (r.size.x - 6.0 * (items.size() - 1)) / items.size()
	for i in items.size():
		var cell := Rect2(r.position.x + (w + 6.0) * i, r.position.y, w, r.size.y)
		draw_rect(cell, BRASS_DARK)
		draw_rect(cell.grow(-1.0), RECESS)
		draw_rect(Rect2(cell.position + Vector2(1, 1), Vector2(cell.size.x - 2.0, 2.0)), Color(0, 0, 0, 0.5))
		var bad: bool = i == 2 and balance >= 0.0 and balance < 0.5
		_text(cell.position + Vector2(cell.size.x * 0.5, 10.0), items[i][0], 9, Color(0.92, 0.85, 0.7, 0.65), UIKit.body_font())
		_text(cell.position + Vector2(cell.size.x * 0.5, 24.0), items[i][1], 13, AMBER if bad else Color(0.98, 0.93, 0.78), UIKit.heading_font())


## The load chart: what she'll lift at each reach, and where the boom and
## the load are on it.
func _chart(r: Rect2) -> void:
	_engraved(r.position + Vector2(0, -6.0), "LOAD CHART", 11)
	draw_rect(r.grow(2.0), BRASS_DARK)
	draw_texture_rect_region(UIArt.parchment(320, 320), r, Rect2(40, 40, r.size.x * 1.5, r.size.y * 1.5))
	var plot := Rect2(r.position + Vector2(14, 6), r.size - Vector2(20, 20))
	var r0: float = _d["boom_min"]
	var r1: float = maxf(_d["boom_max"], r0 + 1.0)
	var cap: float = maxf(_d["cap_kg"], 1.0)
	var full: float = _d["full_radius"]
	var top := cap * 1.25
	var to_xy := func(reach: float, kg: float) -> Vector2:
		return Vector2(plot.position.x + plot.size.x * clampf((reach - r0) / (r1 - r0), 0.0, 1.0),
			plot.end.y - plot.size.y * clampf(kg / top, 0.0, 1.0))
	# safe ground under the curve, trouble above it
	var curve := PackedVector2Array()
	var steps := 24
	for i in steps + 1:
		var reach := lerpf(r0, r1, float(i) / steps)
		curve.append(to_xy.call(reach, cap * minf(1.0, full / maxf(reach, 0.1))))
	var safe := curve.duplicate()
	safe.append(Vector2(plot.end.x, plot.end.y))
	safe.append(Vector2(plot.position.x, plot.end.y))
	draw_colored_polygon(safe, Color(GREEN, 0.3))
	var over := PackedVector2Array([plot.position, Vector2(plot.end.x, plot.position.y)])
	for i in range(steps, -1, -1):
		over.append(curve[i])
	draw_colored_polygon(over, Color(RED, 0.16 + 0.2 * float(_lamps.get("reach", 0.0))))
	draw_polyline(curve, UIKit.INK, 1.8, true)
	# axes, with a tick every couple of metres
	draw_line(Vector2(plot.position.x, plot.position.y), Vector2(plot.position.x, plot.end.y), UIKit.INK, 1.2)
	draw_line(Vector2(plot.position.x, plot.end.y), Vector2(plot.end.x, plot.end.y), UIKit.INK, 1.2)
	var m := ceilf(r0 / 2.0) * 2.0
	while m <= r1 + 0.01:
		var x: float = (to_xy.call(m, 0.0) as Vector2).x
		draw_line(Vector2(x, plot.end.y), Vector2(x, plot.end.y + 3.0), UIKit.INK, 1.0)
		m += 2.0
	_text(Vector2(plot.position.x + 2.0, plot.end.y + 12.0), "%d" % int(r0), 9, UIKit.INK, UIKit.body_font(), HORIZONTAL_ALIGNMENT_LEFT)
	_text(Vector2(plot.end.x, plot.end.y + 12.0), "%d m" % int(r1), 9, UIKit.INK, UIKit.body_font(), HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(plot.position.x - 2.0, plot.position.y + 8.0), "t", 9, UIKit.INK, UIKit.body_font(), HORIZONTAL_ALIGNMENT_RIGHT)
	# the boom's reach as a plumb line, the load as a bob on it
	var here: Vector2 = to_xy.call(_boom, maxf(_kg, 0.0))
	var bad := float(_lamps.get("reach", 0.0))
	var ink := UIKit.INK.lerp(RED, bad)
	draw_dashed_line(Vector2(here.x, plot.position.y), Vector2(here.x, plot.end.y), Color(ink, 0.7), 1.0, 3.0)
	draw_circle(here, 4.5 + bad * (1.0 + sin(_t * 10.0)), Color(ink, 0.35))
	draw_circle(here, 3.0, ink)
	draw_circle(here, 1.2, FACE)
	if bad > 0.5:
		var stamp := Rect2(plot.position + Vector2(plot.size.x * 0.5 - 40.0, 1.0), Vector2(80.0, 15.0))
		draw_rect(stamp, Color(RED, 0.9))
		_text(stamp.get_center() + Vector2(0, 4.5), "TOO FAR OUT", 10, FACE, UIKit.heading_font())


## The list of the barge: a ball in a curved glass, like the one on the
## wheelhouse bulkhead.
func _level(r: Rect2) -> void:
	var list: float = _list
	var caution: float = _d["list_caution"]
	var warn: float = _d["list_warn"]
	var state := RED if absf(list) >= warn else (AMBER if absf(list) >= caution else Color(0.75, 0.9, 0.7))
	_engraved(r.position + Vector2(0, -2.0), "LIST", 11)
	_engraved(r.position + Vector2(r.size.x, -2.0), "%.1f°" % absf(list), 12, state, HORIZONTAL_ALIGNMENT_RIGHT)
	# the tube sags in the middle: its centre's well above it
	var radius := 120.0
	var c := Vector2(r.get_center().x, r.position.y + 44.0 - radius)
	var half := deg_to_rad(29.0)
	var per_deg := half / 7.0   # seven degrees of list is hard over
	var down := PI * 0.5
	draw_arc(c, radius, down - half - 0.03, down + half + 0.03, 32, BRASS_DARK, 17.0, true)
	draw_arc(c, radius, down - half - 0.02, down + half + 0.02, 32, BRASS, 15.0, true)
	draw_arc(c, radius, down - half, down + half, 32, Color(0.16, 0.22, 0.16), 11.0, true)
	# amber and red ends
	for sgn: float in [-1.0, 1.0]:
		draw_arc(c, radius, down + sgn * caution * per_deg, down + sgn * warn * per_deg, 6, Color(AMBER, 0.75), 11.0, true)
		draw_arc(c, radius, down + sgn * warn * per_deg, down + sgn * half, 6, Color(RED, 0.8), 11.0, true)
	draw_arc(c, radius - 3.0, down - half, down + half, 32, Color(1, 1, 1, 0.1), 2.0, true)
	for deg in range(-6, 7, 2):
		var a := down + deg * per_deg
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * (radius + 5.5), c + dir * (radius + (1.0 if deg != 0 else -5.5)), Color(1, 1, 1, 0.55), 1.0, true)
	# the ball runs to the low side
	var a_ball := down + clampf(list * per_deg, -half + 0.04, half - 0.04)
	var ball := c + Vector2(cos(a_ball), sin(a_ball)) * radius
	draw_circle(ball + Vector2(0.5, 1.0), 5.2, Color(0, 0, 0, 0.5))
	draw_circle(ball, 4.8, state.lerp(FACE, 0.35))
	draw_circle(ball + Vector2(-1.4, -1.4), 1.6, Color(1, 1, 1, 0.8))
	_engraved(Vector2(r.position.x, r.end.y), "PORT", 9, Color(0.92, 0.85, 0.7, 0.5))
	_engraved(Vector2(r.end.x, r.end.y), "STBD", 9, Color(0.92, 0.85, 0.7, 0.5), HORIZONTAL_ALIGNMENT_RIGHT)


## What's wrong and what to do, on a sheet of paper pinned over the board.
func _draw_note(board_at: Vector2) -> void:
	var body := UIKit.body_font()
	var size_px := 14
	var inner := NOTE_W - 36.0
	var text_h := body.get_multiline_string_size(_note_body, HORIZONTAL_ALIGNMENT_LEFT, inner, size_px).y
	var h := 34.0 + text_h + 12.0
	var ease_in := 1.0 - pow(1.0 - _note, 3.0)
	var at := board_at + Vector2(BOARD.x - NOTE_W - 6.0, -h + 6.0 + (1.0 - ease_in) * 24.0) * DRAWN
	draw_set_transform(at, deg_to_rad(-0.8), Vector2.ONE * DRAWN)
	var r := Rect2(Vector2.ZERO, Vector2(NOTE_W, h))
	var fade := Color(1, 1, 1, ease_in)
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.3 * ease_in))
	_paper_box.modulate_color = fade
	draw_style_box(_paper_box, r)
	var urgent := _note_head == "EASE OFF!" or _note_head == "CABLE PARTED" or _note_head == "WINCH STALLED"
	var head_col := RED.darkened(0.15) if urgent else UIKit.INK
	if _note_head == "EASE OFF!":
		head_col = head_col.lerp(Color(1.0, 0.35, 0.2), 0.5 + 0.5 * sin(_t * 14.0))
	draw_string(UIKit.heading_font(), Vector2(18, 26), _note_head, HORIZONTAL_ALIGNMENT_LEFT, inner, 18, Color(head_col, ease_in))
	draw_line(Vector2(18, 31), Vector2(NOTE_W - 18.0, 31), Color(UIKit.INK, 0.35 * ease_in), 1.0)
	draw_multiline_string(body, Vector2(18, 34.0 + size_px), _note_body, HORIZONTAL_ALIGNMENT_LEFT, inner, size_px, -1, Color(UIKit.INK, ease_in))
	# the pin
	draw_circle(Vector2(NOTE_W * 0.5 + 1.0, 9.0), 5.0, Color(0, 0, 0, 0.35 * ease_in))
	draw_circle(Vector2(NOTE_W * 0.5, 8.0), 4.5, Color(BRASS_DARK, ease_in))
	draw_circle(Vector2(NOTE_W * 0.5, 8.0), 3.5, Color(BRASS, ease_in))
	draw_circle(Vector2(NOTE_W * 0.5 - 1.0, 7.0), 1.3, Color(BRASS_LIGHT, ease_in))


## For the hands on deck: the dial, the strain and the slings, pocket sized.
func _draw_pocket() -> void:
	_board(Rect2(Vector2.ZERO, POCKET))
	_dial(Vector2(50, 48), 38.0, false)
	var numerals := UIKit.heading_font()
	_engraved(Vector2(100, 24), "CRANE", 10)
	var over := _kg > _work
	_text(Vector2(250, 26), "%.1f / %.1f t" % [maxf(_kg, 0.0) / 1000.0, _work / 1000.0], 15,
		Color(1.0, 0.6, 0.45) if over else Color(0.98, 0.93, 0.78), numerals, HORIZONTAL_ALIGNMENT_RIGHT, true)
	_strain_meter(Rect2(102, 36, 146, 13), false)
	if _about > 0.5:
		var flash := 0.5 + 0.5 * sin(_t * 14.0)
		_text(Vector2(175, 80), "ABOUT TO GO", 14, Color(1.0, 0.45, 0.3).lerp(Color(1.0, 0.9, 0.7), flash), numerals, HORIZONTAL_ALIGNMENT_CENTER, true)
	else:
		_slings(Rect2(100, 58, 150, 30), 0.62)


# ------------------------------------------------------------------- text

func _text(at: Vector2, text: String, size_px: int, color: Color, font: Font, align := HORIZONTAL_ALIGNMENT_CENTER, shadow := false) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var x := at.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	if shadow:
		draw_string(font, Vector2(x + 1.0, at.y + 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0, 0, 0, 0.7 * color.a))
	draw_string(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


## Lettering cut into the board: pale, with a dark edge under it.
func _engraved(at: Vector2, text: String, size_px: int, color := Color(0.92, 0.85, 0.7, 0.85), align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_text(at, text, size_px, color, UIKit.heading_font(), align, true)
