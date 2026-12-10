extends Node3D
## A stranded whale: a rare low-tide surprise. The crew shoves it back down
## the flats into the sea (more pushers, faster it slides) and keeps it wet
## with splashes. Get it into the water and it spouts, sings, and leaves a
## pearl behind. The host runs the rules; clients follow the snapshot.

signal saved

const SEA_Z := -80.0          # past this it's in the water
const PUSH_REACH := 1.2       # how close (to its skin) counts as pushing
const BASE_SPEED := 0.5       # m/s with one sailor shoving
const WET_DRAIN := 1.0 / 70.0 # wetness lost per second
const LENGTH := 7.5

var active := false
var wetness := 1.0
var pushers := 0
var leaving := false  # swimming off after being saved (or the tide came in)

var _model: Node3D
var _tail: Node3D
var _fins: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _mouth: Node3D
var _spout: CPUParticles3D
var _t := 0.0
var _moan_cd := 3.0
var _flop_cd := 4.0
var _leave_t := 0.0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _body: AnimatableBody3D


func _ready() -> void:
	_build_model()
	visible = false
	# solid, so sailors lean on it rather than walking through
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.3
	cap.height = LENGTH
	shape.shape = cap
	shape.rotation.x = PI / 2
	shape.position = Vector3(0, 1.1, -0.3)
	_body.add_child(shape)
	add_child(_body)
	_body.process_mode = Node.PROCESS_MODE_DISABLED


# --- Host rules -----------------------------------------------------------------------

func spawn(at: Vector3) -> void:
	active = true
	leaving = false
	wetness = 1.0
	global_position = Vector3(at.x, 0.0, at.z)
	rotation.y = randf_range(-0.4, 0.4)  # head pointing roughly out to sea
	visible = true
	_body.process_mode = Node.PROCESS_MODE_INHERIT


## players: Dictionary of peer id -> sailor node. Returns true the moment it's saved.
func server_step(delta: float, players: Dictionary) -> bool:
	if not active or leaving:
		return false
	wetness = maxf(wetness - WET_DRAIN * delta, 0.0)
	# anyone up against it and facing it is pushing; it slides away from them
	var push := Vector3.ZERO
	pushers = 0
	for id in players.keys():
		var p: Node3D = players[id]
		var pos := p.global_position
		if _skin_distance(pos) > PUSH_REACH:
			continue
		var to := global_position - pos
		to.y = 0
		var facing := -p.global_transform.basis.z
		facing.y = 0
		if facing.normalized().dot(to.normalized()) > 0.25:
			pushers += 1
			push += to.normalized()
	if pushers > 0:
		var speed := BASE_SPEED * pow(pushers, 1.15) * lerpf(0.45, 1.0, wetness)
		var dir := push.normalized()
		global_position += dir * speed * delta
		# it slowly turns to face the way it's going
		var want := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, want, 1.0 - exp(-0.6 * delta))
	if global_position.z < SEA_Z:
		leaving = true
		_leave_t = 0.0
		return true
	return false


## Splash it with water. Returns the new wetness.
func splash() -> float:
	wetness = minf(wetness + 0.25, 1.0)
	return wetness


## The sea came back before it was pushed out: it floats off on its own.
func release() -> void:
	if active:
		leaving = true
		_leave_t = 0.0


func _skin_distance(pos: Vector3) -> float:
	# distance to a capsule along the body
	var local := to_local(pos)
	local.y = 0
	var along := clampf(local.z, -LENGTH * 0.45, LENGTH * 0.45)
	return Vector2(local.x, local.z - along).length() - 1.3


# --- Snapshot -------------------------------------------------------------------------

func state() -> Array:
	return [active, global_position, rotation.y, wetness, pushers, leaving]


func apply_state(s: Array) -> void:
	var was := active
	active = s[0]
	_net_pos = s[1]
	_net_yaw = s[2]
	wetness = s[3]
	pushers = s[4]
	var now_leaving: bool = s[5]
	if now_leaving and not leaving:
		_leave_t = 0.0
	leaving = now_leaving
	if active and not was:
		global_position = _net_pos
		rotation.y = _net_yaw
	visible = active


# --- Looks and sounds -----------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if not active:
		visible = false
		_body.process_mode = Node.PROCESS_MODE_DISABLED
		return
	visible = true
	_body.process_mode = Node.PROCESS_MODE_DISABLED if leaving else Node.PROCESS_MODE_INHERIT
	if not multiplayer.is_server():
		if not leaving:
			global_position = global_position.lerp(_net_pos, 1.0 - exp(-10.0 * delta))
			rotation.y = lerp_angle(rotation.y, _net_yaw, 1.0 - exp(-10.0 * delta))
	var happy := wetness
	# breathing, and a sad little wobble when it's drying out
	var breathe := 1.0 + sin(_t * 1.4) * 0.025
	_model.scale = Vector3(breathe, 1.0 / breathe, 1.0)
	_model.rotation.z = sin(_t * 0.8) * 0.03
	# tail flops now and then, faster when people are pushing
	_flop_cd -= delta
	var flop := 0.0
	if _flop_cd < 0.6:
		flop = sin((0.6 - _flop_cd) / 0.6 * TAU * 1.5) * 0.5
	if _flop_cd <= 0.0:
		_flop_cd = randf_range(2.0, 5.0) / (1.0 + pushers * 0.5)
		Sfx.play("splash", _tail.global_position, -10.0, 0.2)
	_tail.rotation.x = flop + sin(_t * 2.0) * 0.05
	for i in _fins.size():
		_fins[i].rotation.z = (1 if i == 0 else -1) * (0.3 + sin(_t * 3.0 + i) * 0.15 * (1.0 + pushers))
	# eyebrows: worried when dry, relaxed when wet
	for i in _brows.size():
		_brows[i].rotation.x = (1 if i == 0 else -1) * lerpf(0.5, -0.1, happy)
	_mouth.scale.y = lerpf(-1.0, 1.0, happy)

	_moan_cd -= delta
	if _moan_cd <= 0.0 and not leaving:
		_moan_cd = randf_range(5.0, 10.0)
		Sfx.play("whale", global_position + Vector3(0, 2, 0), -2.0, 0.1)

	if leaving:
		_leave_t += delta
		# swim off out to sea, spouting, then dive
		var fwd := -global_transform.basis.z
		global_position += fwd * 3.0 * delta
		if global_position.z < SEA_Z:
			global_position.y = lerpf(global_position.y, -1.2 - _leave_t * 0.2, 1.0 - exp(-1.0 * delta))
		_spout.emitting = _leave_t < 6.0
		if _leave_t > 14.0:
			active = false
			leaving = false
			visible = false
			_spout.emitting = false


func spout() -> void:
	_spout.emitting = true
	Sfx.play("splash", _spout.global_position, 0.0, 0.0)
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if not leaving:
			_spout.emitting = false)


func _build_model() -> void:
	_model = Node3D.new()
	add_child(_model)
	var skin := Color(0.33, 0.42, 0.52)
	var belly := Color(0.86, 0.85, 0.8)
	# body: big rounded lump, head forward (-z)
	var body := Build.sphere_mesh(1.0, skin, 24)
	body.scale = Vector3(1.55, 1.25, 3.4)
	body.position = Vector3(0, 1.05, 0)
	body.material_override = Build.cel(body.material_override)
	_model.add_child(body)
	var head := Build.sphere_mesh(1.0, skin, 24)
	head.scale = Vector3(1.5, 1.3, 1.6)
	head.position = Vector3(0, 1.15, -2.3)
	head.material_override = Build.cel(head.material_override)
	_model.add_child(head)
	var under := Build.sphere_mesh(1.0, belly, 20)
	under.scale = Vector3(1.35, 0.8, 3.6)
	under.position = Vector3(0, 0.62, -0.6)
	under.material_override = Build.cel(under.material_override)
	_model.add_child(under)
	# grooves on the throat
	for i in 5:
		var groove := Build.box_mesh(Vector3(0.05, 0.03, 2.4), belly.darkened(0.25))
		groove.position = Vector3(-0.6 + i * 0.3, 0.2, -1.6)
		_model.add_child(groove)
	# barnacles
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 18:
		var b := Build.sphere_mesh(rng.randf_range(0.05, 0.11), Color(0.85, 0.83, 0.75), 6)
		var a := rng.randf_range(-1.1, 1.1)
		b.position = Vector3(sin(a) * 1.45, 1.05 + cos(a) * 1.15, rng.randf_range(-2.8, 1.5))
		_model.add_child(b)
	# googly eyes and worried brows
	for sx in [-1, 1]:
		var eye := Build.sphere_mesh(0.22, Color(0.98, 0.97, 0.93), 12)
		eye.position = Vector3(sx * 1.25, 1.25, -2.6)
		eye.material_override = Build.cel(eye.material_override)
		_model.add_child(eye)
		var pupil := Build.sphere_mesh(0.11, Color(0.05, 0.05, 0.05), 8)
		pupil.position = Vector3(sx * 1.43, 1.22, -2.68)
		_model.add_child(pupil)
		var brow_pivot := Node3D.new()
		brow_pivot.position = Vector3(sx * 1.2, 1.55, -2.65)
		_model.add_child(brow_pivot)
		var brow := Build.box_mesh(Vector3(0.12, 0.08, 0.45), skin.darkened(0.5))
		brow_pivot.add_child(brow)
		_brows.append(brow_pivot)
	# mouth: a long line that curves up when it's happy
	_mouth = Node3D.new()
	_mouth.position = Vector3(0, 0.75, -3.35)
	_model.add_child(_mouth)
	for k in 7:
		var x := -0.9 + k * 0.3
		var seg := Build.box_mesh(Vector3(0.32, 0.06, 0.08), Color(0.12, 0.1, 0.12))
		seg.position = Vector3(x, absf(x) * absf(x) * 0.25, 0.0 + absf(x) * 0.25)
		_mouth.add_child(seg)
	# flippers
	for sx in [-1, 1]:
		var fin_pivot := Node3D.new()
		fin_pivot.position = Vector3(sx * 1.35, 0.45, -1.2)
		_model.add_child(fin_pivot)
		var fin := Build.sphere_mesh(1.0, skin.darkened(0.1), 14)
		fin.scale = Vector3(0.9, 0.12, 0.38)
		fin.position = Vector3(sx * 0.7, 0, 0)
		fin.material_override = Build.cel(fin.material_override)
		fin_pivot.add_child(fin)
		_fins.append(fin_pivot)
	# tail and flukes
	_tail = Node3D.new()
	_tail.position = Vector3(0, 1.0, 3.0)
	_model.add_child(_tail)
	var stock := Build.sphere_mesh(1.0, skin, 16)
	stock.scale = Vector3(0.7, 0.65, 1.5)
	stock.position = Vector3(0, 0, 1.0)
	stock.material_override = Build.cel(stock.material_override)
	_tail.add_child(stock)
	for sx in [-1, 1]:
		var fluke := Build.sphere_mesh(1.0, skin.darkened(0.08), 14)
		fluke.scale = Vector3(1.0, 0.1, 0.45)
		fluke.position = Vector3(sx * 0.85, 0.2, 2.3)
		fluke.rotation.y = sx * 0.4
		fluke.material_override = Build.cel(fluke.material_override)
		_tail.add_child(fluke)
	# blowhole spout
	_spout = CPUParticles3D.new()
	_spout.position = Vector3(0, 2.3, -1.6)
	_spout.amount = 60
	_spout.lifetime = 1.4
	_spout.direction = Vector3.UP
	_spout.spread = 12.0
	_spout.initial_velocity_min = 6.0
	_spout.initial_velocity_max = 9.0
	_spout.gravity = Vector3(0, -9, 0)
	_spout.scale_amount_min = 0.6
	_spout.scale_amount_max = 1.4
	var drop := SphereMesh.new()
	drop.radius = 0.12
	drop.height = 0.24
	drop.radial_segments = 6
	drop.rings = 3
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.85, 0.93, 1.0, 0.75)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.roughness = 0.1
	drop.material = dm
	_spout.mesh = drop
	_spout.emitting = false
	add_child(_spout)
