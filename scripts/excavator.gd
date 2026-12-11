extends Node3D
## The mini excavator: a little tracked digger that lives on the heavy-lift
## deck. Someone climbs in, drives it off the bow ramp at low tide and scoops
## out big salvage far faster than shovels. The host drives it (from the
## operator's input) and everyone else follows the snapshot.
##
## Local space: forward is +z. Feet (track bottoms) at y = 0.

const DECK_Y := 2.0
const SPEED := 2.4          # m/s on the tracks
const TURN := 1.0           # rad/s, spinning on the spot
const REACH := 4.6          # how far from the bucket tip it can dig into salvage
const SCOOP_TIME := 1.2     # one full scoop: reach, curl, lift, dump
const SCOOP_RADIUS := 1.15  # one bucketful out of the mud: a bowl this wide...
const SCOOP_DEPTH := 0.55   # ...and this deep in the middle (a spade's about 0.55 x 0.3)
const RAMP_X := 3.0         # the bow ramp sits off to starboard, clear of the drop zone
const RAMP_LEN := 6.2
const RAMP_HALF_W := 1.45
const RAMP_DROP := 2.05     # deck down to the mud
const MAX_RANGE := 70.0     # how far it may wander from the barge

var world: Node
var owned := false
var operator_id := 0
var yaw := 0.0
var scoop_t := 0.0          # 0 idle, otherwise 0..1 through a scoop
var ramp_k := 0.0           # bow ramp: 0 up, 1 down

var deck_half_x := 5.0
var deck_min_z := -8.0
var deck_max_z := 8.0       # bow edge, moves with the deck extension

var _input := Vector2.ZERO  # x turn, y drive
var _model: Node3D
var _house: Node3D          # the upper works, which slews to face the work
var _boom: Node3D
var _stick: Node3D
var _bucket: Node3D
var _ramp: Node3D
var _ramp_body: StaticBody3D
var _gate: Node3D
var _gate_body: StaticBody3D
var _gate_state := -1
var _bodies: Array[AnimatableBody3D] = []
var _tracks_mat: StandardMaterial3D
var _track_scroll := 0.0
var _dug_this_scoop := false
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _has_net := false
var _engine: AudioStreamPlayer3D

const CUSTOM_MODEL := "res://models/custom/excavator.glb"
const YELLOW := Color(0.98, 0.72, 0.12)
const DARK := Color(0.16, 0.15, 0.15)
const STEEL := Color(0.45, 0.46, 0.47)


func _ready() -> void:
	_build_model()
	_build_ramp()
	# tracks and upper works, but not the arm: that's always on the go
	_bodies = [
		Solid.moving(self, Solid.hulls(Solid.faces(_model, true, ["House", "Boom"]))),
		Solid.moving(_house, Solid.hulls(Solid.faces(_house, false, ["Boom"]), Vector3i(1, 2, 1))),
	]
	_set_bodies(false)
	visible = false


# --- Model ------------------------------------------------------------------------------

func _build_model() -> void:
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	if _build_custom_model():
		return
	var yellow := Build.mat(YELLOW, 0.5, 0.15, Build.Pattern.PAINTED_METAL)
	var dark := Build.mat(DARK, 0.7, 0.3)
	var steel := Build.mat(STEEL, 0.4, 0.8)

	# undercarriage: two rounded track frames with pads and rollers
	_tracks_mat = StandardMaterial3D.new()
	_tracks_mat.albedo_color = Color(0.12, 0.12, 0.12)
	_tracks_mat.roughness = 0.85
	var tex := _track_texture()
	_tracks_mat.albedo_texture = tex
	_tracks_mat.uv1_scale = Vector3(1, 6, 1)
	for sx in [-1, 1]:
		var side := Node3D.new()
		side.position = Vector3(sx * 0.62, 0.0, 0)
		_model.add_child(side)
		var belt := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.26
		cap.height = 2.3
		belt.mesh = cap
		belt.material_override = _tracks_mat
		belt.rotation.x = PI / 2
		belt.scale = Vector3(1.05, 1.0, 1.0)
		belt.position.y = 0.26
		side.add_child(belt)
		var frame := Build.box_mesh(Vector3(0.36, 0.22, 1.7), DARK)
		frame.material_override = dark
		frame.position.y = 0.27
		frame.position.x = sx * 0.04
		side.add_child(frame)
		for k in 4:
			var roller := Build.cylinder_mesh(0.09, 0.4, STEEL, 10)
			roller.material_override = steel
			roller.rotation.z = PI / 2
			roller.position = Vector3(0, 0.12, -0.75 + k * 0.5)
			side.add_child(roller)
		for z in [-1.0, 1.0]:
			var idler := Build.cylinder_mesh(0.2, 0.42, STEEL, 14)
			idler.material_override = steel
			idler.rotation.z = PI / 2
			idler.position = Vector3(0, 0.26, z)
			side.add_child(idler)
	var carbody := Build.box_mesh(Vector3(0.95, 0.26, 1.3), DARK)
	carbody.material_override = dark
	carbody.position.y = 0.42
	_model.add_child(carbody)
	# dozer blade at the back
	var blade := Build.box_mesh(Vector3(1.7, 0.36, 0.1), YELLOW)
	blade.material_override = yellow
	blade.position = Vector3(0, 0.28, -1.32)
	blade.rotation.x = 0.15
	_model.add_child(blade)

	# upper works on a slew ring
	_house = Node3D.new()
	_house.name = "House"
	_house.position.y = 0.58
	_model.add_child(_house)
	var ring := Build.cylinder_mesh(0.5, 0.1, DARK, 20)
	ring.material_override = dark
	_house.add_child(ring)
	var deck := Build.box_mesh(Vector3(1.45, 0.42, 1.75), YELLOW)
	deck.material_override = yellow
	deck.position = Vector3(0, 0.26, -0.12)
	_house.add_child(deck)
	var weight := Build.cylinder_mesh(0.42, 1.45, YELLOW, 18)
	weight.material_override = yellow
	weight.rotation.z = PI / 2
	weight.scale = Vector3(1.0, 1.0, 0.75)
	weight.position = Vector3(0, 0.32, -0.95)
	_house.add_child(weight)
	var engine := Build.box_mesh(Vector3(0.62, 0.38, 0.75), YELLOW.darkened(0.05))
	engine.material_override = yellow
	engine.position = Vector3(0.36, 0.64, -0.5)
	_house.add_child(engine)
	for k in 4:
		var louvre := Build.box_mesh(Vector3(0.5, 0.025, 0.05), DARK)
		louvre.position = Vector3(0.36, 0.84, -0.75 + k * 0.12)
		_house.add_child(louvre)
	var stack := Build.cylinder_mesh(0.04, 0.4, DARK, 8)
	stack.position = Vector3(0.55, 1.0, -0.62)
	_house.add_child(stack)
	# the cab: rounded roof, glass all round, a seat you can see from outside
	var cab := Node3D.new()
	cab.position = Vector3(-0.32, 0.47, 0.1)
	_house.add_child(cab)
	var glass := Build.box_mesh(Vector3(0.74, 0.95, 0.9), Color(0.6, 0.8, 0.9))
	glass.material_override = Build.glass(Color(0.6, 0.8, 0.9, 0.3))
	glass.position.y = 0.48
	cab.add_child(glass)
	for px in [-0.36, 0.36]:
		for pz in [-0.43, 0.43]:
			var post := Build.box_mesh(Vector3(0.06, 0.95, 0.06), YELLOW)
			post.material_override = yellow
			post.position = Vector3(px, 0.48, pz)
			cab.add_child(post)
	var roof := Build.box_mesh(Vector3(0.84, 0.08, 1.0), YELLOW)
	roof.material_override = yellow
	roof.position.y = 0.98
	cab.add_child(roof)
	var roof_cap := Build.cylinder_mesh(0.42, 0.84, YELLOW, 16)
	roof_cap.material_override = yellow
	roof_cap.rotation.z = PI / 2
	roof_cap.scale = Vector3(1, 1, 0.12)
	roof_cap.position.y = 1.02
	cab.add_child(roof_cap)
	var beacon := Build.sphere_mesh(0.07, Color(1.0, 0.55, 0.1), 10)
	beacon.material_override = Build.emissive(Color(1.0, 0.55, 0.1), 2.5)
	beacon.position = Vector3(0.25, 1.1, -0.3)
	cab.add_child(beacon)
	var seat := Build.box_mesh(Vector3(0.4, 0.12, 0.4), DARK)
	seat.position = Vector3(0, 0.2, -0.1)
	cab.add_child(seat)
	var seat_back := Build.box_mesh(Vector3(0.4, 0.45, 0.1), DARK)
	seat_back.position = Vector3(0, 0.45, -0.28)
	cab.add_child(seat_back)
	for sx in [-1, 1]:
		var lever := Build.cylinder_mesh(0.015, 0.3, DARK, 6)
		lever.position = Vector3(sx * 0.2, 0.35, 0.12)
		lever.rotation.x = 0.3
		cab.add_child(lever)
		var knob := Build.sphere_mesh(0.035, Color(0.85, 0.2, 0.15), 8)
		knob.position = Vector3(sx * 0.2, 0.5, 0.16)
		cab.add_child(knob)
	var label := Label3D.new()
	label.text = "LITTLE DIGGER"
	label.font_size = 40
	label.outline_size = 8
	label.pixel_size = 0.004
	label.position = Vector3(0.735, 0.3, -0.3)
	label.rotation.y = PI / 2
	_house.add_child(label)

	# boom, stick and bucket off the front right of the house
	_boom = Node3D.new()
	_boom.name = "Boom"
	_boom.position = Vector3(0.3, 0.42, 0.75)
	_house.add_child(_boom)
	var boom_a := Build.box_mesh(Vector3(0.2, 0.26, 1.2), YELLOW)
	boom_a.material_override = yellow
	boom_a.position = Vector3(0, 0.35, 0.5)
	boom_a.rotation.x = -0.6
	_boom.add_child(boom_a)
	var boom_b := Build.box_mesh(Vector3(0.2, 0.24, 1.1), YELLOW)
	boom_b.material_override = yellow
	boom_b.position = Vector3(0, 0.65, 1.38)
	boom_b.rotation.x = 0.35
	_boom.add_child(boom_b)
	var ram := Build.cylinder_mesh(0.05, 0.9, STEEL, 8)
	ram.material_override = steel
	ram.position = Vector3(0, 0.12, 0.55)
	ram.rotation.x = PI / 2 - 0.85
	_boom.add_child(ram)
	_stick = Node3D.new()
	_stick.position = Vector3(0, 0.45, 1.9)
	_boom.add_child(_stick)
	var stick_mesh := Build.box_mesh(Vector3(0.16, 0.2, 1.15), YELLOW)
	stick_mesh.material_override = yellow
	stick_mesh.position = Vector3(0, -0.1, 0.5)
	stick_mesh.rotation.x = 0.9
	_stick.add_child(stick_mesh)
	var pin := Build.cylinder_mesh(0.07, 0.26, STEEL, 10)
	pin.material_override = steel
	pin.rotation.z = PI / 2
	_stick.add_child(pin)
	_bucket = Node3D.new()
	_bucket.position = Vector3(0, -0.55, 0.85)
	_stick.add_child(_bucket)
	var scoop := Build.cylinder_mesh(0.28, 0.5, DARK, 14)
	scoop.material_override = dark
	scoop.rotation.z = PI / 2
	scoop.scale = Vector3(1.0, 1.0, 0.8)
	scoop.position = Vector3(0, -0.1, 0.12)
	_bucket.add_child(scoop)
	for k in 4:
		var tooth := Build.cylinder_mesh(0.035, 0.12, STEEL, 6, 0.005)
		tooth.material_override = steel
		tooth.rotation.x = PI / 2 + 0.6
		tooth.position = Vector3(-0.18 + k * 0.12, -0.32, 0.28)
		_bucket.add_child(tooth)
	var mud := Build.sphere_mesh(0.2, Color(0.33, 0.25, 0.17), 10)
	mud.name = "BucketMud"
	mud.scale = Vector3(1.1, 0.6, 0.9)
	mud.position = Vector3(0, -0.02, 0.12)
	mud.visible = false
	_bucket.add_child(mud)
	_pose_arm(0.0)


## The proper modelled digger, if it's there. Same pivots and rest pose as the
## built one, so the arm animation carries straight over.
func _build_custom_model() -> bool:
	if not ResourceLoader.exists(CUSTOM_MODEL):
		return false
	var ps := load(CUSTOM_MODEL) as PackedScene
	if ps == null:
		return false
	var inst := ps.instantiate() as Node3D
	_model.add_child(inst)
	_house = inst.find_child("House", true, false) as Node3D
	_boom = inst.find_child("Boom", true, false) as Node3D
	_stick = inst.find_child("Stick", true, false) as Node3D
	_bucket = inst.find_child("Bucket", true, false) as Node3D
	if _house == null or _boom == null or _stick == null or _bucket == null:
		push_warning("Excavator model is missing a moving part")
		inst.queue_free()
		_house = null
		_boom = null
		return false
	# the tracks are baked into the model; this just keeps the scroll harmless
	_tracks_mat = StandardMaterial3D.new()
	var mud := Build.sphere_mesh(0.2, Color(0.33, 0.25, 0.17), 10)
	mud.name = "BucketMud"
	mud.scale = Vector3(1.1, 0.6, 0.9)
	mud.position = Vector3(0, -0.02, 0.12)
	mud.visible = false
	_bucket.add_child(mud)
	_pose_arm(0.0)
	return true


## Just the digger's body, for the scale model in the shop.
static func display_model() -> Node3D:
	var e: Node3D = load("res://scripts/excavator.gd").new()
	e.call("_build_model")
	var m: Node3D = e.get("_model")
	e.remove_child(m)
	e.free()
	return m


func _track_texture() -> ImageTexture:
	var img := Image.create(8, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 8:
			var pad := (y % 8) < 5
			var v := 0.16 if pad else 0.07
			if x == 0 or x == 7:
				v *= 0.7
			img.set_pixel(x, y, Color(v, v, v * 0.95))
	return ImageTexture.create_from_image(img)


## The bow ramp on the heavy-lift deck. Belongs to the excavator: it only
## comes down when someone's driving it.
func _build_ramp() -> void:
	_ramp = Node3D.new()
	_ramp.name = "BowRamp"
	_ramp.top_level = true
	add_child(_ramp)
	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0, 0, RAMP_LEN * 0.5)
	_ramp.add_child(body)
	var plate := Build.box_mesh(Vector3(RAMP_HALF_W * 2.0, 0.12, RAMP_LEN), Color(0.42, 0.42, 0.4), 0.6)
	plate.material_override = Build.mat(Color(0.42, 0.42, 0.4), 0.6, 0.6, Build.Pattern.PAINTED_METAL)
	body.add_child(plate)
	for k in 12:
		var cleat := Build.box_mesh(Vector3(RAMP_HALF_W * 2.0 - 0.2, 0.05, 0.07), Color(0.32, 0.32, 0.3))
		cleat.position = Vector3(0, 0.08, -RAMP_LEN * 0.5 + 0.3 + k * 0.5)
		body.add_child(cleat)
	for sx in [-1, 1]:
		var rail := Build.box_mesh(Vector3(0.1, 0.25, RAMP_LEN), YELLOW)
		rail.position = Vector3(sx * (RAMP_HALF_W - 0.05), 0.15, 0)
		body.add_child(rail)
	var ramp_model := Props.custom_model("barge_bow_ramp")
	if ramp_model != null:
		for c in body.get_children():
			(c as Node3D).visible = false
		ramp_model.position.z = -RAMP_LEN * 0.5
		body.add_child(ramp_model)
	_ramp.visible = false
	# solid for people on foot too (the digger itself follows ground_at)
	_ramp_body = Build.static_collider(Vector3(RAMP_HALF_W * 2.0, 0.14, RAMP_LEN), Vector3.ZERO, "RampFloor")
	body.add_child(_ramp_body)
	# before there's a digger aboard, a chain and a collider close the gap in the bow rail
	_gate = Node3D.new()
	_gate.name = "RampGate"
	# hangs off our parent: we're hidden until bought, the chain isn't
	get_parent().add_child.call_deferred(_gate)
	_gate_body = Build.static_collider(Vector3(RAMP_HALF_W * 2.0 + 0.1, 0.9, 0.2), Vector3(0, 0.45, 0), "RampGateWall")
	_gate.add_child(_gate_body)
	for k in 9:
		var t := (float(k) + 0.5) / 9.0
		var link := Build.torus_mesh(0.03, 0.06, Color(0.3, 0.3, 0.3), 8)
		var x := lerpf(-RAMP_HALF_W, RAMP_HALF_W, t)
		link.position = Vector3(x, 0.78 - sin(t * PI) * 0.18, 0)
		link.rotation = Vector3(PI / 2, 0, 0) if k % 2 == 0 else Vector3(0, 0, PI / 2)
		_gate.add_child(link)


func _set_body_enabled(b: StaticBody3D, on: bool) -> void:
	if b == null:
		return
	for c in b.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", not on)


# --- Placement --------------------------------------------------------------------------

## Where it sits on the heavy-lift deck, facing the bow ramp.
func park_position() -> Vector3:
	return Vector3(RAMP_X, DECK_Y, deck_max_z - 2.2)


func set_deck(half_x: float, min_z: float, max_z: float) -> void:
	deck_half_x = half_x
	deck_min_z = min_z
	deck_max_z = max_z
	if operator_id == 0 and on_deck(position):
		park()


func set_owned(on: bool) -> void:
	if on == owned:
		return
	owned = on
	visible = on
	_set_bodies(on)
	if on:
		park()


func _set_bodies(on: bool) -> void:
	for b in _bodies:
		b.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func park() -> void:
	position = park_position()
	yaw = 0.0
	rotation.y = 0.0
	scoop_t = 0.0


func on_deck(p: Vector3) -> bool:
	return absf(p.x) < deck_half_x and p.z > deck_min_z and p.z < deck_max_z and p.y > DECK_Y - 0.4


func ashore() -> bool:
	return owned and not on_deck(position)


func seat_global() -> Vector3:
	return to_global(Vector3(-0.32, 0.58 + 0.47 + 0.1, -0.05))


func exit_global() -> Vector3:
	return to_global(Vector3(-1.5, 0.1, 0.0))


func bucket_tip() -> Vector3:
	return _bucket.global_position if _bucket != null else global_position


## Somewhere the bucket is reaching for, just in front of the arm.
func dig_point() -> Vector3:
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	return global_position + fwd * 3.4 + Vector3(0, -0.2, 0)


## Where the bucket drops its load: swung round to the left of the cab.
func dump_point() -> Vector3:
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var left := Vector3(fwd.z, 0, -fwd.x)
	return global_position + left * 3.0 + fwd * 0.8


func near(p: Vector3) -> bool:
	return owned and p.distance_to(global_position + Vector3(0, 1.0, 0)) < 2.6


# --- Host simulation --------------------------------------------------------------------

func set_operator_input(v: Vector2) -> void:
	_input = Vector2(clampf(v.x, -1, 1), clampf(v.y, -1, 1))


## Height of whatever's under the tracks at p, or NAN if it can't go there.
func ground_at(p: Vector3, from: Vector3, low_tide: bool) -> float:
	var on_ramp_lane := absf(p.x - RAMP_X) < RAMP_HALF_W - 0.55
	var dz := p.z - deck_max_z
	var deck_footprint := absf(p.x) < deck_half_x + 0.3 and p.z > deck_min_z - 0.3 and p.z < deck_max_z
	var was_on_deck := from.y > DECK_Y - 0.4
	if deck_footprint:
		if was_on_deck and absf(p.x) < deck_half_x - 0.9 and p.z > deck_min_z + 1.2:
			return DECK_Y
		return NAN  # the hull side, or off the edge of the deck
	if dz >= 0.0 and dz <= RAMP_LEN and on_ramp_lane:
		if ramp_k < 0.98 or not low_tide:
			return NAN
		var ramp_y := DECK_Y - dz / RAMP_LEN * RAMP_DROP
		if absf(ramp_y - from.y) > 0.5:
			return NAN  # climbing on from the side
		return ramp_y
	if was_on_deck and from.z < deck_max_z:
		return NAN  # only off the end of the ramp
	if not low_tide:
		return NAN
	if Vector2(p.x, p.z).length() > MAX_RANGE:
		return NAN
	if from.y > 0.3 and not (dz > RAMP_LEN - 0.6 and on_ramp_lane):
		return NAN  # stepping sideways off the ramp
	return mud_height(p)


## The tracks sit on the mud: average it under the four corners.
func mud_height(p: Vector3) -> float:
	var field: DigField = world.dig_field() if world != null else null
	if field == null:
		return 0.0
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(fwd.z, 0, -fwd.x)
	var sum := 0.0
	for c in [fwd * 1.0 + side * 0.75, fwd * 1.0 - side * 0.75, -fwd * 1.0 + side * 0.75, -fwd * 1.0 - side * 0.75]:
		sum += field.height_at(p + c)
	return sum * 0.25


func server_step(delta: float, low_tide: bool) -> void:
	if not owned:
		return
	var driving := operator_id != 0
	var want_ramp := 1.0 if driving and low_tide else 0.0
	if not on_deck(position):
		want_ramp = 1.0 if low_tide else 0.0
	ramp_k = move_toward(ramp_k, want_ramp, delta * 0.6)
	if driving:
		yaw += -_input.x * TURN * delta
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var step := fwd * _input.y * SPEED * delta
		if step.length() > 0.0001:
			var target := position + step
			var y := ground_at(target, position, low_tide)
			if not is_nan(y):
				position = Vector3(target.x, y, target.z)
				_track_scroll += _input.y * delta
	if scoop_t > 0.0:
		scoop_t += delta / SCOOP_TIME
		if scoop_t >= 1.0:
			scoop_t = 0.0
	rotation.y = yaw


## Host: start a scoop. Returns false if one's already going.
func start_scoop() -> bool:
	if scoop_t > 0.0 or not owned:
		return false
	scoop_t = 0.001
	_dug_this_scoop = false
	return true


## Host: true once per scoop, as the teeth bite.
func scoop_bites() -> bool:
	if scoop_t > 0.35 and not _dug_this_scoop:
		_dug_this_scoop = true
		return true
	return false


# --- Snapshot ---------------------------------------------------------------------------

func state() -> Array:
	return [owned, operator_id, position, yaw, scoop_t, ramp_k, _track_scroll]


func apply_state(s: Array) -> void:
	if s.size() < 7:
		return
	set_owned(bool(s[0]))
	operator_id = int(s[1])
	_net_pos = s[2]
	_net_yaw = float(s[3])
	scoop_t = float(s[4])
	ramp_k = float(s[5])
	_track_scroll = float(s[6])
	if not _has_net:
		_has_net = true
		position = _net_pos
		yaw = _net_yaw


# --- Presentation (all peers) -----------------------------------------------------------

func _process(delta: float) -> void:
	_place_gate()
	if not owned:
		_ramp.visible = false
		return
	if not multiplayer.is_server() and _has_net:
		var t := 1.0 - exp(-12.0 * delta)
		position = position.lerp(_net_pos, t)
		yaw = lerp_angle(yaw, _net_yaw, t)
		rotation.y = yaw
	_pose_arm(scoop_t)
	_tracks_mat.uv1_offset.y = -_track_scroll * 0.9
	var mud := _bucket.get_node_or_null("BucketMud")
	if mud != null:
		mud.visible = scoop_t > 0.4 and scoop_t < 0.85
	# the bow ramp hangs off the end of the heavy-lift deck
	_ramp.visible = deck_max_z > 9.0
	var parent3d := get_parent() as Node3D
	var base := Transform3D(Basis.IDENTITY, Vector3(RAMP_X, DECK_Y - 0.06, deck_max_z))
	if parent3d != null:
		base = parent3d.global_transform * base
	var angle := lerpf(-1.45, asin(RAMP_DROP / RAMP_LEN), ramp_k)
	_ramp.global_transform = base * Transform3D(Basis(Vector3.RIGHT, angle), Vector3.ZERO)
	_update_engine(delta)


## The gap in the bow rail: chained shut until the digger's aboard, then the
## ramp itself is the gate (folded up it's a wall, down it's the way off).
func _place_gate() -> void:
	if not _gate.is_inside_tree():
		return
	var has_gap := deck_max_z > 9.0
	var want := has_gap and not owned
	_gate.visible = want
	var state := int(want) + 2 * int(has_gap and owned)
	if state != _gate_state:
		_gate_state = state
		_set_body_enabled(_gate_body, want)
		_set_body_enabled(_ramp_body, has_gap and owned)
	var parent3d := get_parent() as Node3D
	var t := Transform3D(Basis.IDENTITY, Vector3(RAMP_X, DECK_Y, deck_max_z - 0.1))
	if parent3d != null:
		t = parent3d.global_transform * t
	_gate.global_transform = t


## Arm pose through a scoop: 0 = tucked travel pose.
func _pose_arm(k: float) -> void:
	if _boom == null:
		return
	var boom_a := 0.0
	var stick_a := 0.0
	var bucket_a := 0.0
	if k <= 0.0:
		boom_a = -0.15
		stick_a = 0.9
		bucket_a = 1.1
	elif k < 0.35:
		# reach out and down
		var t := k / 0.35
		boom_a = lerpf(-0.15, 0.45, t)
		stick_a = lerpf(0.9, -0.2, t)
		bucket_a = lerpf(1.1, -0.4, t)
	elif k < 0.6:
		# curl the bucket and drag it in
		var t := (k - 0.35) / 0.25
		boom_a = lerpf(0.45, 0.3, t)
		stick_a = lerpf(-0.2, 0.6, t)
		bucket_a = lerpf(-0.4, 1.4, t)
	elif k < 0.85:
		# lift and swing up
		var t := (k - 0.6) / 0.25
		boom_a = lerpf(0.3, -0.45, t)
		stick_a = lerpf(0.6, 0.4, t)
		bucket_a = 1.4
	else:
		# dump and tuck
		var t := (k - 0.85) / 0.15
		boom_a = lerpf(-0.45, -0.15, t)
		stick_a = lerpf(0.4, 0.9, t)
		bucket_a = lerpf(1.4, -0.3, minf(t * 2.0, 1.0)) if t < 0.5 else lerpf(-0.3, 1.1, (t - 0.5) * 2.0)
	_boom.rotation.x = boom_a
	_stick.rotation.x = stick_a
	_bucket.rotation.x = bucket_a
	# the house slews a little side to side while it works
	_house.rotation.y = sin(k * PI) * 0.35 if k > 0.6 else 0.0


func _update_engine(_delta: float) -> void:
	if _engine == null and Sfx.has_sound("engine"):
		_engine = Sfx.attach_loop("engine", self, -14.0)
	if _engine != null:
		var busy := operator_id != 0
		_engine.volume_db = lerpf(_engine.volume_db, -10.0 if busy else -80.0, 0.05)
		_engine.pitch_scale = 0.9 + (0.25 if scoop_t > 0.0 else 0.0) + absf(_input.y) * 0.2
