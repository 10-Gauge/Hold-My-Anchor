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
const BODY_SIZE := Vector3(1.8, 1.3, 4.1)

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

	_build_car_model()

	var shape := Build.box_shape(BODY_SIZE)
	shape.position = Vector3(0, 0.15, 0)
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
	var mound_mesh := SphereMesh.new()
	mound_mesh.radius = 0.5
	mound_mesh.height = 1.0
	mound_mesh.radial_segments = 14
	mound_mesh.rings = 7
	mound_mesh.is_hemisphere = true
	_mud_mat = Build.mat(Color(0.24, 0.18, 0.12), 0.3)
	mound_mesh.material = _mud_mat
	_mound.mesh = mound_mesh
	add_child(_mound)
	# a few lumps so it isn't a perfect dome
	for i in 5:
		var lump := Build.sphere_mesh(0.4, Color(0.27, 0.2, 0.13), 8)
		var a := TAU * i / 5.0
		lump.position = Vector3(cos(a) * 0.38, 0.0, sin(a) * 0.42)
		lump.scale = Vector3(1.0, 0.45, 1.0)
		_mound.add_child(lump)


func _ready() -> void:
	refresh_visuals()


func bury_at(ground_pos: Vector3, yaw: float) -> void:
	buried = true
	dig = 0.0
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	var center := ground_pos + Vector3(0, BODY_SIZE.y * 0.5 - 0.15 - SINK_DEPTH, 0)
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
		var base_y := -(BODY_SIZE.y * 0.5 - 0.15)
		var mud_line := base_y + SINK_DEPTH
		_mound.scale = Vector3(3.0, h * 2.0, 5.4)
		_mound.position = Vector3(0, mud_line - 0.05, 0)


func _build_car_model() -> void:
	# Little hatchback that's been on the seabed for about thirty years.
	var paint := Color(0.36, 0.6, 0.58)
	var rust := Props.RUST
	var model := Node3D.new()
	model.name = "Model"
	model.position = Vector3(0, 0.0, 0)
	add_child(model)

	# side profile, front of the car at -z
	var profile := PackedVector2Array([
		Vector2(-1.98, -0.28), Vector2(1.98, -0.28), Vector2(2.05, 0.05), Vector2(1.95, 0.28),
		Vector2(1.05, 0.4), Vector2(0.38, 0.92), Vector2(-1.35, 0.95), Vector2(-1.95, 0.6),
		Vector2(-2.02, 0.05),
	])
	var body := Build.extrude(profile, 1.7, paint, 0.55)
	body.rotation.y = PI / 2
	model.add_child(body)

	# windows: dark glass inset on the sides, windscreen and rear
	var glass := Color(0.12, 0.18, 0.2)
	var side_win := PackedVector2Array([
		Vector2(0.3, 0.45), Vector2(-1.3, 0.45), Vector2(-1.3, 0.85), Vector2(0.25, 0.85),
	])
	var win := Build.extrude(side_win, 1.74, glass, 0.15)
	win.rotation.y = PI / 2
	model.add_child(win)
	var pillar := Build.box_mesh(Vector3(1.75, 0.42, 0.1), paint)
	pillar.position = Vector3(0, 0.66, 0.45)
	model.add_child(pillar)
	var screen := Build.box_mesh(Vector3(1.5, 0.62, 0.04), glass, 0.15)
	screen.position = Vector3(0, 0.66, -0.72)
	screen.rotation.x = -0.85
	model.add_child(screen)

	# bumpers, lights, grille
	for z in [-2.03, 2.0]:
		var bumper := Build.box_mesh(Vector3(1.78, 0.16, 0.12), Color(0.55, 0.55, 0.55))
		bumper.position = Vector3(0, -0.12, z)
		model.add_child(bumper)
	for sx in [-0.6, 0.6]:
		var lamp := Build.sphere_mesh(0.11, Color(0.95, 0.9, 0.7), 8)
		lamp.position = Vector3(sx, 0.12, -2.0)
		model.add_child(lamp)
		var tail := Build.box_mesh(Vector3(0.25, 0.15, 0.05), Color(0.7, 0.12, 0.1))
		tail.position = Vector3(sx, 0.3, 2.0)
		model.add_child(tail)
	var grille := Build.box_mesh(Vector3(0.7, 0.14, 0.05), Color(0.15, 0.15, 0.15))
	grille.position = Vector3(0, 0.12, -2.04)
	model.add_child(grille)

	# wheels in arches
	for wx in [-0.82, 0.82]:
		for wz in [-1.3, 1.25]:
			var wheel := Build.cylinder_mesh(0.34, 0.24, Color(0.1, 0.1, 0.1), 12)
			wheel.rotation.z = PI / 2
			wheel.position = Vector3(wx, -0.2, wz)
			model.add_child(wheel)
			var hub := Build.cylinder_mesh(0.14, 0.26, Color(0.5, 0.45, 0.4), 8)
			hub.rotation.z = PI / 2
			hub.position = wheel.position
			model.add_child(hub)

	# rust, barnacles and weed: thirty years underwater
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 7:
		var side := -1 if i % 2 == 0 else 1
		var patch := Build.box_mesh(Vector3(0.03, rng.randf_range(0.15, 0.35), rng.randf_range(0.3, 0.8)), rust.darkened(rng.randf() * 0.3))
		patch.position = Vector3(side * 0.86, rng.randf_range(-0.15, 0.25), rng.randf_range(-1.7, 1.7))
		model.add_child(patch)
	var roof_rust := Build.box_mesh(Vector3(0.9, 0.03, 0.8), rust)
	roof_rust.position = Vector3(0.2, 0.95, -0.3)
	model.add_child(roof_rust)
	for i in 18:
		var b := Build.sphere_mesh(rng.randf_range(0.03, 0.06), Color(0.85, 0.82, 0.75), 6)
		var side := -1 if rng.randf() < 0.5 else 1
		b.position = Vector3(side * 0.86, rng.randf_range(-0.25, 0.1), rng.randf_range(-1.9, 1.9))
		model.add_child(b)
	for i in 6:
		var strand := Build.box_mesh(Vector3(0.05, rng.randf_range(0.3, 0.6), 0.02), Props.SEAWEED)
		strand.position = Vector3(rng.randf_range(-0.8, 0.8), 0.75, rng.randf_range(-1.2, 0.3))
		strand.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-1.3, 1.3))
		model.add_child(strand)
