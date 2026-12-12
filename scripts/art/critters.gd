extends Node3D
## Little sea creatures living on the flats: crabs that scuttle about and run
## sideways from sailors, starfish that slowly flex, snails creeping along and
## clams that snap shut when you get close. They only come out when the sea
## does. Purely for looks, so each peer runs its own.

const AREA_MIN_R := 8.0
const AREA_MAX_R := 46.0
const CRABS := 26
const STARFISH := 16
const SNAILS := 12
const CLAMS := 22
const FLEE_RADIUS := 3.2

var world: Node
var _crabs: Array = []  # [node, velocity, timer, legs: Array, claws: Array]
var _stars: Array = []  # [node, arms: Array, phase]
var _snails: Array = []  # [node, heading, phase]
var _clams: Array = []  # [node, lid, open_k, timer]
var _rng := RandomNumberGenerator.new()
var _t := 0.0


func _ready() -> void:
	_rng.seed = 4242
	for i in CRABS:
		_crabs.append(_make_crab())
	for i in STARFISH:
		_stars.append(_make_star())
	for i in SNAILS:
		_snails.append(_make_snail())
	for i in CLAMS:
		_clams.append(_make_clam())


func _spot() -> Vector3:
	while true:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf_range(AREA_MIN_R * AREA_MIN_R, AREA_MAX_R * AREA_MAX_R))
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r * 0.9 - 6.0)
		if absf(p.x) > 7.0 or absf(p.z) > 10.0:
			return p
	return Vector3.ZERO


func _eye(parent: Node3D, pos: Vector3, size: float) -> void:
	var eye := Build.sphere_mesh(size, Color(0.98, 0.97, 0.93), 8)
	eye.position = pos
	parent.add_child(eye)
	var pupil := Build.sphere_mesh(size * 0.5, Color(0.05, 0.05, 0.05), 6)
	pupil.position = pos + Vector3(0, 0, -size * 0.75)
	parent.add_child(pupil)


func _make_crab() -> Array:
	var root := Node3D.new()
	root.position = _spot()
	root.rotation.y = _rng.randf() * TAU
	add_child(root)
	var shell: Color = [Color(0.85, 0.3, 0.16), Color(0.78, 0.42, 0.18), Color(0.6, 0.22, 0.2)][_rng.randi() % 3]
	var s := _rng.randf_range(0.8, 1.35)
	root.scale = Vector3.ONE * s
	var made := Props.custom_model("critter_crab")
	if made != null:
		ArtKit.tint(made, shell)
		root.add_child(made)
		var made_legs: Array = []
		for side: String in ["L", "R"]:
			for k in 3:
				made_legs.append(made.find_child("Leg%s%d" % [side, k], true, false))
		var made_claws: Array = [made.find_child("ClawL", true, false), made.find_child("ClawR", true, false)]
		return [root, Vector3.ZERO, _rng.randf_range(0.5, 4.0), made_legs, made_claws, Vector3.ZERO, made.find_child("Shell", true, false)]
	var body := Build.sphere_mesh(0.13, shell, 10)
	body.scale = Vector3(1.35, 0.5, 1.0)
	body.position.y = 0.09
	root.add_child(body)
	var legs: Array = []
	for sx in [-1, 1]:
		for k in 3:
			var leg := Build.box_mesh(Vector3(0.16, 0.02, 0.025), shell.darkened(0.2))
			leg.position = Vector3(sx * 0.2, 0.05, -0.05 + k * 0.06)
			leg.rotation.z = sx * -0.5
			root.add_child(leg)
			legs.append(leg)
	var claws: Array = []
	for sx in [-1, 1]:
		var arm := Node3D.new()
		arm.position = Vector3(sx * 0.12, 0.1, -0.12)
		root.add_child(arm)
		var claw := Build.sphere_mesh(0.05, shell, 8)
		claw.scale = Vector3(1.0, 0.7, 1.4)
		claw.position = Vector3(sx * 0.04, 0.0, -0.06)
		arm.add_child(claw)
		claws.append(arm)
		var stalk := Build.cylinder_mesh(0.008, 0.07, shell.darkened(0.3), 5)
		stalk.position = Vector3(sx * 0.04, 0.16, -0.08)
		root.add_child(stalk)
		_eye(root, Vector3(sx * 0.04, 0.21, -0.08), 0.022)
	return [root, Vector3.ZERO, _rng.randf_range(0.5, 4.0), legs, claws, Vector3.ZERO, body]


func _make_star() -> Array:
	var root := Node3D.new()
	root.position = _spot() + Vector3(0, 0.02, 0)
	root.rotation.y = _rng.randf() * TAU
	root.scale = Vector3.ONE * _rng.randf_range(0.8, 1.4)
	add_child(root)
	var col: Color = [Color(0.95, 0.5, 0.2), Color(0.6, 0.3, 0.6), Color(0.85, 0.3, 0.3), Color(0.95, 0.75, 0.3)][_rng.randi() % 4]
	var made := Props.custom_model("critter_star_body")
	if made != null:
		ArtKit.tint(made, col)
		root.add_child(made)
	else:
		var centre := Build.sphere_mesh(0.06, col, 8)
		centre.scale.y = 0.4
		root.add_child(centre)
	var arms: Array = []
	for k in 5:
		var pivot := Node3D.new()
		pivot.rotation.y = TAU * k / 5.0
		root.add_child(pivot)
		arms.append(pivot)
		var made_arm := Props.custom_model("critter_star_arm")
		if made_arm != null:
			ArtKit.tint(made_arm, col)
			pivot.add_child(made_arm)
			continue
		var arm := Build.capsule_mesh(0.035, 0.2, col)
		arm.rotation.x = PI / 2
		arm.scale.y = 0.55
		arm.position = Vector3(0, 0, -0.1)
		pivot.add_child(arm)
		for b in 3:
			var bump := Build.sphere_mesh(0.012, col.lightened(0.35), 4)
			bump.position = Vector3(0, 0.02, -0.04 - b * 0.05)
			pivot.add_child(bump)
	return [root, arms, _rng.randf() * TAU]


func _make_snail() -> Array:
	var root := Node3D.new()
	root.position = _spot()
	root.rotation.y = _rng.randf() * TAU
	root.scale = Vector3.ONE * _rng.randf_range(0.9, 1.3)
	add_child(root)
	var foot := Build.capsule_mesh(0.035, 0.2, Color(0.55, 0.5, 0.42))
	foot.rotation.x = PI / 2
	foot.scale.y = 0.5
	foot.position = Vector3(0, 0.02, -0.02)
	root.add_child(foot)
	var shell_col: Color = [Color(0.55, 0.42, 0.3), Color(0.85, 0.78, 0.65), Color(0.4, 0.35, 0.3)][_rng.randi() % 3]
	var made := Props.custom_model("critter_snail")
	if made != null:
		foot.visible = false
		root.add_child(made)
		return [root, root.rotation.y, _rng.randf() * TAU]
	for k in 3:
		var whorl := Build.sphere_mesh(0.07 - k * 0.02, shell_col.darkened(k * 0.12), 10)
		whorl.position = Vector3(0, 0.08 + k * 0.035, 0.02 + k * 0.01)
		root.add_child(whorl)
	for sx in [-1, 1]:
		var stalk := Build.cylinder_mesh(0.006, 0.07, Color(0.55, 0.5, 0.42), 4)
		stalk.position = Vector3(sx * 0.02, 0.06, -0.11)
		stalk.rotation.x = -0.4
		root.add_child(stalk)
		_eye(root, Vector3(sx * 0.02, 0.1, -0.125), 0.014)
	return [root, root.rotation.y, _rng.randf() * TAU]


func _make_clam() -> Array:
	var root := Node3D.new()
	root.position = _spot()
	root.rotation.y = _rng.randf() * TAU
	root.scale = Vector3.ONE * _rng.randf_range(0.8, 1.5)
	add_child(root)
	var col: Color = [Color(0.88, 0.84, 0.76), Color(0.75, 0.62, 0.5), Color(0.5, 0.45, 0.5)][_rng.randi() % 3]
	var made := Props.custom_model("critter_clam")
	var made_lid: Node3D = made.find_child("Lid", true, false) if made != null else null
	if made_lid != null:
		ArtKit.tint(made, col)
		root.add_child(made)
		if _rng.randf() < 0.25:
			var shine := Build.sphere_mesh(0.022, Color(0.96, 0.94, 0.9), 6)
			shine.material_override = Build.mat(Color(0.96, 0.94, 0.9), 0.15, 0.3)
			shine.position = Vector3(0, 0.035, -0.01)
			root.add_child(shine)
		return [root, made_lid, 0.0, _rng.randf_range(1.0, 6.0)]
	var bottom := Build.sphere_mesh(0.09, col, 10)
	bottom.scale = Vector3(1.0, 0.3, 0.8)
	bottom.position.y = 0.02
	root.add_child(bottom)
	var hinge := Node3D.new()
	hinge.position = Vector3(0, 0.03, 0.06)
	root.add_child(hinge)
	var top := Build.sphere_mesh(0.09, col.lightened(0.1), 10)
	top.scale = Vector3(1.0, 0.3, 0.8)
	top.position = Vector3(0, 0.0, -0.06)
	hinge.add_child(top)
	# a pearl now and then, for whoever's looking closely
	if _rng.randf() < 0.25:
		var pearl := Build.sphere_mesh(0.022, Color(0.96, 0.94, 0.9), 6)
		pearl.material_override = Build.mat(Color(0.96, 0.94, 0.9), 0.15, 0.3)
		pearl.position = Vector3(0, 0.04, -0.01)
		root.add_child(pearl)
	return [root, hinge, 0.0, _rng.randf_range(1.0, 6.0)]


func _process(delta: float) -> void:
	_t += delta
	var out: bool = world == null or world.water_level() < 0.1
	visible = out
	if not out:
		return
	var sailors: Array[Vector3] = []
	if world != null and world.players_root != null:
		for p in world.players_root.get_children():
			sailors.append((p as Node3D).global_position)
	_step_crabs(delta, sailors)
	for s in _stars:
		var arms: Array = s[1]
		for k in arms.size():
			(arms[k] as Node3D).rotation.x = sin(_t * 0.6 + s[2] + k * 1.3) * 0.12
	for sn in _snails:
		var root: Node3D = sn[0]
		sn[1] += sin(_t * 0.2 + sn[2]) * 0.15 * delta
		root.rotation.y = sn[1]
		root.position += -root.global_transform.basis.z * 0.04 * delta
		root.scale.z = root.scale.x * (1.0 + sin(_t * 3.0 + sn[2]) * 0.06)
	for c in _clams:
		_step_clam(c, delta, sailors)


func _step_crabs(delta: float, sailors: Array[Vector3]) -> void:
	for c in _crabs:
		var root: Node3D = c[0]
		var vel: Vector3 = c[1]
		c[2] -= delta
		# run from anyone who gets close: sideways, naturally
		var fleeing := false
		for s in sailors:
			var away := root.position - s
			away.y = 0.0
			if away.length() < FLEE_RADIUS:
				var side := root.global_transform.basis.x
				vel = side * signf(side.dot(away) + 0.001) * 3.2
				fleeing = true
				c[2] = 0.6
				break
		if not fleeing and c[2] <= 0.0:
			if vel.length() > 0.1:
				vel = Vector3.ZERO
				c[2] = _rng.randf_range(1.0, 5.0)
			else:
				var side := root.global_transform.basis.x
				vel = side * (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.8, 1.8)
				c[2] = _rng.randf_range(0.5, 1.6)
				if _rng.randf() < 0.3:
					root.rotation.y += _rng.randf_range(-1.0, 1.0)
		# ease into and out of each scuttle rather than starting dead
		var cur: Vector3 = c[5]
		cur = cur.lerp(vel, 1.0 - exp(-(14.0 if fleeing else 7.0) * delta))
		root.position += cur * delta
		# drift back toward the flats if they wander too far
		var flat := Vector2(root.position.x, root.position.z + 6.0)
		if flat.length() > AREA_MAX_R + 4.0 or (absf(root.position.x) < 6.0 and absf(root.position.z) < 9.0):
			root.position -= cur * delta * 2.0
			vel = -vel
			cur = -cur
		c[1] = vel
		c[5] = cur
		var speed := cur.length()
		var gait := clampf(speed / 1.5, 0.0, 1.0)
		var cycle := _t * (10.0 + speed * 7.0) + root.position.x * 3.0
		var legs: Array = c[3]
		for k in legs.size():
			var leg: Node3D = legs[k]
			var sx := 1.0 if leg.position.x > 0.0 else -1.0
			# alternating tripods: legs 0/2 of one side step with leg 1 of the other
			var ph := cycle + (PI if (k + (1 if sx > 0.0 else 0)) % 2 == 0 else 0.0)
			leg.rotation.z = sx * (-0.5 + maxf(0.0, sin(ph)) * 0.45 * gait)
			leg.rotation.y = cos(ph) * 0.35 * gait
		var body: Node3D = c[6]
		var side_v := root.global_transform.basis.x.dot(cur)
		body.position.y = 0.09 + absf(sin(cycle)) * 0.015 * gait
		body.rotation.z = -side_v * 0.06
		var claws: Array = c[4]
		for k in claws.size():
			var arm: Node3D = claws[k]
			var target := sin(_t * 1.5 + k * 2.0 + root.position.x) * 0.15
			if fleeing:
				target = sin(_t * 14.0 + k * PI) * 0.5 - 0.5  # waving them about in a panic
			elif speed < 0.1 and fmod(_t * 0.7 + root.position.z, 5.0) < 0.5:
				target = -0.6 + absf(sin(_t * 18.0 + k)) * 0.5  # snip snip
			arm.rotation.x = lerpf(arm.rotation.x, target, 1.0 - exp(-16.0 * delta))


func _step_clam(c: Array, delta: float, sailors: Array[Vector3]) -> void:
	var root: Node3D = c[0]
	var hinge: Node3D = c[1]
	var near := false
	for s in sailors:
		if Vector2(s.x - root.position.x, s.z - root.position.z).length() < 2.0:
			near = true
			break
	c[3] -= delta
	var want := 0.0
	if not near and fmod(_t + root.position.x, 7.0) < 3.0:
		want = 0.6
	var before: float = c[2]
	c[2] = move_toward(before, want, delta * (6.0 if want < before else 1.0))
	hinge.rotation.x = -c[2]
	if near and before > 0.3 and c[2] <= 0.3:
		Fx.pickup(get_parent(), root.global_position + Vector3(0, 0.1, 0))
