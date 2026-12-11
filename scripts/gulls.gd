extends Node3D
## Pesky seagulls at low tide. A flock circles over the flats, and every so
## often one picks a sailor out on the mud and dives at their head. It can only
## bend its dive so far, so running sideways usually makes it miss. Nobody gets
## bothered on the barge. A rusty shotgun from the salvage clears them out for
## the rest of the tide.
##
## The host simulates; everyone else follows state() through the snapshot.

const DAMAGE := 20
const PECK_RADIUS := 1.0
const DIVE_SPEED := 9.5
const TURN_RATE := 1.5  # radians per second a diver can bend its path
const HIT_RADIUS := 0.8  # generous; it's a scattergun
const MAX_RANGE := 45.0
const MODEL_SCALE := 2.2

enum Mode { CIRCLE, DIVE, RETREAT, FALLING, GONE }

var world: Node
var _gulls: Array = []  # Dictionaries, see _new_gull()
var _attack_cd := 40.0
var _poop_cd := 25.0
var _drops: Array = []  # [node, pos, vel, target id]
const POOP_GRAVITY := 12.0
var _t := 0.0


## Host: a fresh flock for this tide.
func spawn(count: int) -> void:
	clear()
	for i in count:
		_gulls.append(_new_gull(i))
	_attack_cd = randf_range(40.0, 70.0)


## Everyone: get rid of the flock (end of tide).
func clear() -> void:
	for g in _gulls:
		(g["node"] as Node3D).queue_free()
	_gulls.clear()
	for d in _drops:
		(d[0] as Node3D).queue_free()
	_drops.clear()


func alive_count() -> int:
	var n := 0
	for g in _gulls:
		if g["mode"] <= Mode.RETREAT:
			n += 1
	return n


func total() -> int:
	return _gulls.size()


func _new_gull(i: int) -> Dictionary:
	var node := Node3D.new()
	var model := Props.gull()
	model.name = "Model"
	model.scale = Vector3.ONE * MODEL_SCALE
	node.add_child(model)
	# googly eyes and a cross little brow, so you know it means it
	for sx in [-1, 1]:
		var eye := Build.sphere_mesh(0.035, Color(0.98, 0.97, 0.93), 8)
		eye.position = Vector3(sx * 0.055, 0.06, -0.17)
		model.add_child(eye)
		var pupil := Build.sphere_mesh(0.018, Color(0.05, 0.05, 0.05), 6)
		pupil.position = Vector3(sx * 0.075, 0.06, -0.19)
		model.add_child(pupil)
		var brow := Build.box_mesh(Vector3(0.05, 0.012, 0.015), Color(0.2, 0.2, 0.2))
		brow.position = Vector3(sx * 0.05, 0.1, -0.18)
		brow.rotation.z = sx * 0.5
		model.add_child(brow)
	add_child(node)
	var center := Vector3(randf_range(-12.0, 12.0), 0.0, randf_range(-28.0, -8.0))
	var radius := randf_range(10.0, 22.0)
	var angle := randf() * TAU
	var pos := center + Vector3(cos(angle) * radius, randf_range(9.0, 12.0), sin(angle) * radius)
	node.position = pos
	return {
		"node": node, "pos": pos, "net_pos": pos, "vel": Vector3.ZERO, "mode": Mode.CIRCLE,
		"target": 0, "t": 0.0, "center": center, "radius": radius, "angle": angle,
		"speed": randf_range(4.0, 6.0) * (1.0 if i % 2 == 0 else -1.0), "phase": randf() * TAU,
	}


## Host. `targets` maps peer id -> player node for sailors a gull may dive
## at; `everyone` is every sailor, deck included, for the droppings.
func server_step(delta: float, targets: Dictionary, everyone: Dictionary = {}) -> void:
	_t += delta
	_step_drops(delta, everyone)
	for g in _gulls:
		match g["mode"]:
			Mode.CIRCLE:
				_circle(g, delta)
			Mode.DIVE:
				_dive(g, delta, targets)
			Mode.RETREAT:
				var v: Vector3 = g["vel"]
				v = v.lerp(Vector3(v.x, 0.0, v.z).normalized() * 5.0 + Vector3(0, 6.0, 0), 1.0 - exp(-2.0 * delta))
				g["vel"] = v
				g["pos"] += v * delta
				if g["pos"].y > 8.0:
					var flat: Vector3 = g["pos"] - g["center"]
					g["angle"] = atan2(flat.z, flat.x)
					g["mode"] = Mode.CIRCLE
			Mode.FALLING:
				g["vel"] += Vector3(0, -14.0, 0) * delta
				g["pos"] += g["vel"] * delta
				if g["pos"].y <= 0.15:
					g["pos"].y = 0.15
					g["vel"] = Vector3.ZERO
					g["t"] += delta
					if g["t"] > 4.0:
						g["mode"] = Mode.GONE
		g["net_pos"] = g["pos"]
	# droppings: a gull roughly overhead lets go, aimed at where you are now
	_poop_cd -= delta
	if _poop_cd <= 0.0 and not everyone.is_empty():
		_poop_cd = randf_range(25.0, 45.0) / sqrt(float(everyone.size()))
		_try_poop(everyone)
	# now and then, one of them picks on somebody out on the mud
	if targets.is_empty():
		return
	_attack_cd -= delta
	if _attack_cd > 0.0:
		return
	_attack_cd = randf_range(45.0, 80.0) / sqrt(float(targets.size()))
	var ids := targets.keys()
	var id: int = ids[randi() % ids.size()]
	var victim: Node3D = targets[id]
	var best: Dictionary = {}
	var best_d := INF
	for g in _gulls:
		if g["mode"] != Mode.CIRCLE:
			continue
		var d: float = (g["pos"] as Vector3).distance_to(victim.global_position)
		if d < best_d:
			best_d = d
			best = g
	if best.is_empty():
		return
	best["mode"] = Mode.DIVE
	best["target"] = id
	best["t"] = 0.0
	best["vel"] = ((victim.global_position + Vector3(0, 1.6, 0)) - best["pos"]).normalized() * DIVE_SPEED
	if world != null:
		world.gull_event("screech", best["pos"], 0)


func _try_poop(everyone: Dictionary) -> void:
	var ids := everyone.keys()
	var id: int = ids[randi() % ids.size()]
	var victim: Node3D = everyone[id]
	var aim := victim.global_position + Vector3(0, 1.8, 0)
	for g in _gulls:
		if g["mode"] != Mode.CIRCLE:
			continue
		var p: Vector3 = g["pos"]
		var flat := Vector2(p.x - aim.x, p.z - aim.z).length()
		if flat > 14.0 or p.y < aim.y + 3.0:
			continue
		# ballistic drop that would land on their head if they stand still
		var t := sqrt(2.0 * (p.y - aim.y) / POOP_GRAVITY) * 1.15
		var v := (aim - p) / t
		v.y = ((aim.y - p.y) + 0.5 * POOP_GRAVITY * t * t) / t
		_add_drop(p, v, id)
		if world != null:
			world.gull_event("poop", p, id)
		return


func _add_drop(pos: Vector3, vel: Vector3, target: int) -> void:
	var blob := Build.sphere_mesh(0.09, Color(0.97, 0.97, 0.92), 8)
	blob.scale = Vector3(1.0, 1.4, 1.0)
	var node := Node3D.new()
	node.add_child(blob)
	var dark := Build.sphere_mesh(0.04, Color(0.35, 0.33, 0.25), 6)
	dark.position = Vector3(0.03, 0.04, 0.03)
	node.add_child(dark)
	add_child(node)
	node.position = pos
	_drops.append([node, pos, vel, target])


func _step_drops(delta: float, everyone: Dictionary) -> void:
	for i in range(_drops.size() - 1, -1, -1):
		var d: Array = _drops[i]
		d[2] += Vector3(0, -POOP_GRAVITY, 0) * delta
		d[1] += d[2] * delta
		var pos: Vector3 = d[1]
		var hit_id := 0
		for id in everyone.keys():
			var p: Node3D = everyone[id]
			var head := p.global_position + Vector3(0, 1.7, 0)
			if Vector2(pos.x - head.x, pos.z - head.z).length() < 0.6 and absf(pos.y - head.y) < 0.55:
				hit_id = id
				break
		var floor_y := 0.05
		if world != null and world.on_deck(Vector3(pos.x, world.DECK_Y, pos.z)):
			floor_y = world.DECK_Y + 0.05
		if hit_id != 0 or pos.y <= floor_y:
			(d[0] as Node3D).queue_free()
			_drops.remove_at(i)
			if world != null:
				if hit_id != 0:
					world.gull_poop_hit(hit_id, pos)
				else:
					world.gull_event("splat", Vector3(pos.x, floor_y, pos.z), 0)


func _circle(g: Dictionary, delta: float) -> void:
	g["angle"] += g["speed"] / g["radius"] * delta
	var c: Vector3 = g["center"]
	var want := c + Vector3(cos(g["angle"]) * g["radius"], 10.5 + sin(_t * 0.7 + g["phase"]) * 1.5, sin(g["angle"]) * g["radius"])
	var before: Vector3 = g["pos"]
	g["pos"] = before.lerp(want, 1.0 - exp(-1.5 * delta))
	g["vel"] = (g["pos"] - before) / maxf(delta, 0.0001)


func _dive(g: Dictionary, delta: float, targets: Dictionary) -> void:
	g["t"] += delta
	var victim: Node3D = targets.get(g["target"])
	if victim == null or g["t"] > 7.0:
		g["mode"] = Mode.RETREAT
		return
	var aim := victim.global_position + Vector3(0, 1.6, 0)
	var to: Vector3 = aim - g["pos"]
	var dir: Vector3 = (g["vel"] as Vector3).normalized()
	var want := to.normalized()
	var angle := dir.angle_to(want)
	if angle > 0.001:
		dir = dir.slerp(want, minf(1.0, TURN_RATE * delta / angle))
	g["vel"] = dir * DIVE_SPEED
	g["pos"] += g["vel"] * delta
	if (g["pos"] as Vector3).distance_to(aim) < PECK_RADIUS:
		g["mode"] = Mode.RETREAT
		if world != null:
			world.gull_peck(g["target"], g["pos"])
	elif to.length() < 4.0 and dir.dot(want) < 0.0:
		# overshot: the sailor dodged it
		g["mode"] = Mode.RETREAT
		if world != null:
			world.gull_event("miss", g["pos"], g["target"])
	elif g["pos"].y < 0.6:
		g["mode"] = Mode.RETREAT


## Host: a shotgun blast from origin along dir. Returns where gulls were hit.
func shoot(origin: Vector3, dir: Vector3, reach: float = MAX_RANGE, spread: float = 1.0) -> Array[Vector3]:
	var hits: Array[Vector3] = []
	dir = dir.normalized()
	for g in _gulls:
		if g["mode"] > Mode.RETREAT:
			continue
		var v: Vector3 = g["pos"] - origin
		var along := v.dot(dir)
		if along < 0.0 or along > reach:
			continue
		var miss := (v - dir * along).length()
		if miss < (HIT_RADIUS + along * 0.06) * spread:
			g["mode"] = Mode.FALLING
			g["vel"] = dir * 3.0 + Vector3(0, 3.0, 0)
			g["t"] = 0.0
			hits.append(g["pos"])
	return hits


func state() -> Array:
	var s: Array = []
	for g in _gulls:
		s.append([int(g["mode"]), g["pos"]])
	var drops: Array = []
	for d in _drops:
		drops.append(d[1])
	return [s, drops]


func apply_state(full: Array) -> void:
	var s: Array = full[0]
	var drops: Array = full[1]
	while _drops.size() < drops.size():
		_add_drop(drops[_drops.size()], Vector3.ZERO, 0)
	while _drops.size() > drops.size():
		var d: Array = _drops.pop_back()
		(d[0] as Node3D).queue_free()
	for i in drops.size():
		_drops[i][1] = drops[i]
	while _gulls.size() < s.size():
		_gulls.append(_new_gull(_gulls.size()))
	while _gulls.size() > s.size():
		var g: Dictionary = _gulls.pop_back()
		(g["node"] as Node3D).queue_free()
	for i in s.size():
		var e: Array = s[i]
		var g: Dictionary = _gulls[i]
		g["mode"] = int(e[0])
		g["net_pos"] = e[1]


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var host := multiplayer.is_server()
	for d in _drops:
		var dn: Node3D = d[0]
		dn.position = d[1] if host else dn.position.lerp(d[1], 1.0 - exp(-20.0 * delta))
	for i in _gulls.size():
		var g: Dictionary = _gulls[i]
		var node: Node3D = g["node"]
		var mode: int = g["mode"]
		node.visible = mode != Mode.GONE
		if not node.visible:
			continue
		var before := node.position
		if host:
			node.position = g["pos"]
		else:
			node.position = node.position.lerp(g["net_pos"], 1.0 - exp(-12.0 * delta))
		var vel := (node.position - before) / maxf(delta, 0.0001)
		var model := node.get_node("Model") as Node3D
		var wl := model.get_node("WingL") as Node3D
		var wr := model.get_node("WingR") as Node3D
		var ol := wl.get_node_or_null("Outer") as Node3D
		var orr := wr.get_node_or_null("Outer") as Node3D
		var k := 1.0 - exp(-10.0 * delta)
		var wing := 0.0
		var tip := 0.0
		match mode:
			Mode.FALLING:
				if node.position.y > 0.3:
					model.rotation += Vector3(7.0, 0.0, 9.0) * delta
					wing = -0.6 + sin(t * 25.0 + i) * 0.4  # flapping uselessly
				else:
					model.rotation = Vector3(0, model.rotation.y, PI * 0.5)  # flat on its back, legs up
					wing = -0.6
					tip = 0.4 + sin(t * 3.0 + i) * 0.1
			Mode.DIVE:
				# wings swept back hard, quivering in the wind
				wing = -1.05 + sin(t * 31.0 + i) * 0.05
				tip = 0.9
				model.rotation = model.rotation.lerp(Vector3.ZERO, k)
			_:
				# flap in bursts, glide in between; always flap when climbing
				var climbing := vel.y > 0.6 or mode == Mode.RETREAT
				var want := 1.0 if climbing or sin(t * 0.55 + i * 1.7) > -0.1 else 0.0
				var amp: float = lerpf(float(g.get("amp", 1.0)), want, 1.0 - exp(-3.0 * delta))
				g["amp"] = amp
				var rate := 11.0 if climbing else 8.0
				var fp: float = float(g.get("fp", 0.0)) + delta * rate
				g["fp"] = fp
				var beat := sin(fp)
				wing = lerpf(-0.12, beat * 0.6, amp)  # held in a shallow V when gliding
				tip = lerpf(-0.08, sin(fp - 0.9) * 0.45, amp)
				# bank into turns
				var dir := Vector2(vel.x, vel.z)
				var heading := atan2(dir.x, dir.y) if dir.length() > 0.3 else float(g.get("heading", 0.0))
				var yaw_rate := wrapf(heading - float(g.get("heading", heading)), -PI, PI) / maxf(delta, 0.0001)
				g["heading"] = heading
				var roll := clampf(yaw_rate * 0.3, -0.8, 0.8)
				model.rotation = model.rotation.lerp(Vector3(0.0, 0.0, roll), 1.0 - exp(-4.0 * delta))
				model.position.y = -beat * 0.03 * amp  # body rises and falls with each beat
		wl.rotation.z = lerpf(wl.rotation.z, wing, 1.0 - exp(-25.0 * delta))
		wr.rotation.z = -wl.rotation.z
		if ol != null:
			ol.rotation.z = lerpf(ol.rotation.z, tip, 1.0 - exp(-25.0 * delta))
			orr.rotation.z = -ol.rotation.z
		if mode != Mode.FALLING and vel.length() > 0.5 and absf(vel.normalized().y) < 0.97:
			var target := node.global_transform.looking_at(node.global_position + vel, Vector3.UP)
			node.global_transform.basis = node.global_transform.basis.slerp(target.basis.orthonormalized(), 1.0 - exp(-8.0 * delta))
