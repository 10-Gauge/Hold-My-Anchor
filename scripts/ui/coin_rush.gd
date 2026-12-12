extends Control
## Payday: a fistful of spinning gold coins bursts out of wherever the money
## came from, arcs across the screen trailing sparkles and slams into the
## money counter one after another. Each coin carries its share of the pay,
## so the counter climbs as they land rather than all at once.
##
## launch(amount, from, to) starts a burst. in_flight() is how much money is
## still in the air, so the counter can hold that back until it arrives.
## The landed signal fires per coin, for the counter's punch and the clink.

signal landed(index: int, count: int, last: bool, amount: int)

const GOLD := Color(1.0, 0.77, 0.16)
const GOLD_LIGHT := Color(1.0, 0.93, 0.55)
const GOLD_DARK := Color(0.78, 0.48, 0.05)
const EDGE := Color(0.55, 0.32, 0.03)
const INK := Color(0.22, 0.1, 0.01, 0.9)
const GLOW := Color(1.0, 0.72, 0.2)

const BURST_T := 0.26  # how long the coins fly outward before heading home
const HOME_T := 0.5  # how long the trip to the counter takes
const MAX_SPREAD := 0.7  # the last coin leaves this long after the first
const GRAVITY := 1500.0
const TRAIL := 6

var _coins: Array = []  # of Dictionary
var _sparks: Array = []  # [pos, vel, life, max life, size, colour]
var _rings: Array = []  # [pos, age, max age, radius, width]
var _glow: Control
var _glow_tex: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow_tex = GradientTexture2D.new()
	_glow_tex.width = 64
	_glow_tex.height = 64
	_glow_tex.fill = GradientTexture2D.FILL_RADIAL
	_glow_tex.fill_from = Vector2(0.5, 0.5)
	_glow_tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	_glow_tex.gradient = g
	# sparkles, trails and halos add light on top of the world
	var layer := _Glow.new()
	layer.rush = self
	_glow = layer
	_glow.show_behind_parent = true
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	add_child(_glow)
	set_process(false)


## How many coins a payment is worth throwing: a few for pocket change, a
## proper shower for a big sale.
static func coins_for(amount: int) -> int:
	return clampi(int(roundf(3.0 + 5.5 * log(maxf(amount, 1.0)) / log(10.0))), 3, 34)


func launch(amount: int, from: Vector2, to: Vector2) -> void:
	if amount <= 0:
		return
	var n := coins_for(amount)
	var mag := log(maxf(amount, 1.0)) / log(10.0)  # 0 for $1, 4 for $10k
	var radius := 12.5 + 2.2 * mag
	var speed := 420.0 + 110.0 * mag
	var spread := minf(MAX_SPREAD, 0.035 * n)
	var share := amount / n
	for i in n:
		var a: float = randf_range(-PI, 0.0) if i > 0 else -PI * 0.5
		var v := Vector2(cos(a), sin(a)) * speed * randf_range(0.55, 1.1)
		v.y -= speed * 0.35  # throw upward
		_coins.append({
			"p": from + Vector2(randf_range(-10, 10), randf_range(-8, 8)),
			"v": v,
			"age": 0.0,
			"leave": BURST_T + spread * (float(i) / maxf(n - 1, 1)) + randf_range(0.0, 0.05),
			"home": HOME_T * randf_range(0.9, 1.15),
			"from": Vector2.ZERO,
			"from_v": Vector2.ZERO,
			"to": to,
			"r": radius * randf_range(0.88, 1.12),
			"spin": randf() * TAU,
			"spin_v": randf_range(11.0, 17.0) * (1.0 if randf() < 0.5 else -1.0),
			"tilt": randf_range(-0.35, 0.35),
			"value": share + (amount - share * n if i == n - 1 else 0),
			"index": i,
			"count": n,
			"total": amount,
			"trail": [],
			"spark_t": 0.0,
		})
	# a flash where the money came from
	_rings.append([from, 0.0, 0.35, 30.0 + 14.0 * mag, 6.0])
	for _i in 8 + int(mag * 3.0):
		_spark(from, Vector2.from_angle(randf() * TAU) * randf_range(150, 420 + 60 * mag), 0.45, randf_range(5, 9))
	set_process(true)


## Pay still on its way to the counter.
func in_flight() -> int:
	var sum := 0
	for c in _coins:
		sum += int(c["value"])
	return sum


## Count everything still in the air as already arrived (the coins keep
## flying, they just don't hold the counter back any more).
func settle() -> void:
	for c in _coins:
		c["value"] = 0


func busy() -> bool:
	return not _coins.is_empty()


func _process(delta: float) -> void:
	var i := 0
	while i < _coins.size():
		var c: Dictionary = _coins[i]
		c["age"] += delta
		c["spin"] += c["spin_v"] * delta
		var age: float = c["age"]
		var leave: float = c["leave"]
		if age < leave:
			# thrown out of the source, slowing in the air and falling back
			var v: Vector2 = c["v"]
			v *= exp(-3.2 * delta)
			v.y += GRAVITY * 0.45 * delta
			c["v"] = v
			c["p"] += v * delta
			c["from"] = c["p"]
			c["from_v"] = v
		else:
			var t := clampf((age - leave) / float(c["home"]), 0.0, 1.0)
			var k := t * t * (1.6 - 0.6 * t)  # gathers speed toward the end
			var p0: Vector2 = c["from"]
			var p3: Vector2 = c["to"]
			var p1: Vector2 = p0 + (c["from_v"] as Vector2) * 0.22 + Vector2(0, -60)
			var p2: Vector2 = p3 + Vector2(220, 140)
			var u := 1.0 - k
			c["p"] = p0 * u * u * u + p1 * 3.0 * u * u * k + p2 * 3.0 * u * k * k + p3 * k * k * k
			c["spin_v"] = float(c["spin_v"]) * (1.0 + delta * 1.5)
			c["spark_t"] -= delta
			if c["spark_t"] <= 0.0:
				c["spark_t"] = randf_range(0.02, 0.05)
				_spark(c["p"] + Vector2(randf_range(-6, 6), randf_range(-6, 6)), Vector2(randf_range(-40, 40), randf_range(-20, 60)), randf_range(0.25, 0.45), randf_range(3, 6))
			if t >= 1.0:
				_land(c)
				_coins.remove_at(i)
				continue
		var trail: Array = c["trail"]
		trail.push_front(c["p"])
		if trail.size() > TRAIL:
			trail.pop_back()
		i += 1

	i = 0
	while i < _sparks.size():
		var s: Array = _sparks[i]
		s[2] -= delta
		if s[2] <= 0.0:
			_sparks.remove_at(i)
			continue
		var v: Vector2 = s[1]
		v *= exp(-4.0 * delta)
		v.y += 300.0 * delta
		s[1] = v
		s[0] = (s[0] as Vector2) + v * delta
		i += 1
	i = 0
	while i < _rings.size():
		var r: Array = _rings[i]
		r[1] += delta
		if r[1] >= r[2]:
			_rings.remove_at(i)
			continue
		i += 1

	queue_redraw()
	_glow.queue_redraw()
	if _coins.is_empty() and _sparks.is_empty() and _rings.is_empty():
		set_process(false)


func _land(c: Dictionary) -> void:
	var at: Vector2 = c["to"]
	var last: bool = int(c["index"]) == int(c["count"]) - 1
	_rings.append([at, 0.0, 0.3 if not last else 0.5, 26.0 if not last else 60.0, 4.0 if not last else 7.0])
	for _k in (4 if not last else 16):
		_spark(at, Vector2.from_angle(randf() * TAU) * randf_range(120, 300 if not last else 520), randf_range(0.3, 0.55), randf_range(4, 8))
	landed.emit(int(c["index"]), int(c["count"]), last, int(c["total"]))


func _spark(at: Vector2, vel: Vector2, life: float, px: float) -> void:
	if _sparks.size() > 400:
		return
	var col := GOLD_LIGHT if randf() < 0.6 else Color(1.0, 1.0, 0.9)
	_sparks.append([at, vel, life, life, px, col])


func _draw() -> void:
	# coins: the ones closest to home on top
	for c in _coins:
		draw_coin(self, c["p"], c["r"], c["spin"], c["tilt"])


## One gold coin seen spinning about its upright axis: a rim that shows as it
## turns edge-on, a raised border, an anchor struck in the middle and a glint
## that catches when the face swings round to the light.
static func draw_coin(ci: CanvasItem, at: Vector2, r: float, spin: float, tilt := 0.0) -> void:
	var s := cos(spin)
	var sx := maxf(absf(s), 0.12)
	var thick := r * 0.2 * sin(spin)
	var side := Vector2(cos(tilt), sin(tilt))
	var glint := pow(absf(s), 10.0)
	# rim, peeking out on the side it's turning away from
	ci.draw_set_transform(at + side * thick, tilt, Vector2(sx, 1.0))
	ci.draw_circle(Vector2.ZERO, r + 1.5, INK)
	ci.draw_circle(Vector2.ZERO, r, EDGE)
	ci.draw_set_transform(at + side * thick * 0.5, tilt, Vector2(sx, 1.0))
	ci.draw_circle(Vector2.ZERO, r, EDGE.lerp(GOLD_DARK, 0.5))
	# face
	ci.draw_set_transform(at, tilt, Vector2(sx, 1.0))
	ci.draw_circle(Vector2.ZERO, r + 1.5, INK)
	ci.draw_circle(Vector2.ZERO, r, GOLD_DARK)
	var face := GOLD.lerp(GOLD_LIGHT, 0.15 + 0.45 * glint)
	ci.draw_circle(Vector2(-r * 0.04, -r * 0.04), r * 0.86, face)
	ci.draw_arc(Vector2.ZERO, r * 0.7, 0.0, TAU, 24, GOLD_DARK.lerp(face, 0.25), maxf(1.2, r * 0.09), true)
	_anchor(ci, Vector2(0, r * 0.03), r * 0.5, GOLD_DARK)
	# light catching the upper-left of the border
	ci.draw_arc(Vector2.ZERO, r * 0.86, PI * 1.08, PI * 1.42, 10, Color(1, 1, 0.9, 0.55 + 0.4 * glint), maxf(1.5, r * 0.14), true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if glint > 0.25:
		_star(ci, at + Vector2(-r * 0.38 * sx, -r * 0.42), r * 0.75 * glint, Color(1, 1, 0.95, glint))


static func _anchor(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var u := s / 10.0
	var w := maxf(1.2, 1.5 * u)
	ci.draw_line(c + Vector2(0, -6) * u, c + Vector2(0, 8) * u, col, w * 1.2, true)
	ci.draw_arc(c + Vector2(0, -8) * u, 2.2 * u, 0.0, TAU, 10, col, w * 0.8, true)
	ci.draw_line(c + Vector2(-4.5, -3) * u, c + Vector2(4.5, -3) * u, col, w, true)
	ci.draw_arc(c + Vector2(0, 1.5) * u, 7.0 * u, 0.2, PI - 0.2, 14, col, w * 1.1, true)


## A four-point twinkle.
static func _star(ci: CanvasItem, at: Vector2, s: float, col: Color) -> void:
	var t := s * 0.18
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s), at + Vector2(t, 0), at + Vector2(0, s), at + Vector2(-t, 0)]), col)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-s, 0), at + Vector2(0, t), at + Vector2(s, 0), at + Vector2(0, -t)]), col)


func _draw_glow(ci: CanvasItem) -> void:
	for c in _coins:
		var r: float = c["r"]
		var trail: Array = c["trail"]
		for k in range(1, trail.size()):
			var f := 1.0 - float(k) / trail.size()
			ci.draw_line(trail[k - 1], trail[k], Color(GLOW, 0.4 * f), r * 0.7 * f + 1.0, true)
		ci.draw_texture_rect(_glow_tex, Rect2(c["p"] - Vector2(r, r) * 2.2, Vector2(r, r) * 4.4), false, Color(GLOW, 0.55))
	for s in _sparks:
		var f: float = s[2] / s[3]
		var col: Color = s[5]
		col.a = f
		_star(ci, s[0], s[4] * (0.4 + 0.6 * f), col)
	for r in _rings:
		var f: float = r[1] / r[2]
		var rad: float = r[3] * (0.3 + 0.7 * (1.0 - pow(1.0 - f, 3.0)))
		ci.draw_texture_rect(_glow_tex, Rect2(r[0] - Vector2(rad, rad) * 1.3, Vector2(rad, rad) * 2.6), false, Color(GLOW, 0.6 * (1.0 - f)))
		ci.draw_arc(r[0], rad, 0.0, TAU, 32, Color(GOLD_LIGHT, 1.0 - f), r[4] * (1.0 - f) + 0.5, true)


class _Glow:
	extends Control
	var rush

	func _draw() -> void:
		rush._draw_glow(self)

