class_name ShopItems
## The stock on display at Harbour Supply Co. One model per upgrade track,
## built to sit on top of a display stand (origin at the bottom centre).

const RigBin := preload("res://scripts/art/rig_bin.gd")

static func model(id: String, tier: int = 1) -> Node3D:
	# modelled display pieces, one per tier; fall back to a lower tier's, then
	# to the built one
	for t in range(tier, 0, -1):
		var custom := Props.custom_model("shop_%s_%d" % [id, t])
		if custom != null:
			return custom
	match id:
		"bag": return _bag()
		"shovel": return _shovel()
		"winch": return _winch()
		"crane": return _cable_spool()
		"counterweight": return _counterweight(tier)
		"tide": return _book("TIDE TABLES", Color(0.2, 0.35, 0.55))
		"magnet": return _magnet()
		"luck": return _horseshoe()
		"sonar": return _sonar_buoy()
		"drone": return _drone()
		"rig": return _slings()
		"barge": return _plans()
		"boat": return _boat(tier)
		"shells": return _shells()
		"tank": return _jerrycan()
		"engine": return _propeller()
		"excavator": return _excavator()
		"bin": return _bin(tier)
		"spare_sling": return _spare_sling()
		"spare_cable": return _spare_reel()
	return _book("???", Color(0.4, 0.4, 0.4))


## The boat on offer as a builder's model on a little cradle: the dinghy, then
## the fishing boat, then the barge.
static func _boat(tier: int) -> Node3D:
	var m := Node3D.new()
	var boat: Node3D = null
	match tier:
		1: boat = Vessels.dinghy()
		2: boat = Vessels.fishing_boat()
		_: boat = Props.custom_model("barge_hull")
	if boat == null:
		boat = Vessels.fishing_boat()
	# shrink it to fit the stand, keel on the cradle
	var box := _bounds(boat, Transform3D())
	var size := 0.62 / maxf(box.size.z, box.size.x)
	var model := Node3D.new()
	model.add_child(boat)
	boat.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z)
	model.scale = Vector3.ONE * size
	model.position.y = 0.07
	model.rotation.y = 0.55
	m.add_child(model)
	# two chocks under her
	for z in [-0.16, 0.16]:
		var chock := Build.box_mesh(Vector3(0.05, 0.07, 0.04), Props.WOOD_DARK)
		chock.position = Vector3(0, 0.035, 0).rotated(Vector3.UP, 0.55) + Vector3(0, 0, z).rotated(Vector3.UP, 0.55)
		chock.rotation.y = 0.55
		chock.scale.x = box.size.x * size * 18.0
		m.add_child(chock)
	return m


## The box round every mesh under a node, in that node's own space.
static func _bounds(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var here := xf * (n as Node3D).transform if n is Node3D else xf
	if n is VisualInstance3D:
		var b := here * (n as VisualInstance3D).get_aabb()
		out = b
		first = false
	for c in n.get_children():
		var b := _bounds(c, here)
		if b.size == Vector3.ZERO:
			continue
		out = b if first else out.merge(b)
		first = false
	return out


## The deck locker in miniature, with more in it the bigger the one on offer.
static func _bin(tier: int) -> Node3D:
	var m := Node3D.new()
	var bin := RigBin.new()
	bin.set_contents(mini(tier * 2, RigBin.MAX_SLINGS), mini(tier, RigBin.MAX_REELS), 0, 0)
	bin.scale = Vector3.ONE * 0.58
	bin.rotation.y = PI  # its front is -z, the stand's is +z
	m.add_child(bin)
	return m


## One sling, coiled and tagged, the way it goes in the bin.
static func _spare_sling() -> Node3D:
	var m := Node3D.new()
	for k in 3:
		var turn := Build.torus_mesh(0.14 - k * 0.03, 0.22 - k * 0.035, Color(0.45, 0.45, 0.47), 16)
		turn.material_override = Build.mat(Color(0.45, 0.45, 0.47), 0.45, 0.7)
		turn.position.y = 0.04 + k * 0.05
		turn.scale.y = 0.8
		m.add_child(turn)
	var hook := Build.torus_mesh(0.035, 0.07, Color(1.0, 0.76, 0.08), 10)
	hook.position = Vector3(0.1, 0.2, 0.04)
	hook.rotation = Vector3(0.5, 0, 0.3)
	m.add_child(hook)
	var tag := Build.box_mesh(Vector3(0.1, 0.004, 0.06), Props.WHITE_PAINT)
	tag.position = Vector3(-0.2, 0.05, 0.14)
	tag.rotation.y = 0.5
	m.add_child(tag)
	return m


## A small reel of hoist cable chocked on the stand.
static func _spare_reel() -> Node3D:
	var m := Node3D.new()
	for sx in [-0.15, 0.15]:
		var flange := Build.cylinder_mesh(0.24, 0.035, Props.WOOD, 16)
		flange.rotation.z = PI / 2
		flange.position = Vector3(sx, 0.24, 0)
		m.add_child(flange)
	var cable := Build.cylinder_mesh(0.18, 0.27, Color(0.5, 0.5, 0.52), 16)
	cable.material_override = Build.mat(Color(0.5, 0.5, 0.52), 0.35, 0.8, Build.Pattern.ROPE)
	cable.rotation.z = PI / 2
	cable.position.y = 0.24
	m.add_child(cable)
	for sz in [-0.2, 0.2]:
		var chock := Build.box_mesh(Vector3(0.36, 0.06, 0.08), Props.WOOD_DARK)
		chock.position = Vector3(0, 0.03, sz)
		m.add_child(chock)
	return m


static func _excavator() -> Node3D:
	var m := Node3D.new()
	var digger: Node3D = load("res://scripts/excavator.gd").display_model()
	digger.scale = Vector3.ONE * 0.24
	digger.rotation.y = 0.5
	m.add_child(digger)
	return m


static func _bag() -> Node3D:
	var m := Node3D.new()
	var canvas := Color(0.55, 0.45, 0.3)
	var body := Build.capsule_mesh(0.22, 0.7, canvas)
	body.rotation.z = PI / 2
	body.position.y = 0.22
	m.add_child(Build.with_pattern(body, Build.Pattern.FABRIC))
	var strap := Build.torus_mesh(0.2, 0.24, Color(0.3, 0.2, 0.12), 16)
	strap.rotation.x = PI / 2
	strap.position.y = 0.42
	strap.scale = Vector3(1.0, 1.0, 0.6)
	m.add_child(strap)
	for sx in [-0.3, 0.3]:
		var cap := Build.cylinder_mesh(0.2, 0.03, canvas.darkened(0.3), 12)
		cap.rotation.z = PI / 2
		cap.position = Vector3(sx, 0.22, 0)
		m.add_child(cap)
	return m


static func _shovel() -> Node3D:
	var m := Node3D.new()
	var s := Props.shovel()
	s.rotation = Vector3(0, 0, 0.35)
	s.position = Vector3(0.1, 0.0, 0)
	m.add_child(s)
	var stand := Build.box_mesh(Vector3(0.5, 0.04, 0.3), Props.WOOD_DARK)
	m.add_child(stand)
	return m


static func _winch() -> Node3D:
	var m := Node3D.new()
	var frame := Color(0.25, 0.3, 0.32)
	for sx in [-0.25, 0.25]:
		var plate := Build.box_mesh(Vector3(0.05, 0.42, 0.36), frame)
		plate.position = Vector3(sx, 0.21, 0)
		m.add_child(plate)
	var drum := Build.cylinder_mesh(0.13, 0.45, Color(0.35, 0.33, 0.3), 16)
	drum.rotation.z = PI / 2
	drum.position.y = 0.26
	m.add_child(drum)
	for k in 5:
		var wrap := Build.torus_mesh(0.12, 0.155, Color(0.15, 0.13, 0.1), 16)
		wrap.rotation.z = PI / 2
		wrap.position = Vector3(-0.16 + k * 0.08, 0.26, 0)
		m.add_child(wrap)
	var gear := Build.cylinder_mesh(0.17, 0.04, Color(0.75, 0.6, 0.3), 12)
	gear.rotation.z = PI / 2
	gear.position = Vector3(0.3, 0.26, 0)
	m.add_child(gear)
	var crank := Build.box_mesh(Vector3(0.03, 0.22, 0.03), Color(0.8, 0.1, 0.08))
	crank.position = Vector3(0.34, 0.36, 0)
	m.add_child(crank)
	return m


## Cast-iron slabs on a pallet, one more for each tier on offer.
static func _counterweight(tier: int) -> Node3D:
	var m := Node3D.new()
	var pallet := Build.box_mesh(Vector3(0.62, 0.05, 0.5), Props.WOOD)
	pallet.position.y = 0.025
	m.add_child(pallet)
	var iron := Color(0.2, 0.2, 0.22)
	var n := clampi(tier, 1, 3)
	for i in n:
		var slab := Build.box_mesh(Vector3(0.52, 0.13, 0.4), iron, 0.6)
		slab.position = Vector3(0, 0.12 + i * 0.15, 0)
		slab.rotation.y = 0.06 * (i % 2)
		m.add_child(slab)
		var rim := Build.box_mesh(Vector3(0.44, 0.02, 0.32), iron.lightened(0.07), 0.7)
		rim.position = slab.position + Vector3(0, 0.07, 0)
		m.add_child(rim)
	var top := 0.12 + (n - 1) * 0.15 + 0.08
	for sx: float in [-0.16, 0.16]:
		var lug := Build.torus_mesh(0.018, 0.04, Color(0.12, 0.12, 0.13), 10)
		lug.rotation.x = PI / 2
		lug.position = Vector3(sx, top + 0.03, 0)
		m.add_child(lug)
	for i in 5:
		var chev := Build.box_mesh(Vector3(0.09, 0.05, 0.01), Color(0.98, 0.78, 0.15) if i % 2 == 0 else Color(0.08, 0.08, 0.08))
		chev.position = Vector3(-0.18 + i * 0.09, 0.12, 0.203)
		m.add_child(chev)
	return m


static func _cable_spool() -> Node3D:
	var m := Node3D.new()
	for sx in [-0.2, 0.2]:
		var flange := Build.cylinder_mesh(0.3, 0.04, Props.WOOD, 16)
		flange.rotation.z = PI / 2
		flange.position = Vector3(sx, 0.3, 0)
		m.add_child(flange)
	var cable := Build.cylinder_mesh(0.22, 0.36, Color(0.5, 0.5, 0.52), 16)
	cable.material_override = Build.mat(Color(0.5, 0.5, 0.52), 0.35, 0.8, Build.Pattern.ROPE)
	cable.rotation.z = PI / 2
	cable.position.y = 0.3
	m.add_child(cable)
	var ram := Build.cylinder_mesh(0.05, 0.5, Color(0.8, 0.8, 0.82), 10)
	ram.position = Vector3(0, 0.25, 0.32)
	ram.rotation.x = 0.3
	m.add_child(ram)
	return m


static func _book(title: String, cover: Color) -> Node3D:
	var m := Node3D.new()
	var book := Build.box_mesh(Vector3(0.36, 0.08, 0.48), cover)
	book.position.y = 0.04
	m.add_child(book)
	var pages := Build.box_mesh(Vector3(0.34, 0.065, 0.47), Color(0.92, 0.88, 0.75))
	pages.position = Vector3(0.012, 0.04, 0)
	m.add_child(pages)
	var stand := Build.box_mesh(Vector3(0.3, 0.3, 0.04), Props.WOOD_DARK)
	stand.position = Vector3(0, 0.2, 0.18)
	stand.rotation.x = -0.3
	m.add_child(stand)
	var chart := Build.box_mesh(Vector3(0.34, 0.26, 0.01), Color(0.9, 0.85, 0.7))
	chart.position = Vector3(0, 0.22, 0.155)
	chart.rotation.x = -0.3
	m.add_child(chart)
	var label := Label3D.new()
	label.text = title
	label.font_size = 26
	label.outline_size = 0
	label.modulate = Color(0.25, 0.15, 0.07)
	label.pixel_size = 0.0035
	label.position = Vector3(0, 0.24, 0.145)
	label.rotation = Vector3(-0.3, PI, 0)
	m.add_child(label)
	return m


static func _magnet() -> Node3D:
	var m := Node3D.new()
	var red := Color(0.85, 0.12, 0.1)
	var arc := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.1
	t.outer_radius = 0.2
	arc.mesh = t
	arc.material_override = Build.mat(red, 0.4, 0.3)
	arc.rotation.x = PI / 2
	arc.position.y = 0.4
	m.add_child(arc)
	for sx in [-0.15, 0.15]:
		var leg := Build.box_mesh(Vector3(0.1, 0.22, 0.1), red)
		leg.position = Vector3(sx, 0.2, 0)
		m.add_child(leg)
		var tip := Build.box_mesh(Vector3(0.105, 0.08, 0.105), Color(0.85, 0.85, 0.88))
		tip.position = Vector3(sx, 0.05, 0)
		m.add_child(tip)
	var handle := Build.cylinder_mesh(0.025, 0.6, Props.WOOD, 8)
	handle.position = Vector3(0, 0.75, 0)
	m.add_child(handle)
	return m


static func _horseshoe() -> Node3D:
	var m := Node3D.new()
	var gold := Build.mat(Color(0.95, 0.76, 0.28), 0.35, 0.8)
	var shoe := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.12
	t.outer_radius = 0.19
	shoe.mesh = t
	shoe.material_override = gold
	shoe.rotation.x = PI / 2
	shoe.position.y = 0.32
	m.add_child(shoe)
	var gap := Build.box_mesh(Vector3(0.14, 0.12, 0.1), Props.WOOD_DARK)
	gap.position = Vector3(0, 0.15, 0)
	m.add_child(gap)  # the open end sits in a little wooden block
	var foot := Build.capsule_mesh(0.05, 0.22, Color(0.95, 0.93, 0.88))
	foot.position = Vector3(0.24, 0.12, 0.05)
	foot.rotation.z = 0.6
	m.add_child(foot)
	return m


static func _sonar_buoy() -> Node3D:
	return Kit.make("res://models/polyhaven/ocean_buoy/ocean_buoy.gltf", 0.95, Kit.HEIGHT)


static func _drone() -> Node3D:
	var custom := Props.custom_model("drone_orange")
	if custom != null:
		(custom.get_child(0) as Node3D).position.y = 0.3
		return custom
	var m := Node3D.new()
	var body := Build.box_mesh(Vector3(0.3, 0.12, 0.3), Color(0.95, 0.7, 0.15))
	body.position.y = 0.3
	m.add_child(body)
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4
		var arm := Build.box_mesh(Vector3(0.36, 0.03, 0.04), Color(0.2, 0.2, 0.22))
		arm.position = Vector3(cos(a) * 0.2, 0.34, sin(a) * 0.2)
		arm.rotation.y = -a
		m.add_child(arm)
		var rotor := Build.cylinder_mesh(0.12, 0.01, Color(0.15, 0.15, 0.15), 12)
		rotor.position = Vector3(cos(a) * 0.36, 0.37, sin(a) * 0.36)
		m.add_child(rotor)
	var bucket := Build.cylinder_mesh(0.1, 0.14, Color(0.6, 0.6, 0.62), 10, 0.13)
	bucket.position.y = 0.15
	m.add_child(bucket)
	return m


static func _slings() -> Node3D:
	var m := Node3D.new()
	var ring := Build.torus_mesh(0.06, 0.1, Color(0.75, 0.6, 0.2), 12)
	ring.rotation.x = PI / 2
	ring.position.y = 0.62
	m.add_child(ring)
	for k in 4:
		var a := TAU * k / 4.0
		var foot := Vector3(cos(a) * 0.24, 0.05, sin(a) * 0.24)
		var top := Vector3(0, 0.56, 0)
		var n := 6
		for i in n:
			var p := top.lerp(foot, (i + 0.5) / n)
			var link := Build.torus_mesh(0.018, 0.04, Color(0.45, 0.45, 0.47), 8)
			link.position = p
			link.rotation = Vector3(PI / 2 if i % 2 == 0 else 0.0, a, 0)
			m.add_child(link)
		var hook := Build.torus_mesh(0.03, 0.055, Color(1.0, 0.76, 0.08), 10)
		hook.position = foot
		m.add_child(hook)
	return m


static func _plans() -> Node3D:
	var m := Node3D.new()
	var sheet := Build.box_mesh(Vector3(0.6, 0.01, 0.42), Color(0.2, 0.35, 0.65))
	sheet.position.y = 0.02
	m.add_child(sheet)
	for k in 4:
		var line := Build.box_mesh(Vector3(0.5 - k * 0.08, 0.012, 0.01), Color(0.9, 0.92, 0.95))
		line.position = Vector3(0, 0.025, -0.12 + k * 0.08)
		m.add_child(line)
	var roll := Build.cylinder_mesh(0.05, 0.44, Color(0.2, 0.35, 0.65), 12)
	roll.rotation.x = PI / 2
	roll.position = Vector3(0.32, 0.05, 0)
	m.add_child(roll)
	var hull := Build.box_mesh(Vector3(0.3, 0.08, 0.14), Color(0.62, 0.2, 0.14))
	hull.position = Vector3(-0.05, 0.08, 0.05)
	m.add_child(hull)
	return m


## An open cardboard box of red shotgun shells.
static func _shells() -> Node3D:
	var n := Node3D.new()
	var box := Build.box_mesh(Vector3(0.4, 0.14, 0.26), Color(0.75, 0.62, 0.4))
	box.position.y = 0.07
	n.add_child(box)
	var lid := Build.box_mesh(Vector3(0.4, 0.02, 0.26), Color(0.8, 0.2, 0.15))
	lid.position = Vector3(0, 0.2, 0.18)
	lid.rotation.x = -1.1
	n.add_child(lid)
	for row in 3:
		for col in 6:
			var shell := Build.cylinder_mesh(0.022, 0.1, Color(0.85, 0.15, 0.12), 8)
			shell.position = Vector3(-0.15 + col * 0.06, 0.17, -0.07 + row * 0.07)
			n.add_child(shell)
			var cap := Build.cylinder_mesh(0.024, 0.025, Color(0.85, 0.7, 0.3), 8)
			cap.position = shell.position + Vector3(0, -0.04, 0)
			n.add_child(cap)
	for k in 3:
		var loose := Build.cylinder_mesh(0.022, 0.1, Color(0.85, 0.15, 0.12), 8)
		loose.rotation = Vector3(0, k * 0.8, PI / 2)
		loose.position = Vector3(0.28 + k * 0.03, 0.025, -0.1 + k * 0.09)
		n.add_child(loose)
	return n



static func _jerrycan() -> Node3D:
	return Kit.make("res://models/polyhaven/metal_jerrycan/metal_jerrycan.gltf", 0.5, Kit.HEIGHT)


## A bronze three-bladed prop on its shaft.
static func _propeller() -> Node3D:
	var root := Node3D.new()
	var bronze := Build.mat(Color(0.72, 0.5, 0.25), 0.35, 0.85)
	var hub := Build.cylinder_mesh(0.07, 0.14, Color(0.72, 0.5, 0.25), 12)
	hub.material_override = bronze
	hub.rotation.x = PI / 2
	hub.position.y = 0.28
	root.add_child(hub)
	var shaft := Build.cylinder_mesh(0.025, 0.35, Color(0.6, 0.6, 0.62), 8)
	shaft.material_override = Build.mat(Color(0.6, 0.6, 0.62), 0.3, 0.9)
	shaft.rotation.x = PI / 2
	shaft.position = Vector3(0, 0.28, -0.22)
	root.add_child(shaft)
	for k in 3:
		var arm := Node3D.new()
		arm.position.y = 0.28
		arm.rotation.z = k * TAU / 3.0
		root.add_child(arm)
		var blade := Build.box_mesh(Vector3(0.11, 0.2, 0.02), Color(0.72, 0.5, 0.25))
		blade.material_override = bronze
		blade.position.y = 0.13
		blade.rotation = Vector3(0.0, 0.45, 0.15)
		arm.add_child(blade)
	var stand := Build.box_mesh(Vector3(0.12, 0.16, 0.12), Color(0.3, 0.22, 0.15))
	stand.position.y = 0.08
	root.add_child(stand)
	return root
