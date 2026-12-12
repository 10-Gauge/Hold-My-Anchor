extends RefCounted
## A length of rope, wire or chain as a string of points kept a fixed distance
## apart (Verlet steps, then the distances are put right a few times over).
## Both ends are held. In between it hangs, sags, drapes over the load and
## piles up on the ground. Pulled tight it is just a straight line and costs
## next to nothing.
##
## Point 0 is the `a` end. A hoist rope pays out and reels in at the `b` end:
## every span is `seg` long except the last one, `tail`, which grows and
## shrinks and has points fed in or taken out as it does.

const RopeEnv := preload("res://scripts/rope_env.gd")

const JUMP_SQ := 2.25    # an end moving further than this in one go is a teleport
const COIL_TURN := 4.0   # radians per metre: slack lays down in loops about half a metre across
const SLEEP_AFTER := 24  # steps of lying still before it stops being worked out

var env: RopeEnv
var pos := PackedVector3Array()
var prev := PackedVector3Array()
var count := 0
var seg := 0.3
var tail := 0.3
var radius := 0.03
var gravity := 9.8
var damping := 0.985
## how much of a slide along the ground is lost each step
var friction := 0.7
var iterations := 5
## how far it can fold back on itself: 0 folds flat, 1 can't bend at all
var bend := 0.75
## sideways shove on rope about to touch down, so it lays in loops instead of a heap
var coil := 0.0
## how far it rides up over itself where it's piled, in rope radii
var stack := 0.5
## something solid lying between two spots for it to pile up beside, not
## through: the hook block on its side. No radius, no lump.
var lump_a := Vector3.ZERO
var lump_b := Vector3.ZERO
var lump_r := 0.0
var taut := true
## set to have it laid out afresh on the next step
var fresh := true

var _floor := PackedFloat32Array()
var _last_dt := 1.0 / 60.0
var _pin_a := Vector3.ZERO
var _pin_b := Vector3.ZERO
var _pin_len := 0.0
var _still := 0
var _lined := false


func setup(points: int) -> void:
	pos.resize(points)
	prev.resize(points)
	_floor.resize(points)
	_floor.fill(-INF)
	count = 0
	fresh = true


## Lying still: nothing has moved since the last step, or will on the next.
func asleep() -> bool:
	return not taut and _still > SLEEP_AFTER


func length() -> float:
	return seg * (count - 2) + tail if count >= 2 else 0.0


## A rope of a set number of points: the spans stretch to suit the length.
func set_span(points: int, total: float) -> void:
	points = clampi(points, 2, pos.size())
	if points != count:
		count = points
		fresh = true
	seg = total / (points - 1)
	tail = seg


## A rope off a winch: points are fed in or taken out at the `b` end.
func pay_out(total: float) -> void:
	if count < 2:
		count = clampi(int(total / seg) + 1, 2, pos.size())
		tail = total - seg * (count - 2)
		fresh = true
		return
	tail = total - seg * (count - 2)
	while tail > seg * 1.5 and count < pos.size():
		var tip := pos[count - 1]
		var d := pos[count - 2] - tip
		var dir := d.normalized() if d.length_squared() > 0.000001 else Vector3.DOWN
		var at := tip + dir * (tail - seg)
		pos[count] = tip
		prev[count] = tip
		_floor[count] = -INF
		pos[count - 1] = at
		prev[count - 1] = at
		_floor[count - 1] = -INF
		count += 1
		tail -= seg
	while tail < seg * 0.5 and count > 2:
		pos[count - 2] = pos[count - 1]
		prev[count - 2] = prev[count - 1]
		count -= 1
		tail += seg


## Hangs it between the ends in a rough sag, at rest.
func _lay_out(a: Vector3, b: Vector3, total: float) -> void:
	var span := a.distance_to(b)
	var sag := 0.0
	if span < total:
		sag = sqrt(total * total - span * span) * 0.5
	var stray := minf(sag, 1.0) * 0.15
	var last := count - 1
	for i in count:
		var t := 1.0
		if i < last and total > 0.0001:
			t = minf(i * seg / total, 1.0)
		var p := a.lerp(b, t)
		if i > 0 and i < last:
			p.y -= sag * 4.0 * t * (1.0 - t)
			# a little off to the side, so slack dropped straight down has somewhere to go
			p.x += cos(i * 1.3) * stray
			p.z += sin(i * 1.3) * stray
		pos[i] = p
		prev[i] = p
		_floor[i] = -INF


func step(a: Vector3, b: Vector3, dt: float) -> void:
	if count < 2:
		return
	var last := count - 1
	var total := length()
	var settle := false
	if fresh or pos[0].distance_squared_to(a) > JUMP_SQ or pos[last].distance_squared_to(b) > JUMP_SQ:
		_lay_out(a, b, total)
		fresh = false
		settle = true
	var moved := settle or a.distance_squared_to(_pin_a) > 0.000001 \
		or b.distance_squared_to(_pin_b) > 0.000001 or absf(total - _pin_len) > 0.0001
	_pin_a = a
	_pin_b = b
	_pin_len = total
	pos[0] = a
	prev[0] = a
	pos[last] = b
	prev[last] = b

	taut = a.distance_to(b) >= total - 0.002 or last < 2
	if taut:
		if moved or not _lined:
			for i in range(1, last):
				var on_line := a.lerp(b, i * seg / total)
				pos[i] = on_line
				prev[i] = on_line
				_floor[i] = -INF
			_lined = true
		_still = 0
		_last_dt = dt
		return
	_lined = false
	if moved:
		_still = 0
	elif _still >= SLEEP_AFTER:
		# asleep, bar a look every so often in case the ground's been dug from under it
		_still += 1
		if _still > SLEEP_AFTER + 90:
			_still = 0
		return

	if not settle:
		var keep := damping * dt / _last_dt
		var fall := gravity * dt * dt
		var shove := coil * dt * dt
		var skim := radius * 3.0
		for i in range(1, last):
			var p := pos[i]
			var q := p + (p - prev[i]) * keep
			q.y -= fall
			if shove > 0.0:
				var up := p.y - _floor[i]
				if up > skim and up < 0.6:
					var turn := i * seg * COIL_TURN
					q.x += cos(turn) * shove
					q.z += sin(turn) * shove
			prev[i] = p
			pos[i] = q
	_last_dt = dt

	var fold := 2.0 * seg * bend
	for it in iterations:
		for i in last:
			var rest := seg if i < last - 1 else tail
			var p := pos[i]
			var q := pos[i + 1]
			var d := q - p
			var dist := d.length()
			if dist < 0.00001:
				continue
			var c := d * ((dist - rest) / dist)
			if i == 0:
				pos[1] = q - c
			elif i + 1 == last:
				pos[i] = p + c
			else:
				pos[i] = p + c * 0.5
				pos[i + 1] = q - c * 0.5
		if fold > 0.0 and it % 2 == 0:
			for i in last - 1:
				var p := pos[i]
				var q := pos[i + 2]
				var d := q - p
				var dist := d.length()
				if dist >= fold or dist < 0.00001:
					continue
				var c := d * ((dist - fold) / dist)
				if i == 0:
					if last > 2:
						pos[2] = q - c
				elif i + 2 == last:
					pos[i] = p + c
				else:
					pos[i] = p + c * 0.5
					pos[i + 2] = q - c * 0.5
		if it >= iterations - 2:
			_collide(last, it == iterations - 1)

	# no point can be further from either end than the rope between them is
	# long, however little the passes above got done
	var most := 0.0
	for i in range(1, last):
		var p := pos[i]
		var reach := i * seg
		var d := p - a
		var far := d.length_squared()
		if far > reach * reach:
			p = a + d * (reach / sqrt(far))
		reach = total - reach
		d = p - b
		far = d.length_squared()
		if far > reach * reach:
			p = b + d * (reach / sqrt(far))
		pos[i] = p
		if settle:
			prev[i] = p
		else:
			most = maxf(most, p.distance_squared_to(prev[i]))
	_still = _still + 1 if most < 0.000001 else 0


## Keeps it out of the ground and the load. With `rub`, whatever is touching
## loses most of its slide, so slack stays where it's put.
func _collide(last: int, rub: bool) -> void:
	var top := env.ceiling
	var boxed := env.box_on
	var slip := 1.0 - friction
	var lumped := lump_r > 0.0
	var lump := lump_b - lump_a
	var lump_sq := maxf(lump.length_squared(), 0.0001)
	var lump_top := maxf(lump_a.y, lump_b.y) + lump_r
	for i in range(1, last):
		var p := pos[i]
		if p.y > top:
			_floor[i] = -INF
			continue
		var touching := false
		if boxed:
			p = env.push_out(p, radius)
			touching = env.hit
		p = env.push_hull(p, radius)
		touching = touching or env.hit
		if lumped and i > 1 and p.y < lump_top:
			# out sideways, the nearest way round
			var on := lump_a + lump * clampf((p - lump_a).dot(lump) / lump_sq, 0.0, 1.0)
			var ox := p.x - on.x
			var oz := p.z - on.z
			var far := ox * ox + oz * oz
			if far < lump_r * lump_r and far > 0.000001:
				far = lump_r / sqrt(far)
				p.x = on.x + ox * far
				p.z = on.z + oz * far
		# rides a little higher here and there, so loops lie over one another
		var fy := env.floor_y(p) + radius * (1.0 + stack * (0.5 + 0.5 * sin(i * seg * 2.1)))
		_floor[i] = fy
		if p.y < fy:
			p.y = fy
			touching = true
		if touching and rub:
			var q := prev[i]
			var sx := p.x - q.x
			var sz := p.z - q.z
			if sx * sx + sz * sz < 0.000016:
				p.x = q.x
				p.z = q.z
			else:
				p.x = q.x + sx * slip
				p.z = q.z + sz * slip
			prev[i] = Vector3(q.x, p.y, q.z)
		pos[i] = p
