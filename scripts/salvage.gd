extends RigidBody3D
## A big buried salvage item (the prototype's sunken car).
##
## While buried it's frozen in place and the mud adds "suction" on top of its
## real weight. Digging lowers the suction and eventually uncovers the tow
## ring. The crane can only rip it free once suction + weight is under what
## the winch can pull.

signal broke_free

const DRY_MASS_KG := 1200.0
const MAX_SUCTION_KG := 4800.0
const TOW_RING_EXPOSED_AT := 0.6  # dig fraction
const SINK_DEPTH := 0.4           # how far the body sits under the mud line
const BODY_SIZE := Vector3(1.8, 1.2, 4.0)

## Where the crane hook clips on, in local space. Off-center on purpose so
## the car hangs nose-up and swings around like an idiot.
var attach_local := Vector3(0.0, 0.25, -2.1)
var dig := 0.0
var buried := true
var item_name := "rusty hatchback"

var _mound: MeshInstance3D
var _ring: MeshInstance3D
var _mud_mat: StandardMaterial3D


func _init() -> void:
	mass = DRY_MASS_KG
	angular_damp = 1.2
	linear_damp = 0.2
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	continuous_cd = true

	var paint := Color(0.33, 0.55, 0.55)
	var rust := Color(0.5, 0.3, 0.18)
	var lower := Build.box_mesh(Vector3(1.8, 0.7, 4.0), paint)
	lower.position = Vector3(0, -0.05, 0)
	add_child(lower)
	var cabin := Build.box_mesh(Vector3(1.6, 0.55, 2.0), paint.darkened(0.15))
	cabin.position = Vector3(0, 0.55, 0.3)
	add_child(cabin)
	var patch := Build.box_mesh(Vector3(0.9, 0.05, 1.2), rust)
	patch.position = Vector3(0.2, 0.31, -1.2)
	add_child(patch)
	for wx in [-0.85, 0.85]:
		for wz in [-1.3, 1.3]:
			var wheel := Build.cylinder_mesh(0.38, 0.3, Color(0.12, 0.12, 0.12))
			wheel.rotation.z = PI / 2.0
			wheel.position = Vector3(wx, -0.4, wz)
			add_child(wheel)

	var shape := Build.box_shape(BODY_SIZE)
	shape.position = Vector3(0, 0.1, 0)
	add_child(shape)

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.08
	torus.outer_radius = 0.17
	torus.material = Build.mat(Color(1.0, 0.85, 0.2), 0.4)
	_ring.mesh = torus
	_ring.rotation.x = PI / 2.0
	_ring.position = attach_local
	add_child(_ring)

	_mound = MeshInstance3D.new()
	var mound_mesh := BoxMesh.new()
	mound_mesh.size = Vector3(1, 1, 1)
	_mud_mat = Build.mat(Color(0.3, 0.22, 0.14), 1.0)
	mound_mesh.material = _mud_mat
	_mound.mesh = mound_mesh
	add_child(_mound)


func _ready() -> void:
	refresh_visuals()


func bury_at(ground_pos: Vector3, yaw: float) -> void:
	buried = true
	dig = 0.0
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	var center := ground_pos + Vector3(0, BODY_SIZE.y * 0.5 - 0.1 - SINK_DEPTH, 0)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), center)
	refresh_visuals()


func tow_ring_exposed() -> bool:
	return not buried or dig >= TOW_RING_EXPOSED_AT


func suction_kg() -> float:
	return MAX_SUCTION_KG * (1.0 - dig) if buried else 0.0


func required_pull_kg() -> float:
	return DRY_MASS_KG + suction_kg()


func attach_point_global() -> Vector3:
	return to_global(attach_local)


## Host only. Returns true if this shovelful did anything.
func add_dig(amount: float) -> bool:
	if not buried or dig >= 1.0:
		return false
	dig = minf(dig + amount, 1.0)
	refresh_visuals()
	return true


## Host only.
func break_free() -> void:
	if not buried:
		return
	buried = false
	freeze = false
	# a little hop so it unsticks from the mud collider instead of grinding
	linear_velocity = Vector3(0, 1.2, 0)
	refresh_visuals()
	broke_free.emit()


func refresh_visuals() -> void:
	_ring.visible = tow_ring_exposed()
	var h := 0.9 * (1.0 - dig)
	_mound.visible = buried and h > 0.02
	if _mound.visible:
		# mound sits on the mud line, which is SINK_DEPTH above the car's base
		var base_y := -(BODY_SIZE.y * 0.5 - 0.1)
		var mud_line := base_y + SINK_DEPTH
		_mound.scale = Vector3(2.6, h, 4.8)
		_mound.position = Vector3(0, mud_line + h * 0.5 - 0.05, 0)
