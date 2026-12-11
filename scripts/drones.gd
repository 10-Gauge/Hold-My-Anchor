extends Node3D
## Salvage drones: rattly little bucket-copters bought at the shop. During
## low tide they fly out on their own, grab small finds off the mud and
## drop them in the finds crate. The host flies them; everyone else just
## follows the positions in the snapshot.

const DOCK_Y := 4.55
const CRUISE_Y := 4.0
const GRAB_HEIGHT := 0.45

# per upgrade level: drones, finds carried per trip, speed (m/s)
const COUNT := [0, 1, 1, 2, 4]
const CARRY := [0, 1, 3, 3, 4]
const SPEED := [0.0, 4.5, 5.5, 6.5, 8.0]

var world: Node  # set by world.gd
var dock_pos := Vector3.ZERO  # set by world.gd: where they park
var stash_pos := Vector3.ZERO  # set by world.gd: the finds crate
var level := 0

var _drones: Array = []  # Dictionaries, see _new_drone()
var _t := 0.0


func set_level(new_level: int) -> void:
	level = clampi(new_level, 0, COUNT.size() - 1)
	_ensure_count(COUNT[level])


func count() -> int:
	return _drones.size()


func _ensure_count(n: int) -> void:
	while _drones.size() < n:
		_drones.append(_new_drone(_drones.size()))
	while _drones.size() > n:
		var d: Dictionary = _drones.pop_back()
		(d["node"] as Node3D).queue_free()


func _dock_pos(i: int) -> Vector3:
	return dock_pos + Vector3(-0.6 + i * 0.42, 0, (i % 2) * 0.35)


func _new_drone(i: int) -> Dictionary:
	var node := _build_model(i)
	add_child(node)
	node.global_position = _dock_pos(i)
	var buzz := Sfx.attach_loop("drone", node, -10.0)
	buzz.pitch_scale = 1.0 + i * 0.07
	return {
		"node": node, "state": "dock", "target": -1, "carry": 0, "worth": 0,
		"vel": Vector3.ZERO, "target_pos": node.global_position, "buzz": buzz,
		"rotors": node.get_meta("rotors"), "claw": node.get_meta("claw"), "loot": node.get_meta("loot"),
		"light": node.get_meta("light"), "eye": node.get_meta("eye"),
	}


# --- Host simulation -------------------------------------------------------------------

func server_step(delta: float) -> void:
	var low: bool = world.tide_state == "low"
	var claimed := {}
	for d in _drones:
		if d["target"] >= 0:
			claimed[d["target"]] = true
	for i in _drones.size():
		var d: Dictionary = _drones[i]
		var node: Node3D = d["node"]
		var pos := node.global_position
		var speed: float = SPEED[level]
		match d["state"]:
			"dock":
				_fly(d, _dock_pos(i), speed, delta, true)
				if low and world.finds.remaining() > 0:
					var idx := _pick_target(pos, claimed)
					if idx >= 0:
						d["target"] = idx
						claimed[idx] = true
						d["state"] = "out"
			"out":
				var idx: int = d["target"]
				if not low or idx < 0 or not world.finds.is_available(idx):
					d["target"] = -1
					d["state"] = "back" if d["carry"] > 0 or not low else "dock"
					if low and d["carry"] < CARRY[level]:
						var nxt := _pick_target(pos, claimed)
						if nxt >= 0:
							d["target"] = nxt
							claimed[nxt] = true
							d["state"] = "out"
					continue
				var at: Vector3 = world.finds.position_of(idx)
				var flat := Vector2(at.x - pos.x, at.z - pos.z).length()
				var goal := Vector3(at.x, CRUISE_Y if flat > 1.2 else at.y + GRAB_HEIGHT, at.z)
				_fly(d, goal, speed, delta, flat < 1.2)
				if flat < 0.35 and pos.y < at.y + GRAB_HEIGHT + 0.25:
					var worth: int = world.drone_grab(idx)
					d["target"] = -1
					if worth > 0:
						d["carry"] += 1
						d["worth"] += worth
					if d["carry"] >= CARRY[level]:
						d["state"] = "back"
					else:
						var nxt := _pick_target(pos, claimed, 9.0)
						if nxt >= 0:
							d["target"] = nxt
							claimed[nxt] = true
						else:
							d["state"] = "back" if d["carry"] > 0 else "dock"
			"back":
				var drop: Vector3 = stash_pos + Vector3(0, 1.4, 0)
				var flat := Vector2(drop.x - pos.x, drop.z - pos.z).length()
				var goal := Vector3(drop.x, CRUISE_Y if flat > 1.0 else drop.y, drop.z)
				_fly(d, goal, speed, delta, flat < 1.0)
				if flat < 0.4 and absf(pos.y - drop.y) < 0.35:
					if d["carry"] > 0:
						world.drone_deliver(pos, d["carry"], d["worth"])
					d["carry"] = 0
					d["worth"] = 0
					d["state"] = "out" if low and world.finds.remaining() > 0 else "dock"
					if d["state"] == "out":
						var nxt := _pick_target(pos, claimed)
						if nxt >= 0:
							d["target"] = nxt
							claimed[nxt] = true
						else:
							d["state"] = "dock"
		if not low and d["state"] == "out":
			d["state"] = "back" if d["carry"] > 0 else "dock"


func _pick_target(from: Vector3, claimed: Dictionary, radius := 1000.0) -> int:
	var best := -1
	var best_d := radius
	for i in world.finds.count():
		if claimed.has(i) or not world.finds.is_available(i):
			continue
		var d: float = from.distance_to(world.finds.position_of(i))
		if d < best_d:
			best_d = d
			best = i
	return best


func _fly(d: Dictionary, goal: Vector3, speed: float, delta: float, precise: bool) -> void:
	var node: Node3D = d["node"]
	var to := goal - node.global_position
	var want := to.limit_length(speed)
	if precise:
		want = to * 4.0
		want = want.limit_length(speed)
	var v: Vector3 = d["vel"]
	v = v.lerp(want, 1.0 - exp(-4.0 * delta))
	d["vel"] = v
	node.global_position += v * delta
	d["target_pos"] = node.global_position


# --- Snapshot ------------------------------------------------------------------------

func state() -> Array:
	var out: Array = []
	for d in _drones:
		var node: Node3D = d["node"]
		out.append([node.global_position, d["carry"] > 0, d["state"] != "dock"])
	return out


func apply_state(s: Array) -> void:
	_ensure_count(s.size())
	for i in s.size():
		var d: Dictionary = _drones[i]
		var e: Array = s[i]
		var prev: Vector3 = d["target_pos"]
		d["target_pos"] = e[0]
		d["vel"] = (e[0] - prev) * 20.0
		d["carry"] = 1 if e[1] else 0
		d["state"] = "out" if e[2] else "dock"


# --- Looks ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	var client: bool = not multiplayer.is_server()
	for i in _drones.size():
		var d: Dictionary = _drones[i]
		var node: Node3D = d["node"]
		if client:
			node.global_position = node.global_position.lerp(d["target_pos"], 1.0 - exp(-12.0 * delta))
		var v: Vector3 = d["vel"]
		var flying: bool = d["state"] != "dock" or v.length() > 0.3
		# tilt into the direction of travel, bob when hovering
		var tilt := Vector3(v.z, 0, -v.x) * 0.06
		node.rotation.x = lerpf(node.rotation.x, clampf(tilt.x, -0.5, 0.5), 1.0 - exp(-6.0 * delta))
		node.rotation.z = lerpf(node.rotation.z, clampf(tilt.z, -0.5, 0.5), 1.0 - exp(-6.0 * delta))
		if v.length() > 0.4:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-v.x, -v.z), 1.0 - exp(-5.0 * delta))
		var body: Node3D = node.get_child(0)
		# rotors spool up and wind down instead of snapping on and off
		var spin: float = lerpf(float(d.get("spin", 0.0)), 45.0 if flying else 0.0, 1.0 - exp(-(3.0 if flying else 1.2) * delta))
		d["spin"] = spin
		var lift := clampf(spin / 45.0, 0.0, 1.0)
		var laden := 0.05 if d["carry"] > 0 else 0.0
		var hover := sin(_t * 3.0 + i) * 0.04 + sin(_t * 7.3 + i * 2.0) * 0.012
		body.position.y = lerpf(body.position.y, (hover - laden) * lift, 1.0 - exp(-10.0 * delta))
		# a little wobble in the air, worse with a load hanging off it
		body.rotation.x = sin(_t * 5.1 + i) * (0.03 + laden) * lift
		body.rotation.z = sin(_t * 4.3 + i * 1.7) * (0.03 + laden) * lift
		for r in d["rotors"]:
			(r as Node3D).rotation.y += delta * spin
		(d["loot"] as Node3D).visible = d["carry"] > 0
		var claw := d["claw"] as Node3D
		claw.rotation.x = lerpf(claw.rotation.x, 0.35 if d["carry"] > 0 else 0.0, 1.0 - exp(-12.0 * delta))
		(d["light"] as Node3D).visible = fmod(_t + i * 0.3, 1.0) < 0.5 and flying
		var buzz: AudioStreamPlayer3D = d["buzz"]
		if flying and not buzz.playing:
			buzz.play()
		elif not flying and buzz.playing:
			buzz.stop()
		# googly eye rattles
		var eye: Node3D = d["eye"]
		eye.position.x = clampf(-v.x * 0.004 + sin(_t * 7.0 + i) * 0.004, -0.02, 0.02)


## The finished drone model in the crew's four paint jobs, with the moving
## bits wired up the same as the built one. Null if it isn't there.
func _build_custom_model(i: int) -> Node3D:
	var model := Props.custom_model(["drone_orange", "drone_blue", "drone_red", "drone_green"][i % 4])
	if model == null:
		return null
	var rotors: Array = []
	for k in 4:
		var r := model.find_child("Rotor%d" % k, true, false)
		if r != null:
			rotors.append(r)
	var claw := model.find_child("Claw", true, false)
	var loot := model.find_child("Loot", true, false)
	var light := model.find_child("Light", true, false)
	var eye := model.find_child("Eye", true, false)
	if rotors.size() < 4 or claw == null or loot == null or light == null or eye == null:
		return null
	var root := Node3D.new()
	root.name = "Drone%d" % i
	model.name = "Body"
	root.add_child(model)
	(loot as Node3D).visible = false
	root.set_meta("rotors", rotors)
	root.set_meta("claw", claw)
	root.set_meta("loot", loot)
	root.set_meta("light", light)
	root.set_meta("eye", eye)
	return root


func _build_model(i: int) -> Node3D:
	var custom := _build_custom_model(i)
	if custom != null:
		return custom
	var root := Node3D.new()
	root.name = "Drone%d" % i
	var body := Node3D.new()
	root.add_child(body)
	# an upturned bucket with arms and rotors bolted on
	var paint: Color = [Color(0.9, 0.55, 0.15), Color(0.25, 0.55, 0.75), Color(0.75, 0.25, 0.2), Color(0.35, 0.6, 0.3)][i % 4]
	var bucket := Build.cylinder_mesh(0.2, 0.26, paint, 14, 0.15)
	bucket.position.y = 0.13
	body.add_child(Build.with_pattern(bucket, Build.Pattern.PAINTED_METAL))
	var rim := Build.torus_mesh(0.18, 0.22, paint.darkened(0.3), 14)
	rim.position.y = 0.0
	body.add_child(rim)
	var rotors: Array = []
	for k in 4:
		var a := k * PI / 2 + PI / 4
		var dir := Vector3(cos(a), 0, sin(a))
		var arm := Build.box_mesh(Vector3(0.42, 0.04, 0.05), Color(0.3, 0.3, 0.32), 0.4)
		arm.position = dir * 0.3 + Vector3(0, 0.22, 0)
		arm.rotation.y = -a
		body.add_child(arm)
		var hub := Build.cylinder_mesh(0.035, 0.08, Color(0.15, 0.15, 0.15), 8)
		hub.position = dir * 0.5 + Vector3(0, 0.26, 0)
		body.add_child(hub)
		var rotor := Node3D.new()
		rotor.position = dir * 0.5 + Vector3(0, 0.31, 0)
		body.add_child(rotor)
		var blade := Build.box_mesh(Vector3(0.36, 0.01, 0.05), Color(0.85, 0.85, 0.8), 0.5)
		rotor.add_child(blade)
		var blade2 := Build.box_mesh(Vector3(0.05, 0.01, 0.36), Color(0.85, 0.85, 0.8), 0.5)
		rotor.add_child(blade2)
		rotors.append(rotor)
	# one big googly eye on the front
	var eye_white := Build.sphere_mesh(0.07, Color(0.98, 0.97, 0.93), 10)
	eye_white.position = Vector3(0, 0.14, -0.19)
	body.add_child(eye_white)
	var eye := Node3D.new()
	eye.position = Vector3(0, 0.14, -0.25)
	body.add_child(eye)
	eye.add_child(Build.sphere_mesh(0.032, Color(0.05, 0.05, 0.05), 8))
	# blinking light on top
	var light := Build.sphere_mesh(0.035, Color(1.0, 0.2, 0.15), 8)
	light.material_override = Build.emissive(Color(1.0, 0.2, 0.15), 4.0)
	light.position.y = 0.3
	body.add_child(light)
	# dangling claw, with a glinting find when it's carrying one
	var claw := Node3D.new()
	claw.position.y = -0.02
	body.add_child(claw)
	var cable := Build.cylinder_mesh(0.012, 0.22, Color(0.2, 0.2, 0.2), 6)
	cable.position.y = -0.11
	claw.add_child(cable)
	for sx in [-1, 1]:
		var finger := Build.box_mesh(Vector3(0.03, 0.12, 0.05), Color(0.4, 0.4, 0.42), 0.4)
		finger.position = Vector3(sx * 0.05, -0.26, 0)
		finger.rotation.z = sx * 0.4
		claw.add_child(finger)
	var loot := Build.box_mesh(Vector3(0.1, 0.07, 0.08), Color(0.95, 0.78, 0.25), 0.3)
	loot.position.y = -0.3
	loot.visible = false
	claw.add_child(loot)
	root.set_meta("rotors", rotors)
	root.set_meta("claw", claw)
	root.set_meta("loot", loot)
	root.set_meta("light", light)
	root.set_meta("eye", eye)
	return root
