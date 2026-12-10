extends Node3D
## The barge crane: turret swing, telescoping boom, winch, and the hook.
##
## Only the host simulates it. The operator's keys arrive as an input vector
## (swing, boom, winch) and everyone else just sees the result through the
## world snapshot.
##
## The rope is a one-sided spring that only pulls when taut. Spring and
## damping are scaled by the mass on the end, so an empty hook and a hanging
## car both behave without the solver blowing up.

const MAST_HEIGHT := 6.0
const BOOM_MIN := 4.0
const BOOM_MAX := 12.0
const ROPE_MIN := 0.8
const ROPE_MAX := 14.0
const SWING_SPEED := 0.55    # rad/s
const BOOM_SPEED := 2.0      # m/s
const WINCH_SPEED := 1.6     # m/s
const CAPACITY_KG := 2000.0  # the starter hand-winch crane
const ROPE_K_PER_KG := 88.0  # ~1.5 Hz bounce regardless of load
const ROPE_C_PER_KG := 10.0
const MAX_STRETCH := 1.5
const HOOK_MASS := 40.0
const INPUT_TIMEOUT_MS := 300

var yaw := 0.0
var boom_length := 8.0
var rope_length := 5.0

var operator_id := 0
var capacity_kg := CAPACITY_KG
var winch_speed := WINCH_SPEED
var attached: RigidBody3D = null  # salvage body clipped to the hook, if any
var tension_kg := 0.0
var stalled := false
## how many points can be rigged to the hook at once (Rigging upgrades)
var max_slings := 1
## the spreader bar keeps a properly rigged load riding level
var level_assist := false

var turret: Node3D
var hook: RigidBody3D

var _boom_mesh: MeshInstance3D
var _boom_tip: Node3D
var _ram: MeshInstance3D
var _rope_mesh: MeshInstance3D
var _slings: Array[MeshInstance3D] = []
var _spreader: MeshInstance3D
var _cab_seat: Marker3D
var _cab_exit: Marker3D
var _input := Vector3.ZERO
var _input_time := 0
var _hook_collision_layer := 1
var _hook_collision_mask := 1


func _ready() -> void:
	var steel := Color(0.95, 0.7, 0.12)
	var dark := Color(0.18, 0.18, 0.2)

	add_child(Build.static_collider(Vector3(1.6, 0.6, 1.6), Vector3(0, 0.3, 0), "Base"))
	var plinth := Build.cylinder_mesh(0.95, 0.5, dark, 16)
	plinth.position.y = 0.25
	add_child(plinth)
	# hazard stripes round the plinth
	for i in 12:
		var a := TAU * i / 12.0
		var stripe := Build.box_mesh(Vector3(0.2, 0.18, 0.04), Color(0.98, 0.78, 0.15) if i % 2 == 0 else Color(0.1, 0.1, 0.1))
		stripe.position = Vector3(cos(a) * 0.96, 0.38, sin(a) * 0.96)
		stripe.rotation.y = -a + PI / 2
		add_child(stripe)

	turret = Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 0.6, 0)
	add_child(turret)
	var turntable := Build.cylinder_mesh(0.85, 0.2, steel.darkened(0.2), 16)
	turntable.position.y = -0.05
	turret.add_child(turntable)

	# lattice mast: four chords with cross bracing
	var w := 0.32
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var chord := Build.box_mesh(Vector3(0.1, MAST_HEIGHT, 0.1), steel)
			chord.position = Vector3(cx * w, MAST_HEIGHT * 0.5, cz * w)
			turret.add_child(chord)
	var rungs := int(MAST_HEIGHT / 0.8)
	for i in rungs:
		var y := 0.4 + i * 0.8
		for face in 4:
			var brace := Build.box_mesh(Vector3(w * 2.0, 0.06, 0.06), steel.darkened(0.1))
			brace.position.y = y
			match face:
				0: brace.position.z = w
				1: brace.position.z = -w
				2:
					brace.position.x = w
					brace.rotation.y = PI / 2
				3:
					brace.position.x = -w
					brace.rotation.y = PI / 2
			brace.rotation.z = 0.6 if i % 2 == 0 else -0.6
			turret.add_child(brace)
	var head := Build.box_mesh(Vector3(0.9, 0.5, 0.9), steel)
	head.position.y = MAST_HEIGHT
	turret.add_child(head)
	var pulley := Build.cylinder_mesh(0.22, 0.12, dark, 12)
	pulley.rotation.z = PI / 2
	pulley.position = Vector3(0, MAST_HEIGHT + 0.45, 0)
	turret.add_child(pulley)

	_boom_mesh = Build.box_mesh(Vector3(0.5, 0.42, 1.0), steel, 0.6)
	turret.add_child(_boom_mesh)
	_boom_tip = Node3D.new()
	turret.add_child(_boom_tip)
	var tip_block := Build.box_mesh(Vector3(0.6, 0.5, 0.4), dark)
	_boom_tip.add_child(tip_block)
	var tip_sheave := Build.cylinder_mesh(0.2, 0.14, Color(0.6, 0.6, 0.6), 12)
	tip_sheave.rotation.z = PI / 2
	tip_sheave.position = Vector3(0, -0.15, -0.1)
	_boom_tip.add_child(tip_sheave)
	# hydraulic ram from the mast up under the boom
	_ram = Build.cylinder_mesh(0.09, 1.0, Color(0.75, 0.75, 0.78), 8)
	turret.add_child(_ram)

	var counterweight := Build.box_mesh(Vector3(1.3, 1.0, 1.0), Color(0.5, 0.5, 0.48))
	counterweight.position = Vector3(0, MAST_HEIGHT - 0.2, 1.5)
	turret.add_child(counterweight)
	var cw_label := Label3D.new()
	cw_label.text = "2T"
	cw_label.font_size = 64
	cw_label.outline_size = 0
	cw_label.pixel_size = 0.008
	cw_label.modulate = Color(0.98, 0.78, 0.15)
	cw_label.position = Vector3(0, MAST_HEIGHT - 0.2, 2.01)
	turret.add_child(cw_label)
	var arm := Build.box_mesh(Vector3(0.35, 0.35, 1.5), steel)
	arm.position = Vector3(0, MAST_HEIGHT, 0.75)
	turret.add_child(arm)

	_build_cab(steel, dark)

	_rope_mesh = Build.cylinder_mesh(0.035, 1.0, Color(0.15, 0.13, 0.1))
	_rope_mesh.top_level = true
	add_child(_rope_mesh)
	# chain slings from the hook down to each rigged point
	for i in 4:
		var sling := Build.cylinder_mesh(0.03, 1.0, Color(0.42, 0.4, 0.36), 6)
		sling.top_level = true
		sling.visible = false
		add_child(sling)
		_slings.append(sling)
	_spreader = Build.box_mesh(Vector3(0.14, 0.14, 1.0), Color(0.95, 0.7, 0.12), 0.5)
	_spreader.top_level = true
	_spreader.visible = false
	add_child(_spreader)

	hook = RigidBody3D.new()
	hook.name = "Hook"
	hook.top_level = true
	hook.mass = HOOK_MASS
	hook.linear_damp = 0.4
	hook.angular_damp = 3.0
	hook.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var block := Build.box_mesh(Vector3(0.38, 0.5, 0.26), Color(1.0, 0.78, 0.1), 0.5)
	block.position = Vector3(0, 0.15, 0)
	hook.add_child(block)
	for i in 3:
		var band := Build.box_mesh(Vector3(0.39, 0.07, 0.27), Color(0.1, 0.1, 0.1))
		band.position = Vector3(0, 0.0 + i * 0.15, 0)
		band.rotation.z = 0.5
		hook.add_child(band)
	var curl := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.1
	torus.outer_radius = 0.2
	torus.material = Build.mat(Color(0.25, 0.25, 0.28), 0.3)
	curl.mesh = torus
	curl.rotation.z = PI / 2.0
	curl.position = Vector3(0, -0.2, 0)
	hook.add_child(curl)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	shape.shape = sphere
	hook.add_child(shape)
	add_child(hook)

	_apply_turret()
	hook.global_position = tip_global() - Vector3(0, rope_length, 0)


func _build_cab(steel: Color, dark: Color) -> void:
	# Open-sided cab: roof, back wall and two front pillars. The pillars and
	# boom get in the way of the operator's view on purpose, that's the
	# spotter's job.
	var cab := Node3D.new()
	cab.name = "Cab"
	cab.position = Vector3(1.3, 0.0, 0.2)
	turret.add_child(cab)
	var floor_plate := Build.box_mesh(Vector3(1.4, 0.1, 1.6), dark)
	floor_plate.position = Vector3(0, 0.05, 0)
	cab.add_child(floor_plate)
	var roof := Build.box_mesh(Vector3(1.5, 0.12, 1.7), steel)
	roof.position = Vector3(0, 2.0, 0)
	cab.add_child(roof)
	var back := Build.box_mesh(Vector3(1.4, 1.9, 0.1), steel.darkened(0.2))
	back.position = Vector3(0, 1.0, 0.8)
	cab.add_child(back)
	for px in [-0.68, 0.68]:
		var pillar := Build.box_mesh(Vector3(0.12, 1.9, 0.12), steel.darkened(0.2))
		pillar.position = Vector3(px, 1.0, -0.78)
		cab.add_child(pillar)
	var pane := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.24, 1.0, 0.03)
	pane.mesh = pm
	pane.material_override = Build.glass(Color(0.6, 0.8, 0.9, 0.18))
	pane.position = Vector3(0, 1.35, -0.78)
	cab.add_child(pane)
	var lever := Build.box_mesh(Vector3(0.06, 0.4, 0.06), Color(0.8, 0.1, 0.1))
	lever.position = Vector3(0.3, 0.9, -0.5)
	cab.add_child(lever)

	_cab_seat = Marker3D.new()
	_cab_seat.position = Vector3(0, 0.1, 0.25)
	cab.add_child(_cab_seat)
	_cab_exit = Marker3D.new()
	_cab_exit.position = Vector3(1.3, 0.2, 0.0)
	cab.add_child(_cab_exit)


## Puts the turret and hook where the current yaw/boom/rope say (after a load).
func reset_hook() -> void:
	_apply_turret()
	hook.global_position = tip_global() - Vector3(0, rope_length - 0.35, 0)
	hook.linear_velocity = Vector3.ZERO


func tip_global() -> Vector3:
	return turret.to_global(Vector3(0, MAST_HEIGHT, -boom_length))


func cab_seat_global() -> Vector3:
	return _cab_seat.global_position


func cab_exit_global() -> Vector3:
	return _cab_exit.global_position


func load_kg() -> float:
	return tension_kg


## Called by the world when an operator's input arrives (host only).
func set_operator_input(v: Vector3) -> void:
	_input = v.clamp(Vector3(-1, -1, -1), Vector3(1, 1, 1))
	_input_time = Time.get_ticks_msec()


func attach(body: RigidBody3D) -> void:
	attached = body
	hook.freeze = true
	_hook_collision_layer = hook.collision_layer
	_hook_collision_mask = hook.collision_mask
	hook.collision_layer = 0
	hook.collision_mask = 0


func detach() -> void:
	if attached == null:
		return
	if "rigged" in attached:
		attached.set("rigged", [])
		attached.call("refresh_visuals")
	attached = null
	hook.collision_layer = _hook_collision_layer
	hook.collision_mask = _hook_collision_mask
	if multiplayer.is_server():
		hook.freeze = false
		hook.linear_velocity = Vector3.ZERO


## Host only, every physics tick.
func server_step(delta: float) -> void:
	var inp := Vector3.ZERO
	if operator_id != 0 and Time.get_ticks_msec() - _input_time < INPUT_TIMEOUT_MS:
		inp = _input

	yaw = wrapf(yaw + inp.x * SWING_SPEED * delta, -PI, PI)
	boom_length = clampf(boom_length + inp.y * BOOM_SPEED * delta, BOOM_MIN, BOOM_MAX)

	var reel := inp.z  # +1 hauls in, -1 pays out
	stalled = reel > 0.0 and tension_kg > capacity_kg
	if stalled:
		reel = 0.0
	rope_length = clampf(rope_length - reel * winch_speed * delta, ROPE_MIN, ROPE_MAX)

	_apply_turret()
	_apply_rope()


func _apply_rope() -> void:
	var tip := tip_global()
	var body: RigidBody3D
	var point: Vector3
	var pulls: Array = []
	if attached != null:
		body = attached
		point = attached.call("hook_position_global")
		pulls = attached.call("rig_points_global")
		if pulls.is_empty():
			pulls = [point]
		hook.global_position = point
	else:
		body = hook
		point = hook.global_position + Vector3(0, 0.35, 0)
		pulls = [point]

	tension_kg = 0.0
	var d := point - tip
	var dist := d.length()
	if attached != null and not body.freeze and level_assist and pulls.size() >= 2:
		_hold_level(body)
	if dist <= rope_length or dist < 0.001:
		return
	var dir := d / dist
	var stretch := minf(dist - rope_length, MAX_STRETCH)
	var m := body.mass

	if body.freeze:
		# Stuck in the mud: nothing moves, but the winch can still feel how
		# hard it's pulling.
		tension_kg = ROPE_K_PER_KG * m * stretch / 9.8
		return

	# Damp on the velocity where the slings meet, then share the pull out
	# between the rigged points. Off-centre rigging tips the load over.
	var centre := Vector3.ZERO
	for p in pulls:
		centre += p
	centre /= pulls.size()
	var offset := centre - body.global_position
	var v := body.linear_velocity + body.angular_velocity.cross(offset)
	var f := ROPE_K_PER_KG * m * stretch + ROPE_C_PER_KG * m * v.dot(dir)
	if f <= 0.0:
		return
	for p in pulls:
		body.apply_force(-dir * f / pulls.size(), p - body.global_position)
	tension_kg = f / 9.8


## Spreader bar: nudges the load back toward level and soaks up the wobble.
func _hold_level(body: RigidBody3D) -> void:
	var up := body.global_transform.basis.y.normalized()
	var axis := up.cross(Vector3.UP)
	var m := body.mass
	body.apply_torque(axis * m * 18.0 - body.angular_velocity * m * 5.0)


func _update_slings() -> void:
	var pts: Array = []
	if attached != null and attached.has_method("rig_points_global"):
		pts = attached.call("rig_points_global")
	var top := hook.global_position
	for i in _slings.size():
		if i < pts.size() and pts.size() > 1:
			Build.stretch_between(_slings[i], top, pts[i])
		else:
			_slings[i].visible = false
	_spreader.visible = level_assist and pts.size() >= 2
	if _spreader.visible:
		# bar hangs under the hook, lined up with the two furthest-apart points
		var a: Vector3 = pts[0]
		var b: Vector3 = pts[1]
		for p in pts:
			if p.distance_to(a) > b.distance_to(a):
				b = p
		var across := Vector3(b.x - a.x, 0, b.z - a.z)
		var length := clampf(across.length() * 0.7, 0.6, 3.0)
		var z := across.normalized() if across.length() > 0.01 else Vector3.FORWARD
		var x := Vector3.UP.cross(z).normalized()
		_spreader.global_transform = Transform3D(Basis(x, Vector3.UP, z * length), top - Vector3(0, 0.45, 0))


func _apply_turret() -> void:
	turret.rotation.y = yaw
	_boom_mesh.scale = Vector3(1, 1, boom_length)
	_boom_mesh.position = Vector3(0, MAST_HEIGHT, -boom_length * 0.5)
	_boom_tip.position = Vector3(0, MAST_HEIGHT, -boom_length)
	# ram from low on the mast to a third of the way along the boom
	var a := Vector3(0, MAST_HEIGHT * 0.45, -0.35)
	var b := Vector3(0, MAST_HEIGHT - 0.2, -boom_length * 0.33)
	_ram.position = (a + b) * 0.5
	_ram.scale = Vector3(1, a.distance_to(b), 1)
	_ram.rotation = Vector3(atan2(b.z - a.z, b.y - a.y), 0, 0)


## Clients: take the latest snapshot values (smoothing happens in _process).
var _net_yaw := 0.0
var _net_boom := 8.0


func apply_snapshot(snap_yaw: float, snap_boom: float, snap_rope: float) -> void:
	_net_yaw = snap_yaw
	_net_boom = snap_boom
	rope_length = snap_rope


func _process(delta: float) -> void:
	if not multiplayer.is_server():
		var t := 1.0 - exp(-15.0 * delta)
		yaw = lerp_angle(yaw, _net_yaw, t)
		boom_length = lerpf(boom_length, _net_boom, t)
		_apply_turret()
	Build.stretch_between(_rope_mesh, tip_global(), hook.global_position + Vector3(0, 0.35, 0))
	_update_slings()
