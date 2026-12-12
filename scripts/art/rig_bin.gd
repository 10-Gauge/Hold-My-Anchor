extends Node3D
## The rigging bin on deck: a steel gear locker on timber skids with its lid
## propped back against the rail. Spare slings sit coiled in one end and
## spare hoist cable reels in the other, one of each for every one aboard, so
## a glance tells the crew what they've got. Purely visual: the host keeps
## count.
##
## Local space: 1.4 wide along x, 0.62 deep, front at -z, origin bottom centre.
## models/custom/rig_bin.glb replaces the box and lid if it's there (open
## top, same size); the coils, reels and chalk tally are still put in by this.

const SIZE := Vector3(1.4, 0.62, 0.62)  # with the skids, lid shut
const SKID := 0.06
const WALL := 0.035
const LID_OPEN := 1.78  # just past upright, leaning on the rail behind
const MAX_SLINGS := 12
const MAX_REELS := 6
const SLING_SHELF := 0.2  # the slings sit on a false floor, or the front wall hides them
const PAINT := Color(0.2, 0.31, 0.3)
const STEEL := Color(0.3, 0.3, 0.32)
const CHAIN := Color(0.45, 0.45, 0.47)
const HOOK_YELLOW := Color(1.0, 0.76, 0.08)

var _slings := 0
var _cables := 0
var _used := 0
var _capacity := 0
var _coils: Array[Node3D] = []
var _reels: Array[Node3D] = []
var _lid: Node3D
var _tally: Label3D
var _rattle_t := 0.0


func _ready() -> void:
	var floor_y := SKID + WALL
	var custom := Props.custom_model("rig_bin")
	if custom != null:
		add_child(custom)
	else:
		_build_box()
	_build_contents(floor_y)
	# chalked on the inside of the lid, or on a slate at the back of a model
	_tally = Label3D.new()
	_tally.font_size = 40
	_tally.outline_size = 6
	_tally.pixel_size = 0.0028
	_tally.modulate = Color(0.95, 0.93, 0.85)
	_tally.double_sided = false
	if _lid != null:
		# faces out of the lid's underside, reading the right way up when it's open
		_tally.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)), Vector3(0, -0.012, -SIZE.z * 0.5))
		_lid.add_child(_tally)
	else:
		# on the slate inside the model's propped lid
		_tally.position = Vector3(0, 0.92, 0.35)
		_tally.rotation.y = PI
		add_child(_tally)
	_show()
	set_process(false)


func _build_box() -> void:
	var w := SIZE.x
	var d := SIZE.z
	var h := SIZE.y - SKID - 0.04  # walls, under the lid
	var paint := Build.mat(PAINT, 0.6, 0.35, Build.Pattern.PAINTED_METAL)
	var rusty := Build.mat(STEEL, 0.5, 0.4, Build.Pattern.RUST)
	var timber := Build.mat(Props.WOOD_DARK, 0.85, 0.0, Build.Pattern.WOOD)
	# two skids keep it off the wet deck
	for sx in [-0.45, 0.45]:
		var skid := Build.box_mesh(Vector3(0.12, SKID, d + 0.06), Props.WOOD_DARK)
		skid.material_override = timber
		skid.position = Vector3(sx, SKID * 0.5, 0)
		add_child(skid)
	var floor_mesh := Build.box_mesh(Vector3(w, WALL, d), PAINT.darkened(0.3))
	floor_mesh.position.y = SKID + WALL * 0.5
	add_child(floor_mesh)
	var wall_y := SKID + h * 0.5
	for side: Array in [[Vector3(0, wall_y, -d * 0.5 + WALL * 0.5), Vector3(w, h, WALL)], [Vector3(0, wall_y, d * 0.5 - WALL * 0.5), Vector3(w, h, WALL)],
			[Vector3(w * 0.5 - WALL * 0.5, wall_y, 0), Vector3(WALL, h, d)], [Vector3(-w * 0.5 + WALL * 0.5, wall_y, 0), Vector3(WALL, h, d)]]:
		var wall := Build.box_mesh(side[1], PAINT)
		wall.material_override = paint
		wall.position = side[0]
		add_child(wall)
	# angle iron up the corners and round the rim, gone rusty where the paint's chipped
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var angle := Build.box_mesh(Vector3(0.07, h + 0.01, 0.07), STEEL)
			angle.material_override = rusty
			angle.position = Vector3(cx * (w * 0.5 - 0.02), wall_y, cz * (d * 0.5 - 0.02))
			add_child(angle)
	var rim_y := SKID + h - 0.02
	for strip: Array in [[Vector3(0, rim_y, -d * 0.5 - 0.008), Vector3(w + 0.03, 0.05, 0.02)], [Vector3(0, rim_y, d * 0.5 + 0.008), Vector3(w + 0.03, 0.05, 0.02)],
			[Vector3(w * 0.5 + 0.008, rim_y, 0), Vector3(0.02, 0.05, d + 0.03)], [Vector3(-w * 0.5 - 0.008, rim_y, 0), Vector3(0.02, 0.05, d + 0.03)]]:
		var band := Build.box_mesh(strip[1], STEEL)
		band.material_override = rusty
		band.position = strip[0]
		add_child(band)
	# a divider between the slings and the reels
	var divider := Build.box_mesh(Vector3(0.02, h * 0.55, d - WALL * 2.0), PAINT.darkened(0.15))
	divider.position = Vector3(0.0, SKID + WALL + h * 0.275, 0)
	add_child(divider)
	# carrying handles on the ends, hasp on the front
	for sx in [-1, 1]:
		var handle := Build.torus_mesh(0.035, 0.065, STEEL, 10)
		handle.material_override = rusty
		handle.position = Vector3(sx * (w * 0.5 + 0.025), SKID + h * 0.62, 0)
		handle.rotation.z = PI / 2
		add_child(handle)
	var hasp := Build.box_mesh(Vector3(0.09, 0.12, 0.025), STEEL)
	hasp.material_override = rusty
	hasp.position = Vector3(0, SKID + h - 0.09, -d * 0.5 - 0.015)
	add_child(hasp)
	var staple := Build.torus_mesh(0.012, 0.03, Color(0.8, 0.6, 0.25), 8)
	staple.position = hasp.position + Vector3(0, -0.02, -0.02)
	add_child(staple)
	# stencilled on the front, and on the inboard end for anyone coming along the rail
	var label := Label3D.new()
	label.text = "RIGGING"
	label.font_size = 64
	label.pixel_size = 0.004
	label.outline_size = 0
	label.modulate = Color(0.95, 0.9, 0.75, 0.9)
	label.position = Vector3(0, SKID + h * 0.42, -d * 0.5 - 0.004)
	label.rotation.y = PI
	add_child(label)
	for sx in [-1, 1]:
		var end_label := label.duplicate() as Label3D
		end_label.font_size = 30
		end_label.position = Vector3(sx * (w * 0.5 + 0.004), SKID + h * 0.3, 0)
		end_label.rotation.y = sx * PI / 2
		add_child(end_label)

	# plank lid on two strap hinges along the back edge
	_lid = Node3D.new()
	_lid.name = "Lid"
	_lid.position = Vector3(0, SKID + h, d * 0.5)
	_lid.rotation.x = LID_OPEN
	add_child(_lid)
	for i in 4:
		var plank := Build.box_mesh(Vector3(w + 0.04, 0.035, (d + 0.03) / 4.0 - 0.008), Props.WOOD)
		plank.material_override = Build.mat(Props.WOOD, 0.85, 0.0, Build.Pattern.WOOD)
		plank.position = Vector3(0, 0.018, -(d + 0.03) * (i + 0.5) / 4.0)
		_lid.add_child(plank)
	for sx in [-0.45, 0.45]:
		var strap := Build.box_mesh(Vector3(0.06, 0.012, d * 0.8), STEEL)
		strap.material_override = rusty
		strap.position = Vector3(sx, 0.042, -d * 0.42)
		_lid.add_child(strap)
		var knuckle := Build.cylinder_mesh(0.022, 0.12, STEEL, 8)
		knuckle.material_override = rusty
		knuckle.rotation.z = PI / 2
		knuckle.position = Vector3(sx, SKID + h + 0.005, d * 0.5 + 0.012)
		add_child(knuckle)
	var lip := Build.box_mesh(Vector3(w + 0.05, 0.05, 0.02), STEEL)
	lip.material_override = rusty
	lip.position = Vector3(0, 0.0, -d - 0.025)
	_lid.add_child(lip)


## Every sling and reel the bin could ever hold, hidden until it's aboard.
func _build_contents(floor_y: float) -> void:
	var stock := Node3D.new()
	stock.name = "Stock"
	add_child(stock)
	var shelf := Build.box_mesh(Vector3(SIZE.x * 0.5 - WALL - 0.01, SLING_SHELF, SIZE.z - WALL * 2.0), Props.WOOD_DARK)
	shelf.position = Vector3(-(SIZE.x * 0.5 - WALL + 0.01) * 0.5, floor_y + SLING_SHELF * 0.5, 0)
	stock.add_child(shelf)
	var piles := [Vector2(-0.5, -0.13), Vector2(-0.21, 0.13), Vector2(-0.5, 0.13), Vector2(-0.21, -0.13)]
	for i in MAX_SLINGS:
		var at: Vector2 = piles[i % piles.size()]
		var coil := _sling_coil()
		coil.position = Vector3(at.x, floor_y + SLING_SHELF + 0.03 + (i / piles.size()) * 0.075, at.y)
		coil.rotation.y = i * 1.3
		coil.visible = false
		stock.add_child(coil)
		_coils.append(coil)
	var beds := [Vector3(0.2, 0.15, -0.13), Vector3(0.5, 0.15, 0.13), Vector3(0.5, 0.15, -0.13), Vector3(0.2, 0.15, 0.13),
		Vector3(0.35, 0.41, -0.13), Vector3(0.35, 0.41, 0.13)]
	for i in MAX_REELS:
		var reel := _cable_reel()
		reel.position = beds[i] + Vector3(0, floor_y, 0)
		reel.rotation.z = i * 0.9
		reel.visible = false
		stock.add_child(reel)
		_reels.append(reel)


## A chain sling flaked down in a coil, its hook lying on top.
func _sling_coil() -> Node3D:
	var made := Props.custom_model("sling_coil")
	if made != null:
		made.position.y = -0.02
		var holder := Node3D.new()
		holder.add_child(made)
		return holder
	var n := Node3D.new()
	var chain := Build.mat(CHAIN, 0.45, 0.7)
	for k in 2:
		var turn := Build.torus_mesh(0.07 - k * 0.025, 0.125 - k * 0.03, CHAIN, 14)
		turn.material_override = chain
		turn.position.y = k * 0.03
		turn.scale.y = 0.8
		n.add_child(turn)
	var hook := Build.torus_mesh(0.022, 0.045, HOOK_YELLOW, 10)
	hook.position = Vector3(0.05, 0.05, 0.02)
	hook.rotation = Vector3(0.3, 0, 0.2)
	n.add_child(hook)
	return n


## A small wooden reel of hoist cable, lying on its side with the axle along z.
func _cable_reel() -> Node3D:
	var made := Props.custom_model("cable_reel")
	if made != null:
		return made
	var n := Node3D.new()
	for sz in [-0.095, 0.095]:
		var flange := Build.cylinder_mesh(0.145, 0.025, Props.WOOD, 14)
		flange.rotation.x = PI / 2
		flange.position.z = sz
		n.add_child(flange)
	var cable := Build.cylinder_mesh(0.105, 0.165, Color(0.5, 0.5, 0.52), 14)
	cable.material_override = Build.mat(Color(0.5, 0.5, 0.52), 0.35, 0.8, Build.Pattern.ROPE)
	cable.rotation.x = PI / 2
	n.add_child(cable)
	var hub := Build.cylinder_mesh(0.03, 0.23, STEEL, 8)
	hub.rotation.x = PI / 2
	n.add_child(hub)
	return n


## What's aboard, how many spaces that takes up and how many the bin has.
func set_contents(slings: int, cables: int, used: int, capacity: int) -> void:
	_slings = maxi(slings, 0)
	_cables = maxi(cables, 0)
	_used = maxi(used, 0)
	_capacity = maxi(capacity, 0)
	if is_inside_tree():
		_show()


func _show() -> void:
	for i in _coils.size():
		_coils[i].visible = i < _slings
	for i in _reels.size():
		_reels[i].visible = i < _cables
	if _tally == null:
		return
	if _capacity <= 0:
		_tally.text = ""
		return
	_tally.text = "SLINGS  %d\nCABLE  %d\n%d of %d full" % [_slings, _cables, _used, _capacity]


## Somebody's been in it: the lid jumps.
func rattle() -> void:
	_rattle_t = 0.45
	set_process(true)


func _process(delta: float) -> void:
	_rattle_t -= delta
	if _lid != null:
		_lid.rotation.x = LID_OPEN - absf(sin(_rattle_t * 22.0)) * 0.22 * maxf(_rattle_t, 0.0) / 0.45
	if _rattle_t <= 0.0:
		set_process(false)
