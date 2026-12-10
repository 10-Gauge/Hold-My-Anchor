extends RigidBody3D
## A big buried salvage item: car, piano, safe, vending machine or rowboat.
##
## While buried it's frozen in place and the mud adds "suction" on top of its
## real weight. Digging lowers the suction and eventually uncovers its hook
## point. The crane can only rip it free once suction + weight is under what
## the winch can pull.

signal broke_free

## name, mass, suction, value, collider size, collider y offset, hook point, sink depth, hook point shows at
const KINDS := {
	"car": {"name": "rusty hatchback", "mass": 1200.0, "suction": 4800.0, "value": 600,
		"size": Vector3(1.8, 1.3, 4.1), "center_y": 0.15, "attach": Vector3(0.0, 0.25, -2.1), "sink": 0.4, "expose": 0.6},
	"piano": {"name": "upright piano", "mass": 380.0, "suction": 2600.0, "value": 450,
		"size": Vector3(1.55, 1.3, 0.7), "center_y": 0.0, "attach": Vector3(0.0, 0.72, 0.0), "sink": 0.45, "expose": 0.45},
	"safe": {"name": "ship's safe", "mass": 850.0, "suction": 3200.0, "value": 800,
		"size": Vector3(1.0, 1.1, 1.0), "center_y": 0.0, "attach": Vector3(0.0, 0.62, 0.0), "sink": 0.45, "expose": 0.5},
	"vending": {"name": "vending machine", "mass": 450.0, "suction": 3000.0, "value": 500,
		"size": Vector3(1.0, 1.9, 0.85), "center_y": 0.0, "attach": Vector3(0.0, 1.02, 0.0), "sink": 0.6, "expose": 0.4},
	"rowboat": {"name": "sunken rowboat", "mass": 280.0, "suction": 3600.0, "value": 350,
		"size": Vector3(1.2, 0.75, 3.8), "center_y": 0.0, "attach": Vector3(0.0, 0.3, -1.95), "sink": 0.35, "expose": 0.55},
}

var kind := "car"
var attach_local := Vector3(0.0, 0.25, -2.1)
var dig := 0.0
var buried := true
## false = not in play right now (delivered and waiting for the next tide)
var active := true
var item_name := "rusty hatchback"
var value := 600
var dry_mass := 1200.0
var max_suction := 4800.0
var size := Vector3(1.8, 1.3, 4.1)
var center_y := 0.15
var sink_depth := 0.4
var expose_at := 0.6

var _model: Node3D
var _shape: CollisionShape3D
var _mound: MeshInstance3D
var _ring: MeshInstance3D
var _mud_mat: StandardMaterial3D


func _init() -> void:
	angular_damp = 1.2
	linear_damp = 0.2
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	continuous_cd = true

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.08
	torus.outer_radius = 0.17
	torus.material = Build.mat(Color(1.0, 0.85, 0.2), 0.4)
	_ring.mesh = torus
	_ring.rotation.x = PI / 2.0
	add_child(_ring)

	_mound = MeshInstance3D.new()
	var mound_mesh := SphereMesh.new()
	mound_mesh.radius = 0.5
	mound_mesh.height = 1.0
	mound_mesh.radial_segments = 14
	mound_mesh.rings = 7
	mound_mesh.is_hemisphere = true
	_mud_mat = Build.mat(Color(0.3, 0.22, 0.15), 0.7)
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
	set_kind("car")


func _ready() -> void:
	refresh_visuals()


## Swaps what this item is. Rebuilds the model and collider.
func set_kind(new_kind: String) -> void:
	if not KINDS.has(new_kind):
		new_kind = "car"
	kind = new_kind
	var k: Dictionary = KINDS[kind]
	item_name = k["name"]
	dry_mass = k["mass"]
	mass = dry_mass
	max_suction = k["suction"]
	value = k["value"]
	size = k["size"]
	center_y = k["center_y"]
	attach_local = k["attach"]
	sink_depth = k["sink"]
	expose_at = k["expose"]

	if _model != null:
		_model.queue_free()
	if _shape != null:
		_shape.queue_free()
	match kind:
		"piano": _model = _model_piano()
		"safe": _model = _model_safe()
		"vending": _model = _model_vending()
		"rowboat": _model = _model_rowboat()
		_: _model = _model_car()
	_model.name = "Model"
	add_child(_model)
	_shape = Build.box_shape(size)
	_shape.position = Vector3(0, center_y, 0)
	add_child(_shape)
	_ring.position = attach_local
	refresh_visuals()


func set_active(on: bool) -> void:
	active = on
	visible = on
	_shape.disabled = not on


func bottom_offset() -> float:
	return size.y * 0.5 - center_y


func bury_at(ground_pos: Vector3, yaw: float) -> void:
	buried = true
	dig = 0.0
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	var center := ground_pos + Vector3(0, bottom_offset() - sink_depth, 0)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), center)
	set_active(true)
	refresh_visuals()


func tow_ring_exposed() -> bool:
	return not buried or dig >= expose_at


func suction_kg() -> float:
	return max_suction * (1.0 - dig) if buried else 0.0


func required_pull_kg() -> float:
	return dry_mass + suction_kg()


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
	var h := (size.y * 0.55 + 0.2) * (1.0 - dig)
	_mound.visible = buried and h > 0.02
	if _mound.visible:
		var mud_line := -bottom_offset() + sink_depth
		_mound.scale = Vector3(size.x + 1.2, h * 2.0, size.z + 1.3)
		_mound.position = Vector3(0, mud_line - 0.05, 0)


# --- Models -------------------------------------------------------------------------

func _model_piano() -> Node3D:
	var m := Node3D.new()
	var wood := Color(0.22, 0.12, 0.08)
	var body := Build.box_mesh(Vector3(1.5, 1.2, 0.55), wood, 0.4)
	body.position = Vector3(0, 0.0, 0.05)
	m.add_child(body)
	var lid := Build.box_mesh(Vector3(1.55, 0.06, 0.62), wood.lightened(0.1), 0.35)
	lid.position = Vector3(0, 0.62, 0.05)
	m.add_child(lid)
	var shelf := Build.box_mesh(Vector3(1.45, 0.12, 0.3), wood, 0.4)
	shelf.position = Vector3(0, -0.02, -0.33)
	m.add_child(shelf)
	var keys := Build.box_mesh(Vector3(1.3, 0.04, 0.2), Color(0.95, 0.93, 0.85), 0.3)
	keys.position = Vector3(0, 0.05, -0.37)
	m.add_child(keys)
	for i in 18:
		var black := Build.box_mesh(Vector3(0.035, 0.03, 0.11), Color(0.05, 0.05, 0.05))
		black.position = Vector3(-0.62 + i * 0.073, 0.08, -0.33)
		if i % 7 != 2 and i % 7 != 6:
			m.add_child(black)
	for sx in [-0.65, 0.65]:
		var leg := Build.box_mesh(Vector3(0.1, 0.55, 0.1), wood)
		leg.position = Vector3(sx, -0.35, -0.38)
		m.add_child(leg)
	var crab := Build.sphere_mesh(0.09, Color(0.85, 0.3, 0.2), 8)
	crab.position = Vector3(0.4, 0.68, 0.0)
	crab.scale = Vector3(1.3, 0.6, 1.0)
	m.add_child(crab)
	_add_grime(m, 7)
	return m


func _model_safe() -> Node3D:
	var m := Node3D.new()
	var steel := Color(0.25, 0.3, 0.28)
	var body := Build.box_mesh(Vector3(1.0, 1.1, 1.0), steel, 0.45)
	m.add_child(body)
	var door := Build.box_mesh(Vector3(0.8, 0.85, 0.05), steel.darkened(0.2), 0.4)
	door.position = Vector3(0, 0, -0.51)
	m.add_child(door)
	var dial := Build.cylinder_mesh(0.12, 0.06, Color(0.75, 0.65, 0.35), 12)
	dial.rotation.x = PI / 2
	dial.position = Vector3(0.1, 0.12, -0.55)
	m.add_child(dial)
	var handle := Build.box_mesh(Vector3(0.05, 0.25, 0.06), Color(0.75, 0.65, 0.35))
	handle.position = Vector3(-0.2, -0.05, -0.56)
	m.add_child(handle)
	var label := Label3D.new()
	label.text = "H.M.S. PRUDENCE"
	label.font_size = 28
	label.outline_size = 0
	label.pixel_size = 0.004
	label.modulate = Color(0.85, 0.75, 0.4)
	label.position = Vector3(0, 0.38, -0.54)
	label.rotation.y = PI
	m.add_child(label)
	_add_grime(m, 8)
	return m


func _model_vending() -> Node3D:
	var m := Node3D.new()
	var red := Color(0.75, 0.15, 0.12)
	var body := Build.box_mesh(Vector3(1.0, 1.9, 0.85), red, 0.5)
	m.add_child(body)
	var glass := Build.box_mesh(Vector3(0.6, 1.2, 0.04), Color(0.15, 0.25, 0.3), 0.1)
	glass.position = Vector3(-0.12, 0.2, -0.43)
	m.add_child(glass)
	for row in 4:
		for col in 3:
			var can := Build.cylinder_mesh(0.05, 0.14, [Color(0.9, 0.8, 0.2), Color(0.2, 0.5, 0.85), Color(0.3, 0.7, 0.3)][col], 8)
			can.position = Vector3(-0.3 + col * 0.18, 0.65 - row * 0.3, -0.38)
			m.add_child(can)
	var panel := Build.box_mesh(Vector3(0.22, 0.6, 0.04), Color(0.2, 0.2, 0.22))
	panel.position = Vector3(0.36, 0.3, -0.43)
	m.add_child(panel)
	var slot := Build.box_mesh(Vector3(0.6, 0.15, 0.05), Color(0.1, 0.1, 0.1))
	slot.position = Vector3(-0.12, -0.7, -0.43)
	m.add_child(slot)
	var fizz := Label3D.new()
	fizz.text = "FIZZ"
	fizz.font_size = 64
	fizz.outline_size = 0
	fizz.pixel_size = 0.005
	fizz.modulate = Color(1, 0.95, 0.85)
	fizz.position = Vector3(0, 0.83, -0.44)
	fizz.rotation.y = PI
	m.add_child(fizz)
	_add_grime(m, 8)
	return m


func _model_rowboat() -> Node3D:
	var m := Props.rowboat(Color(0.3, 0.42, 0.36))
	m.position.y = -0.4
	var holder := Node3D.new()
	holder.add_child(m)
	_add_grime(holder, 6)
	return holder


## Barnacles and weed so everything looks like it's been down there a while.
func _add_grime(m: Node3D, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + count
	for i in count:
		var b := Build.sphere_mesh(rng.randf_range(0.03, 0.06), Color(0.85, 0.82, 0.75), 6)
		var side := -1 if rng.randf() < 0.5 else 1
		b.position = Vector3(side * size.x * 0.5, rng.randf_range(-size.y * 0.45, 0.0), rng.randf_range(-size.z * 0.4, size.z * 0.4))
		m.add_child(b)
	for i in count / 2:
		var strand := Build.box_mesh(Vector3(0.05, rng.randf_range(0.25, 0.5), 0.02), Props.SEAWEED)
		strand.position = Vector3(rng.randf_range(-size.x * 0.4, size.x * 0.4), size.y * 0.5 - center_y + 0.05, rng.randf_range(-size.z * 0.4, size.z * 0.4))
		strand.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-1.3, 1.3))
		m.add_child(strand)


func _model_car() -> Node3D:
	# Little hatchback that's been on the seabed for about thirty years.
	var paint := Color(0.36, 0.6, 0.58)
	var rust := Props.RUST
	var model := Node3D.new()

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
	return model
