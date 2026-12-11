class_name LandmarkModels
## Built stand-ins for the one-off pieces of old Saltmere, used until the
## modelled versions (models/custom/landmark_<kind>.glb) are in. Each one
## fills the salvage box it's given, centred on the origin.

const STONE := Color(0.62, 0.6, 0.54)
const STONE_DARK := Color(0.44, 0.43, 0.39)
const BRONZE := Color(0.5, 0.36, 0.18)
const VERDIGRIS := Color(0.32, 0.5, 0.42)
const STEEL := Color(0.36, 0.38, 0.38)
const IRON := Color(0.12, 0.12, 0.12)
const ENAMEL := Color(0.9, 0.87, 0.76)
const PAINT_GREEN := Color(0.18, 0.36, 0.26)
const PAINT_CREAM := Color(0.88, 0.83, 0.66)
const MUD := Color(0.3, 0.24, 0.17)


static func make(kind: String, size: Vector3) -> Node3D:
	var m: Node3D
	match kind:
		"clock": m = _clock(size)
		"statue": m = _statue(size)
		"vault": m = _vault(size)
		"bandstand": m = _bandstand(size)
		"bell": m = _bell(size)
		_: m = Node3D.new()
	_barnacles(m, size, hash(kind))
	return m


static func _metal(mi: MeshInstance3D, color: Color, rough: float = 0.5, metal: float = 0.6) -> MeshInstance3D:
	mi.material_override = Build.mat(color, rough, metal)
	return mi


## The face off the old town clock, lying on its back: a carved stone surround,
## an enamel dial with Roman hour marks, and the hands stuck at a quarter to.
static func _clock(size: Vector3) -> Node3D:
	var m := Node3D.new()
	var r := size.x * 0.5 - 0.05
	var h := size.y
	var surround := Build.cylinder_mesh(r, h * 0.8, STONE, 32)
	surround.position.y = -h * 0.1
	m.add_child(surround)
	var lip := Build.torus_mesh(r - 0.12, r + 0.02, STONE_DARK, 32)
	lip.position.y = h * 0.3
	m.add_child(lip)
	var dial := Build.cylinder_mesh(r - 0.16, 0.06, ENAMEL, 32)
	dial.position.y = h * 0.3
	m.add_child(dial)
	var ring := Build.torus_mesh(r - 0.26, r - 0.2, IRON, 32)
	ring.position.y = h * 0.34
	m.add_child(ring)
	for i in 12:
		var a := TAU * i / 12.0
		var tick := Build.box_mesh(Vector3(0.05 if i % 3 != 0 else 0.1, 0.02, 0.24), IRON)
		tick.position = Vector3(sin(a) * (r - 0.42), h * 0.34, -cos(a) * (r - 0.42))
		tick.rotation.y = -a
		m.add_child(tick)
	# a quarter to high water: minute hand on the nine, hour hand just short of twelve
	var minute := _metal(Build.box_mesh(Vector3(0.08, 0.03, r * 0.82), IRON), IRON, 0.4, 0.8)
	minute.position = Vector3(-r * 0.36, h * 0.37, 0)
	minute.rotation.y = PI / 2
	m.add_child(minute)
	var hour := _metal(Build.box_mesh(Vector3(0.12, 0.03, r * 0.55), IRON), IRON, 0.4, 0.8)
	hour.rotation.y = -0.13
	hour.position = Vector3(sin(-0.13) * -r * 0.25, h * 0.39, -cos(0.13) * r * 0.25)
	m.add_child(hour)
	var boss := Build.cylinder_mesh(0.1, 0.08, BRONZE, 12)
	boss.position.y = h * 0.41
	m.add_child(boss)
	# the mud hasn't let go of one side yet
	var smear := Build.sphere_mesh(0.7, MUD, 12)
	smear.scale = Vector3(1.4, 0.18, 0.8)
	smear.position = Vector3(r * 0.45, h * 0.33, r * 0.3)
	m.add_child(smear)
	return m


## Mayor Horace Gullet in bronze, twice life size, fallen on his back with his
## arm still pointing out to sea. Top hat, a waistcoat straining at the buttons.
static func _statue(size: Vector3) -> Node3D:
	var m := Node3D.new()
	var bronze := Build.mat(VERDIGRIS, 0.55, 0.45)
	var add := func(mi: MeshInstance3D, pos: Vector3, rot: Vector3) -> void:
		mi.material_override = bronze
		mi.position = pos
		mi.rotation = rot
		m.add_child(mi)
	var low := -size.y * 0.5
	# the plinth he came off, still bolted to his feet
	var plinth := Build.box_mesh(Vector3(1.3, 1.0, 0.75), STONE)
	plinth.position = Vector3(0, 0.0, -size.z * 0.5 + 0.38)
	m.add_child(plinth)
	var plaque := _metal(Build.box_mesh(Vector3(0.6, 0.3, 0.03), BRONZE), BRONZE)
	plaque.position = Vector3(0, 0.1, -size.z * 0.5 + 0.38)
	plaque.position.y = 0.51
	plaque.rotation.x = -PI / 2
	m.add_child(plaque)
	# lying along +z, face up (+y)
	for sx in [-0.2, 0.2]:
		add.call(Build.capsule_mesh(0.16, 1.1, VERDIGRIS), Vector3(sx, low + 0.3, -1.05), Vector3(PI / 2, 0, 0))
	add.call(Build.capsule_mesh(0.42, 1.3, VERDIGRIS), Vector3(0, low + 0.48, 0.05), Vector3(PI / 2, 0, 0))
	var belly := Build.sphere_mesh(0.42, VERDIGRIS, 16)
	add.call(belly, Vector3(0, low + 0.68, -0.05), Vector3.ZERO)
	belly.scale = Vector3(1.0, 0.85, 1.15)
	for k in 4:
		var button := _metal(Build.sphere_mesh(0.04, BRONZE, 6), BRONZE)
		button.position = Vector3(0, low + 1.04, -0.35 + k * 0.2)
		m.add_child(button)
	# coat tails, shoulders, head with mutton chops, top hat
	add.call(Build.box_mesh(Vector3(0.95, 0.12, 0.55), VERDIGRIS), Vector3(0, low + 0.12, -0.55), Vector3.ZERO)
	add.call(Build.sphere_mesh(0.26, VERDIGRIS, 14), Vector3(0, low + 0.5, 1.0), Vector3.ZERO)
	for sx in [-0.17, 0.17]:
		add.call(Build.sphere_mesh(0.1, VERDIGRIS, 8), Vector3(sx, low + 0.46, 0.98), Vector3.ZERO)
	add.call(Build.cylinder_mesh(0.22, 0.42, VERDIGRIS, 14), Vector3(0, low + 0.5, 1.45), Vector3(PI / 2, 0, 0))
	add.call(Build.cylinder_mesh(0.32, 0.04, VERDIGRIS, 14), Vector3(0, low + 0.5, 1.25), Vector3(PI / 2, 0, 0))
	# the pointing arm, straight up out of the mud now, and the hand on the hip
	add.call(Build.capsule_mesh(0.11, 0.95, VERDIGRIS), Vector3(0.46, low + 0.95, 0.55), Vector3(0.0, 0.0, -0.25))
	add.call(Build.capsule_mesh(0.04, 0.2, VERDIGRIS), Vector3(0.58, low + 1.45, 0.55), Vector3(0, 0, -0.25))
	add.call(Build.capsule_mesh(0.1, 0.6, VERDIGRIS), Vector3(-0.5, low + 0.45, 0.35), Vector3(PI / 2, 0, 0.6))
	# a gull's opinion, still on the hat
	var splat := Build.sphere_mesh(0.09, Color(0.95, 0.95, 0.92), 8)
	splat.scale = Vector3(1.4, 0.4, 1.0)
	splat.position = Vector3(0.05, low + 0.73, 1.62)
	m.add_child(splat)
	return m


## The bank's round vault door, flat on its back: a thick steel plug, a ring of
## bolts, the hinge block and a big spoked wheel to spin.
static func _vault(size: Vector3) -> Node3D:
	var m := Node3D.new()
	var r := size.x * 0.5 - 0.08
	var h := size.y
	m.add_child(_metal(Build.cylinder_mesh(r, h * 0.7, STEEL, 32), STEEL, 0.45, 0.75))
	var step := _metal(Build.cylinder_mesh(r * 0.82, h * 0.2, STEEL.lightened(0.08), 32), STEEL, 0.4, 0.8)
	step.position.y = h * 0.42
	m.add_child(step)
	for i in 16:
		var a := TAU * i / 16.0
		var bolt := _metal(Build.cylinder_mesh(0.07, h * 0.78, STEEL.darkened(0.2), 10), STEEL, 0.35, 0.85)
		bolt.rotation.z = PI / 2
		bolt.rotation.y = -a
		bolt.position = Vector3(cos(a) * (r + 0.02), -h * 0.05, sin(a) * (r + 0.02))
		bolt.scale = Vector3(1, 0.25, 1)
		m.add_child(bolt)
	var hinge := _metal(Build.box_mesh(Vector3(0.35, h * 0.8, 0.9), STEEL.darkened(0.15)), STEEL, 0.5, 0.7)
	hinge.position = Vector3(-r - 0.05, 0, 0)
	m.add_child(hinge)
	var hub := _metal(Build.cylinder_mesh(0.16, 0.25, BRONZE, 14), BRONZE, 0.35, 0.9)
	hub.position.y = h * 0.6
	m.add_child(hub)
	var wheel := _metal(Build.torus_mesh(0.5, 0.58, BRONZE, 24), BRONZE, 0.35, 0.9)
	wheel.position.y = h * 0.66
	m.add_child(wheel)
	for i in 4:
		var spoke := _metal(Build.box_mesh(Vector3(1.1, 0.05, 0.06), BRONZE), BRONZE, 0.35, 0.9)
		spoke.position.y = h * 0.66
		spoke.rotation.y = PI * i / 4.0
		m.add_child(spoke)
	var dial := _metal(Build.cylinder_mesh(0.14, 0.06, ENAMEL, 16), ENAMEL, 0.4, 0.2)
	dial.position = Vector3(r * 0.5, h * 0.54, -r * 0.4)
	m.add_child(dial)
	var label := Label3D.new()
	label.text = "BANK OF SALTMERE"
	label.font_size = 48
	label.pixel_size = 0.004
	label.outline_size = 0
	label.modulate = Color(0.85, 0.7, 0.35)
	label.rotation.x = -PI / 2
	label.position = Vector3(0, h * 0.53, r * 0.6)
	m.add_child(label)
	return m


## The bandstand's roof, lifted off its posts: green tin over a cream frieze,
## scalloped trim round the eaves and a little lyre weathervane.
static func _bandstand(size: Vector3) -> Node3D:
	var m := Node3D.new()
	var h := size.y
	var eave_r := size.x * 0.5
	var roof := Build.cylinder_mesh(eave_r, h * 0.62, PAINT_GREEN, 8, 0.18)
	roof.scale = Vector3(1.0, 1.0, size.z / size.x)
	roof.position.y = h * 0.04
	m.add_child(roof)
	var frieze := Build.cylinder_mesh(eave_r * 0.98, h * 0.2, PAINT_CREAM, 8)
	frieze.scale = roof.scale
	frieze.position.y = -h * 0.36
	m.add_child(frieze)
	for i in 24:
		var a := TAU * i / 24.0
		var scallop := Build.sphere_mesh(0.12, PAINT_CREAM, 6)
		scallop.scale = Vector3(1.0, 0.7, 0.4)
		scallop.position = Vector3(sin(a) * eave_r * 0.97, -h * 0.47, cos(a) * eave_r * 0.97 * size.z / size.x)
		scallop.rotation.y = a
		m.add_child(scallop)
	# stubs of the iron posts it sat on
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var post := _metal(Build.cylinder_mesh(0.06, 0.3, IRON, 8), IRON, 0.5, 0.7)
		post.position = Vector3(sin(a) * eave_r * 0.82, -h * 0.5, cos(a) * eave_r * 0.82 * size.z / size.x)
		m.add_child(post)
	var finial := _metal(Build.cylinder_mesh(0.04, 0.5, BRONZE, 8), BRONZE, 0.4, 0.8)
	finial.position.y = h * 0.55
	m.add_child(finial)
	var lyre := _metal(Build.torus_mesh(0.12, 0.16, BRONZE, 12), BRONZE, 0.4, 0.8)
	lyre.rotation.x = PI / 2
	lyre.position.y = h * 0.72
	m.add_child(lyre)
	return m


## The Saltmere Bell on its side, mouth towards +z: bronze gone green in
## streaks, the crown loops at -z, and Agnes's page still tied to the clapper.
static func _bell(size: Vector3) -> Node3D:
	var m := Node3D.new()
	var body := Node3D.new()
	body.rotation.x = PI / 2  # bell axis along z, crown at -z
	m.add_child(body)
	var bronze := Build.mat(BRONZE, 0.4, 0.8)
	var green := Build.mat(VERDIGRIS, 0.7, 0.3)
	var lip_r := size.x * 0.5 - 0.02
	var length := size.z - 0.5
	var waist := Build.cylinder_mesh(lip_r * 0.62, length * 0.7, BRONZE, 28, lip_r * 0.55)
	waist.material_override = bronze
	waist.position.y = -length * 0.1
	body.add_child(waist)
	var flare := Build.cylinder_mesh(lip_r, length * 0.32, BRONZE, 28, lip_r * 0.66)
	flare.material_override = bronze
	flare.rotation.x = PI
	flare.position.y = length * 0.32
	body.add_child(flare)
	var lip := Build.torus_mesh(lip_r - 0.1, lip_r + 0.02, BRONZE, 28)
	lip.material_override = bronze
	lip.position.y = length * 0.47
	body.add_child(lip)
	var shoulder := Build.dome_mesh(lip_r * 0.56, 0.35, BRONZE, 24)
	shoulder.material_override = bronze
	shoulder.rotation.x = PI
	shoulder.position.y = -length * 0.45
	body.add_child(shoulder)
	for k in 3:
		var band := Build.torus_mesh(lip_r * (0.57 + k * 0.03) - 0.03, lip_r * (0.57 + k * 0.03) + 0.02, BRONZE, 28)
		band.material_override = green
		band.position.y = -length * 0.3 + k * 0.12
		body.add_child(band)
	for sx in [-0.16, 0.16]:
		var loop := Build.torus_mesh(0.14, 0.22, BRONZE, 12)
		loop.material_override = bronze
		loop.rotation.z = PI / 2
		loop.position = Vector3(sx, -length * 0.5 - 0.15, 0)
		body.add_child(loop)
	# verdigris streaks down the upper side
	for i in 6:
		var streak := Build.box_mesh(Vector3(0.14, 0.02, length * 0.55), VERDIGRIS)
		streak.material_override = green
		var a := -0.9 + i * 0.36
		streak.position = Vector3(sin(a) * lip_r * 0.64, cos(a) * lip_r * 0.64, 0.05)
		streak.rotation.z = -a
		m.add_child(streak)
	# the clapper hanging out of the mouth, with a rolled-up page tied on
	var clapper := Build.sphere_mesh(0.24, IRON, 12)
	clapper.position = Vector3(0, -size.y * 0.5 + 0.35, size.z * 0.5 - 0.25)
	m.add_child(clapper)
	var page := Build.cylinder_mesh(0.05, 0.3, Color(0.86, 0.8, 0.64), 8)
	page.rotation.z = PI / 2
	page.position = clapper.position + Vector3(0, 0.25, 0.05)
	m.add_child(page)
	var string := Build.box_mesh(Vector3(0.012, 0.012, 0.31), Props.ROPE)
	string.position = page.position
	string.rotation.y = PI / 2
	m.add_child(string)
	return m


## Barnacles and weed, so nothing comes out of the mud looking new.
static func _barnacles(m: Node3D, size: Vector3, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 18:
		var b := Build.sphere_mesh(rng.randf_range(0.03, 0.065), Color(0.86, 0.83, 0.76), 6)
		b.position = Vector3(rng.randf_range(-0.45, 0.45) * size.x, rng.randf_range(-0.5, 0.1) * size.y, rng.randf_range(-0.45, 0.45) * size.z)
		m.add_child(b)
	for i in 7:
		var strand := Build.box_mesh(Vector3(0.05, rng.randf_range(0.25, 0.55), 0.02), Props.SEAWEED)
		strand.position = Vector3(rng.randf_range(-0.4, 0.4) * size.x, size.y * 0.45, rng.randf_range(-0.4, 0.4) * size.z)
		strand.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-1.3, 1.3))
		m.add_child(strand)
