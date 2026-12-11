extends RigidBody3D
## A big buried salvage item: car, piano, safe, vending machine or rowboat.
##
## It starts properly buried just under the flats, under a low mound of mud.
## The mud round it is real (DigField): the crew has to clear the top and dig
## a trench down its sides, and how much of that is done is `dig`. While
## buried it's frozen in place and the mud adds "suction" on top of its real
## weight. Digging lowers the suction, and each rigging point turns up once
## the mud round that point is gone. The crane can only rip it free once
## suction + weight is under what the winch can pull.
##
## Rigging: the hook clips onto one point, and with better slings the crew can
## rig more points to the same hook. More slings spread the pull so the mud
## lets go sooner, and slings either side of the middle lift it level instead
## of hanging off one end. Things that come up full of mud (cars, boats) are
## heavier until it drains out.

signal broke_free

## name, mass, suction, value, collider size, collider y offset,
## mud slopping about inside once it's free (kg), and rigging points as
## [local position, how dug it has to be before that point shows]
const KINDS := {
	"car": {"name": "rusty hatchback", "mass": 1200.0, "suction": 4800.0, "value": 6500, "long": true,
		"size": Vector3(1.8, 1.3, 4.1), "center_y": 0.15, "slop": 900.0,
		"points": [[Vector3(-0.55, 0.98, -0.35), 0.3], [Vector3(0.55, 0.98, -0.35), 0.35],
			[Vector3(0.0, 0.25, -2.12), 0.6], [Vector3(0.0, 0.3, 2.08), 0.7]]},
	"piano": {"name": "upright piano", "mass": 380.0, "suction": 2600.0, "value": 4800,
		"size": Vector3(1.55, 1.3, 0.7), "center_y": 0.0, "slop": 250.0,
		"points": [[Vector3(-0.68, 0.7, 0.05), 0.3], [Vector3(0.68, 0.7, 0.05), 0.45]]},
	"safe": {"name": "ship's safe", "mass": 850.0, "suction": 3200.0, "value": 8500,
		"size": Vector3(1.0, 1.1, 1.0), "center_y": 0.0, "slop": 0.0,
		"points": [[Vector3(-0.38, 0.62, -0.38), 0.35], [Vector3(0.38, 0.62, 0.38), 0.45],
			[Vector3(0.38, 0.62, -0.38), 0.5], [Vector3(-0.38, 0.62, 0.38), 0.55]]},
	"vending": {"name": "vending machine", "mass": 450.0, "suction": 3000.0, "value": 3800,
		"size": Vector3(1.0, 1.9, 0.85), "center_y": 0.0, "slop": 400.0,
		"points": [[Vector3(-0.36, 1.0, 0.0), 0.3], [Vector3(0.36, 1.0, 0.0), 0.4]]},
	"rowboat": {"name": "sunken rowboat", "mass": 280.0, "suction": 3600.0, "value": 2900, "long": true,
		"size": Vector3(1.2, 0.75, 3.8), "center_y": 0.0, "slop": 900.0,
		"points": [[Vector3(0.0, 0.3, -1.95), 0.45], [Vector3(0.0, 0.3, 1.9), 0.55],
			[Vector3(-0.6, 0.28, 0.0), 0.65], [Vector3(0.6, 0.28, 0.0), 0.65]]},
	# small stuff a fishing boat's cherry picker can manage on one sling
	"bike": {"name": "rusty bicycle", "mass": 18.0, "suction": 140.0, "value": 600,
		"size": Vector3(0.5, 1.0, 1.7), "center_y": 0.0, "slop": 0.0, "small": true,
		"points": [[Vector3(0.0, 0.42, 0.0), 0.3]]},
	"trolley": {"name": "shopping trolley", "mass": 32.0, "suction": 220.0, "value": 800,
		"size": Vector3(0.6, 1.0, 0.95), "center_y": 0.0, "slop": 20.0, "small": true,
		"points": [[Vector3(0.0, 0.55, -0.4), 0.35]]},
	"outboard": {"name": "old outboard motor", "mass": 48.0, "suction": 260.0, "value": 1400,
		"size": Vector3(0.45, 1.15, 0.65), "center_y": 0.0, "slop": 10.0, "small": true,
		"points": [[Vector3(0.0, 0.62, 0.05), 0.4]]},
	"lobsterpot": {"name": "lost lobster pot", "mass": 26.0, "suction": 160.0, "value": 500,
		"size": Vector3(0.9, 0.5, 0.6), "center_y": 0.0, "slop": 30.0, "small": true,
		"points": [[Vector3(0.0, 0.3, 0.0), 0.3]]},
	# only turn up once the barge is big enough to carry them
	"wheelhouse": {"name": "trawler wheelhouse", "mass": 2600.0, "suction": 9000.0, "value": 22000,
		"size": Vector3(3.0, 2.6, 2.6), "center_y": 0.0, "slop": 1200.0, "big": 1,
		"points": [[Vector3(-1.3, 1.32, -1.1), 0.25], [Vector3(1.3, 1.32, 1.1), 0.3],
			[Vector3(1.3, 1.32, -1.1), 0.35], [Vector3(-1.3, 1.32, 1.1), 0.4]]},
	"bus": {"name": "old bus", "mass": 4700.0, "suction": 15000.0, "value": 42000, "long": true,
		"size": Vector3(2.5, 2.7, 8.0), "center_y": 0.0, "slop": 2500.0, "big": 2,
		"points": [[Vector3(-1.0, 1.37, -3.4), 0.3], [Vector3(1.0, 1.37, 3.4), 0.35],
			[Vector3(1.0, 1.37, -3.4), 0.4], [Vector3(-1.0, 1.37, 3.4), 0.45]]},
	# one-off pieces of old Saltmere (Sites.landmarks): each lands once, for good
	"clock": {"name": "town clock face", "mass": 2800.0, "suction": 9000.0, "value": 24000, "long": true,
		"size": Vector3(2.7, 0.55, 2.7), "center_y": 0.0, "slop": 0.0, "landmark": true,
		"points": [[Vector3(0.0, 0.3, -1.22), 0.3], [Vector3(0.0, 0.3, 1.22), 0.4],
			[Vector3(-1.22, 0.3, 0.0), 0.5], [Vector3(1.22, 0.3, 0.0), 0.55]]},
	"statue": {"name": "statue of Mayor Gullet", "mass": 3600.0, "suction": 14000.0, "value": 32000, "long": true,
		"size": Vector3(1.4, 1.1, 3.8), "center_y": 0.0, "slop": 600.0, "landmark": true,
		"points": [[Vector3(0.0, 0.58, -1.6), 0.3], [Vector3(0.0, 0.5, 1.45), 0.45],
			[Vector3(-0.66, 0.3, -0.2), 0.6], [Vector3(0.66, 0.3, -0.2), 0.65]]},
	"vault": {"name": "bank vault door", "mass": 4200.0, "suction": 13000.0, "value": 40000,
		"size": Vector3(2.5, 0.75, 2.5), "center_y": 0.0, "slop": 0.0, "landmark": true,
		"points": [[Vector3(-0.85, 0.4, -0.85), 0.3], [Vector3(0.85, 0.4, 0.85), 0.4],
			[Vector3(0.85, 0.4, -0.85), 0.5], [Vector3(-0.85, 0.4, 0.85), 0.55]]},
	"bandstand": {"name": "bandstand roof", "mass": 2200.0, "suction": 8000.0, "value": 20000, "long": true,
		"size": Vector3(3.4, 1.5, 4.8), "center_y": 0.0, "slop": 700.0, "landmark": true,
		"points": [[Vector3(0.0, -0.5, -2.3), 0.3], [Vector3(0.0, -0.5, 2.3), 0.4],
			[Vector3(-1.62, -0.5, 0.0), 0.5], [Vector3(1.62, -0.5, 0.0), 0.55]]},
	"bell": {"name": "Saltmere Bell", "mass": 4400.0, "suction": 16000.0, "value": 60000, "long": true,
		"size": Vector3(2.1, 2.1, 2.6), "center_y": 0.0, "slop": 150.0, "landmark": true,
		"points": [[Vector3(0.0, 0.3, -1.3), 0.3], [Vector3(0.0, 0.9, 1.2), 0.45],
			[Vector3(-1.0, 0.2, 0.9), 0.55], [Vector3(1.0, 0.2, 0.9), 0.6]]},
	"whale": {"name": "whale", "mass": 6500.0, "suction": 0.0, "value": 350000,
		"size": Vector3(2.6, 2.3, 7.0), "center_y": 0.0, "slop": 0.0, "big": 3,
		"points": [[Vector3(0.0, 1.1, -2.6), 0.0], [Vector3(0.0, -0.25, 2.2), 0.0],
			[Vector3(-0.9, 0.9, -0.3), 0.0], [Vector3(0.9, 0.9, -0.3), 0.0]]},
}

## How each kind is cut up into hulls, across, up and along (see Solid.hulls).
const HULL_CELLS := {
	"car": Vector3i(1, 1, 8), "piano": Vector3i(1, 1, 3), "rowboat": Vector3i(3, 1, 6),
	"wheelhouse": Vector3i(3, 4, 3), "bus": Vector3i(1, 1, 3), "clock": Vector3i(3, 1, 3),
	"statue": Vector3i(1, 1, 8), "vault": Vector3i(3, 1, 3), "bandstand": Vector3i(4, 1, 5),
	"bell": Vector3i(1, 1, 6), "whale": Vector3i(5, 2, 6),
}
## These stick out past their size, with masts and flippers; on the rest
## that's only weed.
const HULL_LOOSE := ["wheelhouse", "whale", "bus"]

const BIG_KINDS := ["wheelhouse", "bus"]

## How much of the suction each sling count has to beat. Pulling from more
## points breaks the mud's grip more evenly.
const RIG_SUCTION := [1.0, 1.0, 0.8, 0.7, 0.6]
## Working load of one sling (or the bare hook). The pull is shared between
## the rigged points, so heavy loads need several slings however well dug.
const SLING_WLL_KG := 1400.0
## A sling parts at this many times its working load.
const SLING_BREAK_FACTOR := 2.0
## Rain softens the flats and everything buried sucks down harder (Weather).
static var weather_suction := 1.0
## How far above the rigging points the slings meet at the hook.
const SLING_RISE := 1.3
## Seconds for the mud to pour out once it's off the bottom.
const DRAIN_SECONDS := 6.0

var kind := "car"
## local position of the first rigging point (what the hook clips to)
var attach_local := Vector3(0.0, 0.25, -2.1)
var points: Array = []  # [Vector3, expose_at]
## indices into points that are rigged to the crane hook (host decides)
var rigged: Array = []
var slop_kg := 0.0
var max_slop := 0.0
var dig := 0.0
## which rigging points the mud's been cleared from (host works it out)
var exposed_mask := 0
## host: set when `dig` was handed in (a save, a test) rather than dug, so the
## mud round it gets carved to match
var needs_carve := false
var buried := true
## false = not in play right now (delivered and waiting for the next tide)
var active := true
var item_name := "rusty hatchback"
var value := 600
var dry_mass := 1200.0
var max_suction := 4800.0
var size := Vector3(1.8, 1.3, 4.1)
var center_y := 0.15

var _model: Node3D
## the whale's own model, copied when one ends up as cargo (set by the world)
static var carcass_source: Node3D
var _shapes: Array[CollisionShape3D] = []
static var _hulls := {}
## where the top of a buried item sits relative to the flats (just under)
const POKE_OUT := -0.08
## the mud has to be at least this dug before the crane can tear it out,
## however strong the winch
const FREE_AT := 0.35
var _tell: Node3D  # the bit poking out of the mud while it's buried
var _ghost := false  # just pulled free: no collision until it's clear of the ground
var _buried_y := 0.0
var _rig_points: Array[RigPoint] = []
## where each kind's rigging points meet its surface, worked out once
static var _mounts := {}
static var _tops := {}
## how high this one stands all over, for slings to drape on (RigPoint.tops)
var top_heights := PackedFloat32Array()
var top_cells := Vector2i.ZERO
var top_spread := PackedFloat32Array()
var _drip_t := 0.0
## wet mud under and round it, inside its box: what you see between the body
## and the trench once the mud's been cleared off the top
var _bed: MeshInstance3D


func _init() -> void:
	angular_damp = 1.2
	linear_damp = 0.2
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	continuous_cd = true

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
	weigh(dry_mass)
	max_suction = k["suction"]
	value = k["value"]
	size = k["size"]
	center_y = k["center_y"]
	max_slop = k["slop"]
	slop_kg = 0.0
	points = k["points"]
	attach_local = points[0][0]
	rigged = []

	if _model != null:
		_model.queue_free()
	for cs in _shapes:
		cs.queue_free()
	_shapes.clear()
	match kind:
		"piano": _model = _model_piano()
		"safe": _model = _model_safe()
		"vending": _model = _model_vending()
		"bike": _model = _model_bike()
		"trolley": _model = _model_trolley()
		"outboard": _model = _model_outboard()
		"lobsterpot": _model = _model_lobsterpot()
		"rowboat": _model = _model_rowboat()
		"wheelhouse": _model = _model_wheelhouse()
		"bus": _model = _model_bus()
		"whale": _model = _model_carcass()
		"clock", "statue", "vault", "bandstand", "bell":
			_model = _custom_model("landmark_" + kind)
			if _model == null:
				_model = LandmarkModels.make(kind, size)
		_: _model = _model_car()
	_model.name = "Model"
	add_child(_model)
	_build_shapes()
	_build_rig_points()
	_build_bed()
	refresh_visuals()


## Solid where the model is. It still balances and swings like the block of
## stuff its size says, whatever shape it is.
func _build_shapes() -> void:
	if not _hulls.has(kind):
		var within := AABB() if kind in HULL_LOOSE else AABB(Vector3(0, center_y, 0) - size * 0.5, size).grow(0.06)
		_hulls[kind] = Solid.hulls(Solid.faces(_model, true), HULL_CELLS.get(kind, Vector3i.ONE), within)
	for hull: ConvexPolygonShape3D in _hulls[kind]:
		var cs := CollisionShape3D.new()
		cs.shape = hull
		_shapes.append(cs)
	if _shapes.is_empty():
		var box := Build.box_shape(size)
		box.position = Vector3(0, center_y, 0)
		_shapes.append(box)
	for cs in _shapes:
		add_child(cs)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, center_y, 0)
	weigh(mass)


func weigh(kg: float) -> void:
	mass = kg
	inertia = Vector3(size.y * size.y + size.z * size.z, size.x * size.x + size.z * size.z, size.x * size.x + size.y * size.y) * kg / 12.0


func _set_solid(on: bool) -> void:
	for cs in _shapes:
		cs.disabled = not on


func _build_bed() -> void:
	if _bed != null:
		_bed.queue_free()
	_bed = MeshInstance3D.new()
	_bed.name = "MudBed"
	var box := BoxMesh.new()
	# a shallow tray of mud a little inside the box, so it never pokes out past the trench
	box.size = Vector3(size.x - 0.06, 0.05, size.z - 0.06)
	_bed.mesh = box
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.15, 0.11)
	var tex := Build.texture("mud", "albedo")
	if tex != null:
		m.albedo_texture = tex
		m.albedo_color = Color(0.45, 0.38, 0.33)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.6
	m.roughness = 0.25
	_bed.material_override = m
	_bed.position = Vector3(0, center_y - size.y * 0.5 + 0.02, 0)
	add_child(_bed)


## A guide, and an eye to come, at each rigging point.
func _build_rig_points() -> void:
	for r in _rig_points:
		r.queue_free()
	_rig_points.clear()
	if not _mounts.has(kind):
		var skin := RigPoint.skin(_model)
		_mounts[kind] = RigPoint.mounts(skin, points)
		top_cells = Vector2i(clampi(ceili(size.x / 0.12), 4, 40) + 1, clampi(ceili(size.z / 0.12), 4, 80) + 1)
		var tops := RigPoint.tops(skin, Vector3(0, center_y, 0), size * 0.5, top_cells.x, top_cells.y)
		_tops[kind] = [tops, top_cells, RigPoint.spread(tops, top_cells.x, top_cells.y)]
	top_heights = _tops[kind][0]
	top_cells = _tops[kind][1]
	top_spread = _tops[kind][2]
	for m: Array in _mounts[kind]:
		var r := RigPoint.new()
		r.transform = m[0]
		add_child(r)
		r.build(kind == "whale", m[1])
		_rig_points.append(r)


func set_active(on: bool) -> void:
	active = on
	visible = on
	_set_solid(on)


func bottom_offset() -> float:
	return size.y * 0.5 - center_y


var _pin_xf := Transform3D()
var _pin_steps := 0


## Holds it where it is for a few physics steps, after it's been moved by hand.
func pin_here() -> void:
	_pin_xf = global_transform
	_pin_steps = 4


func bury_at(ground_pos: Vector3, yaw: float) -> void:
	buried = true
	dig = 0.0
	exposed_mask = 0
	needs_carve = true
	rigged = []
	slop_kg = 0.0
	weigh(dry_mass)
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_ghost = false
	var center := Vector3(ground_pos.x, POKE_OUT - center_y - size.y * 0.5, ground_pos.z)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), center)
	# a parked piece has been falling in the physics engine, and its last
	# falling position can get written back over this one on the next step:
	# hold it here for a few steps until the engine has caught up
	set_active(true)
	pin_here()
	refresh_visuals()


func point_exposed(i: int) -> bool:
	return not buried or kind == "whale" or (exposed_mask & (1 << i)) != 0


## Height of the top of the collider, in world space.
func top_y() -> float:
	return global_position.y + center_y + size.y * 0.5


## Sets how dug it is without anyone digging (loading a save, tests). The
## hook points show by the old rule of thumb until the mud's measured again.
func preset_dig(d: float, mask: int = -1) -> void:
	dig = clampf(d, 0.0, 1.0)
	if mask < 0:
		mask = 0
		for i in points.size():
			if dig >= float(points[i][1]):
				mask |= 1 << i
	exposed_mask = mask
	needs_carve = true
	refresh_visuals()


func can_break_free() -> bool:
	return not buried or kind == "whale" or dig >= FREE_AT


## Host only: works out how dug out it is from the mud round it. Returns true
## if anything changed.
func measure(field: DigField) -> bool:
	if not buried or not active or kind == "whale":
		return false
	var d := field.exposure(self)
	var mask := 0
	for i in points.size():
		if field.point_clear(self, point_global(i)):
			mask |= 1 << i
	if is_equal_approx(d, dig) and mask == exposed_mask:
		return false
	dig = d
	exposed_mask = mask
	refresh_visuals()
	return true


func tow_ring_exposed() -> bool:
	return point_exposed(0) or exposed_count() > 0


func exposed_count() -> int:
	var n := 0
	for i in points.size():
		if point_exposed(i):
			n += 1
	return n


func point_global(i: int) -> Vector3:
	return to_global(points[i][0])


func suction_kg() -> float:
	if not buried:
		return 0.0
	return max_suction * weather_suction * (1.0 - dig) * RIG_SUCTION[clampi(rigged.size(), 0, RIG_SUCTION.size() - 1)]


func required_pull_kg() -> float:
	return dry_mass + slop_kg + suction_kg()


## What it would take to pull with a given number of slings rigged.
func required_pull_with(slings: int) -> float:
	if not buried:
		return dry_mass + slop_kg
	return dry_mass + max_suction * weather_suction * (1.0 - dig) * RIG_SUCTION[clampi(slings, 0, RIG_SUCTION.size() - 1)]


## Most the rigging can hold with this many slings on (whales don't care).
func sling_limit_kg(slings: int) -> float:
	if kind == "whale":
		return INF
	return maxi(slings, 1) * SLING_WLL_KG


## What it takes to part the slings outright.
func sling_break_kg(slings: int) -> float:
	if kind == "whale":
		return INF
	return maxi(slings, 1) * SLING_WLL_KG * SLING_BREAK_FACTOR


## Slings it takes to hold this up once it's out of the mud.
func slings_needed() -> int:
	if kind == "whale":
		return 1
	return int(ceilf((dry_mass + slop_kg) / SLING_WLL_KG))


## Long loads tip end over end and slide out of a single sling unless
## they're hooked near both ends.
func is_long() -> bool:
	return bool(KINDS.get(kind, {}).get("long", false))


func ends_rigged() -> bool:
	return ends_covered(rigged)


func ends_covered(pts: Array) -> bool:
	if not is_long():
		return true
	var half: float = KINDS[kind]["size"].z * 0.25
	var fore := false
	var aft := false
	for i in pts:
		var z: float = points[int(i)][0].z
		fore = fore or z < -half
		aft = aft or z > half
	return fore and aft


## Whether both ends have hook points dug out far enough to rig.
func ends_exposed() -> bool:
	var shown: Array = []
	for i in points.size():
		if point_exposed(i):
			shown.append(i)
	return ends_covered(shown)


func attach_point_global() -> Vector3:
	return point_global(0) if rigged.is_empty() else point_global(int(rigged[0]))


## Index of the exposed point nearest to pos within reach, or -1.
func nearest_exposed_point(pos: Vector3, reach: float, want_rigged: Variant = null) -> int:
	var best := -1
	var best_d := reach
	for i in points.size():
		if not point_exposed(i):
			continue
		if want_rigged != null and rigged.has(i) != bool(want_rigged):
			continue
		var d := pos.distance_to(point_global(i))
		if d < best_d:
			best_d = d
			best = i
	return best


func rig_points_global() -> Array:
	var out: Array = []
	for i in rigged:
		out.append(point_global(int(i)))
	return out


## The lifting eyes in use: [where and how it's turned, hole radius] for each.
func rig_eyes_global() -> Array:
	var out: Array = []
	for i in rigged:
		out.append(_rig_points[int(i)].eye())
	return out


func rig_centroid_global() -> Vector3:
	if rigged.is_empty():
		return point_global(0)
	var c := Vector3.ZERO
	for i in rigged:
		c += point_global(int(i))
	return c / rigged.size()


## Where the hook sits: on the point itself with one sling, or above the
## middle of the points where the slings meet.
func hook_position_global() -> Vector3:
	if rigged.size() <= 1:
		return attach_point_global()
	return rig_centroid_global() + Vector3.UP * SLING_RISE


func center_of_mass_global() -> Vector3:
	return to_global(Vector3(0, center_y, 0))


## 1 = slings straight over the middle (lifts level), 0 = hanging off one end.
func balance() -> float:
	var off := rig_centroid_global() - center_of_mass_global()
	off.y = 0.0
	var half := maxf(size.x, size.z) * 0.5
	return clampf(1.0 - off.length() / maxf(half, 0.01), 0.0, 1.0)


## How level it's sitting: 1 upright, 0 on its side.
func uprightness() -> float:
	return clampf(global_transform.basis.y.normalized().dot(Vector3.UP), 0.0, 1.0)


## Host only, every physics tick.
func server_step(delta: float) -> void:
	if _pin_steps > 0:
		_pin_steps -= 1
		if buried and global_transform.origin.distance_to(_pin_xf.origin) > 0.01:
			global_transform = _pin_xf
	if not active or buried:
		return
	if _ghost:
		var bottom := global_position.y + center_y - size.y * 0.5
		if bottom > 0.08:
			_ghost = false
			_set_solid(true)
		elif global_position.y < _buried_y:
			# no ground under it yet: don't let it sink back past where it was
			global_position.y = _buried_y
			linear_velocity.y = maxf(linear_velocity.y, 0.0)
	if slop_kg <= 0.0:
		return
	slop_kg = maxf(slop_kg - max_slop / DRAIN_SECONDS * delta, 0.0)
	weigh(dry_mass + slop_kg)


func _process(delta: float) -> void:
	# mud pouring out of it while it hangs
	if not active or buried or slop_kg <= 1.0 or not is_inside_tree():
		return
	_drip_t -= delta
	if _drip_t > 0.0:
		return
	_drip_t = lerpf(0.35, 0.08, slop_kg / maxf(max_slop, 1.0))
	var local := Vector3(randf_range(-0.4, 0.4) * size.x, -bottom_offset() + 0.05, randf_range(-0.4, 0.4) * size.z)
	Fx.drip(get_parent(), to_global(local))


## Host only.
func break_free() -> void:
	if not buried:
		return
	buried = false
	freeze = false
	slop_kg = max_slop
	weigh(dry_mass + slop_kg)
	# it's sat inside the ground's collider, so let it come up through the
	# ground and only turn collisions back on once it's out of the hole
	_ghost = true
	_buried_y = global_position.y
	_set_solid(false)
	linear_velocity = Vector3.ZERO
	refresh_visuals()
	broke_free.emit()


func refresh_visuals() -> void:
	if _bed != null:
		_bed.visible = buried and kind != "whale"
	# a rusty bar sticking up out of the mud says where it is, until someone
	# starts digging there
	var want_tell := active and buried and kind != "whale" and dig < 0.05
	if want_tell and _tell == null:
		_tell = make_tell()
		add_child(_tell)
	if _tell != null:
		_tell.visible = want_tell
		_tell.position = Vector3(size.x * 0.18, center_y + size.y * 0.5 - 0.1, -size.z * 0.12)
	for i in _rig_points.size():
		_rig_points[i].show_as(point_exposed(i), rigged.has(i))


## For the mud shader: the item's top, so dug-clear mud isn't drawn over it.
## Centre xz and half size, then yaw, top height and whether it's open.
## The last value says whether the top's been reached yet; until it has, the
## shader just stains the mud over it (rust, wet) as a hint.
func lid() -> Array:
	if not active or not buried or kind == "whale":
		return [Vector4.ZERO, Vector4.ZERO]
	var yaw := global_transform.basis.get_euler().y
	return [Vector4(global_position.x, global_position.z, size.x * 0.5, size.z * 0.5), Vector4(yaw, top_y(), 1.0 if dig > 0.0 else 0.0, 0.0)]


## A bent rusty bar, a bit of the wreck poking up through the mud.
## The rusty bar sticking up out of the mud over something buried.
static func make_tell() -> Node3D:
	var n := Node3D.new()
	n.name = "Tell"
	var rust := Color(0.66, 0.3, 0.12)
	var shaft := Build.box_mesh(Vector3(0.12, 1.4, 0.12), rust)
	shaft.position = Vector3(0.0, 0.7, 0.0)
	n.add_child(shaft)
	var bend := Build.box_mesh(Vector3(0.12, 0.55, 0.12), rust.darkened(0.25))
	bend.position = Vector3(0.2, 1.5, 0.0)
	bend.rotation.z = -1.0
	n.add_child(bend)
	var weed := Build.box_mesh(Vector3(0.18, 0.2, 0.18), Color(0.22, 0.36, 0.16))
	weed.position = Vector3(0.0, 0.4, 0.0)
	n.add_child(weed)
	n.rotation = Vector3(0.18, 0.7, -0.22)
	return n


# --- Models -------------------------------------------------------------------------

## A finished model from models/custom, sat in the hitbox (centred unless
## `y` says where its origin goes). Null if it isn't there.
func _custom_model(file: String, y: float = INF) -> Node3D:
	var path := "res://models/custom/%s.glb" % file
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var holder := Node3D.new()
	var inst := ps.instantiate() as Node3D
	inst.position.y = center_y if y == INF else y
	holder.add_child(inst)
	return holder


func _model_piano() -> Node3D:
	var custom := _custom_model("piano")
	if custom != null:
		return custom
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
	var custom := _custom_model("ships_safe")
	if custom != null:
		return custom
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


func _model_bike() -> Node3D:
	var custom := _custom_model("bike")
	if custom != null:
		return custom
	var m := Node3D.new()
	var rust := Color(0.55, 0.27, 0.14)
	for z in [-0.55, 0.55]:
		var wheel := Build.torus_mesh(0.3, 0.34, Color(0.12, 0.12, 0.12), 16)
		wheel.rotation.z = PI / 2
		wheel.position = Vector3(0, -0.16, z)
		m.add_child(wheel)
	var tube := Build.box_mesh(Vector3(0.05, 0.05, 0.9), rust)
	tube.position = Vector3(0, 0.22, 0.0)
	tube.rotation.x = -0.2
	m.add_child(tube)
	var down := Build.box_mesh(Vector3(0.05, 0.05, 0.7), rust)
	down.position = Vector3(0, 0.0, 0.18)
	down.rotation.x = 0.7
	m.add_child(down)
	var post := Build.box_mesh(Vector3(0.05, 0.55, 0.05), rust)
	post.position = Vector3(0, 0.12, -0.22)
	m.add_child(post)
	var seat := Build.box_mesh(Vector3(0.14, 0.05, 0.26), Color(0.15, 0.1, 0.08))
	seat.position = Vector3(0, 0.42, -0.25)
	m.add_child(seat)
	var bars := Build.box_mesh(Vector3(0.5, 0.04, 0.04), rust)
	bars.position = Vector3(0, 0.45, 0.5)
	m.add_child(bars)
	var fork := Build.box_mesh(Vector3(0.05, 0.6, 0.05), rust)
	fork.position = Vector3(0, 0.12, 0.52)
	m.add_child(fork)
	return m


func _model_trolley() -> Node3D:
	var custom := _custom_model("trolley")
	if custom != null:
		return custom
	var m := Node3D.new()
	var wire := Color(0.6, 0.6, 0.58)
	var basket := Build.box_mesh(Vector3(0.56, 0.5, 0.85), Color(0.5, 0.5, 0.48, 1.0))
	basket.position = Vector3(0, 0.15, 0)
	m.add_child(basket)
	var inside := Build.box_mesh(Vector3(0.5, 0.46, 0.79), Color(0.2, 0.17, 0.13))
	inside.position = Vector3(0, 0.19, 0)
	m.add_child(inside)
	var handle := Build.box_mesh(Vector3(0.6, 0.04, 0.04), Color(0.75, 0.15, 0.12))
	handle.position = Vector3(0, 0.48, -0.47)
	m.add_child(handle)
	for x in [-0.24, 0.24]:
		for z in [-0.36, 0.36]:
			var leg := Build.box_mesh(Vector3(0.03, 0.35, 0.03), wire)
			leg.position = Vector3(x, -0.27, z)
			m.add_child(leg)
			var castor := Build.cylinder_mesh(0.05, 0.04, Color(0.1, 0.1, 0.1), 8)
			castor.rotation.z = PI / 2
			castor.position = Vector3(x, -0.45, z)
			m.add_child(castor)
	return m


func _model_outboard() -> Node3D:
	var custom := _custom_model("outboard")
	if custom != null:
		return custom
	var m := Node3D.new()
	var cowl := Build.box_mesh(Vector3(0.4, 0.38, 0.55), Color(0.72, 0.72, 0.7), 0.4)
	cowl.position = Vector3(0, 0.36, 0.05)
	m.add_child(cowl)
	var shaft := Build.box_mesh(Vector3(0.12, 0.7, 0.16), Color(0.25, 0.25, 0.27))
	shaft.position = Vector3(0, -0.15, 0.05)
	m.add_child(shaft)
	var foot := Build.box_mesh(Vector3(0.14, 0.12, 0.4), Color(0.25, 0.25, 0.27))
	foot.position = Vector3(0, -0.5, 0.1)
	m.add_child(foot)
	var prop := Build.box_mesh(Vector3(0.36, 0.06, 0.03), Color(0.7, 0.55, 0.25), 0.3)
	prop.position = Vector3(0, -0.5, 0.31)
	m.add_child(prop)
	var tiller := Build.box_mesh(Vector3(0.05, 0.05, 0.45), Color(0.1, 0.1, 0.1))
	tiller.position = Vector3(0, 0.25, -0.38)
	m.add_child(tiller)
	return m


func _model_lobsterpot() -> Node3D:
	var custom := _custom_model("lobsterpot")
	if custom != null:
		return custom
	var m := Node3D.new()
	var net := Color(0.28, 0.35, 0.3)
	var base := Build.box_mesh(Vector3(0.9, 0.05, 0.6), Color(0.4, 0.3, 0.2))
	base.position = Vector3(0, -0.22, 0)
	m.add_child(base)
	for i in 4:
		var hoop := Build.torus_mesh(0.27, 0.3, Color(0.45, 0.33, 0.2), 12)
		hoop.rotation.z = PI / 2
		hoop.scale = Vector3(1.0, 1.0, 1.0)
		hoop.position = Vector3(-0.38 + i * 0.25, -0.04, 0)
		m.add_child(hoop)
	var mesh := Build.box_mesh(Vector3(0.86, 0.36, 0.56), net)
	mesh.position = Vector3(0, -0.02, 0)
	mesh.transparency = 0.55
	m.add_child(mesh)
	var buoy := Build.cylinder_mesh(0.07, 0.16, Color(0.95, 0.45, 0.1), 10)
	buoy.position = Vector3(0.3, 0.25, 0.1)
	m.add_child(buoy)
	return m


func _model_vending() -> Node3D:
	var custom := _custom_model("vending")
	if custom != null:
		return custom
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
	var custom := _custom_model("rowboat", -size.y * 0.5)
	if custom != null:
		return custom
	var m := Props.rowboat(Color(0.3, 0.42, 0.36))
	m.position.y = -0.4
	var holder := Node3D.new()
	holder.add_child(m)
	_add_grime(holder, 6)
	return holder


func _model_carcass() -> Node3D:
	if carcass_source == null or not is_instance_valid(carcass_source):
		return _model_car()
	var m := Node3D.new()
	var copy := carcass_source.duplicate() as Node3D
	copy.position = Vector3(0, -1.15, 0.3)
	copy.rotation = Vector3.ZERO
	copy.scale = Vector3.ONE
	m.add_child(copy)
	# belly up, eyes crossed out
	m.rotation.z = 0.0
	return m


func _model_wheelhouse() -> Node3D:
	var custom := _custom_model("trawler_wheelhouse")
	if custom != null:
		var helm := Props.ships_wheel()
		helm.position = Vector3(0, center_y - 0.75, -0.5)
		helm.scale = Vector3.ONE * 0.9
		custom.add_child(helm)
		return custom
	# the top of a sunk fishing trawler: cabin, windows, a wheel still inside
	var m := Node3D.new()
	var white := Color(0.82, 0.8, 0.72)
	var blue := Color(0.2, 0.36, 0.5)
	var body := Build.box_mesh(Vector3(3.0, 2.0, 2.6), white)
	body.position.y = -0.3
	m.add_child(body)
	var skirt := Build.box_mesh(Vector3(3.05, 0.7, 2.65), blue)
	skirt.position.y = -1.4
	m.add_child(skirt)
	var roof := Build.box_mesh(Vector3(3.3, 0.14, 2.9), white.darkened(0.25))
	roof.position.y = 0.77
	m.add_child(roof)
	var glass := Build.mat(Color(0.12, 0.18, 0.2), 0.1, 0.3)
	for x in [-0.95, 0.0, 0.95]:
		var w := Build.box_mesh(Vector3(0.75, 0.7, 0.04), Color(0.12, 0.18, 0.2))
		w.material_override = glass
		w.position = Vector3(x, 0.15, -1.31)
		m.add_child(w)
	for sz in [-1.0, 1.0]:
		var w2 := Build.box_mesh(Vector3(0.04, 0.6, 0.8), Color(0.12, 0.18, 0.2))
		w2.material_override = glass
		w2.position = Vector3(sz * 1.51, 0.15, 0.3)
		m.add_child(w2)
	var wheel := Props.ships_wheel()
	wheel.position = Vector3(0, -1.2, -0.5)
	wheel.scale = Vector3.ONE * 0.9
	m.add_child(wheel)
	var mast := Build.cylinder_mesh(0.05, 1.6, Color(0.3, 0.3, 0.3), 6)
	mast.position = Vector3(0.9, 1.6, 0.6)
	mast.rotation.z = 0.25
	m.add_child(mast)
	var radar := Build.box_mesh(Vector3(0.8, 0.08, 0.15), Color(0.85, 0.85, 0.85))
	radar.position = Vector3(1.1, 2.3, 0.6)
	m.add_child(radar)
	var name_label := Label3D.new()
	name_label.text = "MARY ROSE II"
	name_label.font_size = 64
	name_label.outline_size = 0
	name_label.pixel_size = 0.005
	name_label.modulate = Color(0.15, 0.2, 0.3)
	name_label.position = Vector3(0, -0.85, -1.34)
	name_label.rotation.y = PI
	m.add_child(name_label)
	_add_grime(m, 14)
	# sit the roof flush with the top of the hull box so it shows when dug
	for c in m.get_children():
		(c as Node3D).position.y += 0.45
	return m


func _model_bus() -> Node3D:
	var custom := _custom_model("bus")
	if custom != null:
		return custom
	# an old single-decker that went off the end of the harbour road
	var m := Node3D.new()
	var cream := Color(0.85, 0.8, 0.62)
	var green := Color(0.2, 0.42, 0.3)
	var lower := Build.box_mesh(Vector3(2.5, 1.2, 8.0), green, 0.6)
	lower.position.y = -0.55
	m.add_child(lower)
	var upper := Build.box_mesh(Vector3(2.45, 1.2, 7.9), cream, 0.6)
	upper.position.y = 0.6
	m.add_child(upper)
	var roof := Build.box_mesh(Vector3(2.3, 0.12, 7.7), cream.darkened(0.15))
	roof.position.y = 1.26
	m.add_child(roof)
	var glass := Build.mat(Color(0.1, 0.15, 0.17), 0.1, 0.3)
	for sx in [-1.0, 1.0]:
		for k in 6:
			var w := Build.box_mesh(Vector3(0.04, 0.75, 1.0), Color(0.1, 0.15, 0.17))
			w.material_override = glass
			w.position = Vector3(sx * 1.235, 0.6, -3.0 + k * 1.2)
			m.add_child(w)
	var screen := Build.box_mesh(Vector3(2.2, 0.9, 0.04), Color(0.1, 0.15, 0.17))
	screen.material_override = glass
	screen.position = Vector3(0, 0.55, -4.0)
	m.add_child(screen)
	var dest := Build.box_mesh(Vector3(1.6, 0.25, 0.05), Color(0.05, 0.05, 0.05))
	dest.position = Vector3(0, 1.1, -4.02)
	m.add_child(dest)
	var dest_text := Label3D.new()
	dest_text.text = "42  SALTMERE"
	dest_text.font_size = 48
	dest_text.outline_size = 0
	dest_text.pixel_size = 0.004
	dest_text.modulate = Color(1.0, 0.75, 0.2)
	dest_text.position = Vector3(0, 1.1, -4.05)
	dest_text.rotation.y = PI
	m.add_child(dest_text)
	for sx in [-0.85, 0.85]:
		var lamp := Build.sphere_mesh(0.12, Color(0.95, 0.9, 0.7), 8)
		lamp.position = Vector3(sx, -0.6, -4.02)
		m.add_child(lamp)
	for z in [-2.8, 2.6, 3.4]:
		for sx in [-1.2, 1.2]:
			var wheel_mesh := Build.cylinder_mesh(0.48, 0.3, Color(0.08, 0.08, 0.08), 14)
			wheel_mesh.rotation.z = PI / 2
			wheel_mesh.position = Vector3(sx, -1.05, z)
			m.add_child(wheel_mesh)
	var door := Build.box_mesh(Vector3(0.05, 1.9, 0.9), Color(0.1, 0.15, 0.17))
	door.position = Vector3(1.255, -0.1, -3.1)
	m.add_child(door)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4343
	for i in 9:
		var side := -1 if i % 2 == 0 else 1
		var patch := Build.box_mesh(Vector3(0.03, rng.randf_range(0.2, 0.5), rng.randf_range(0.4, 1.2)), Props.RUST.darkened(rng.randf() * 0.3))
		patch.position = Vector3(side * 1.26, rng.randf_range(-0.9, 0.2), rng.randf_range(-3.5, 3.5))
		m.add_child(patch)
	_add_grime(m, 22)
	return m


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


## The hatchback from the model library, sat on the seabed for thirty years:
## mud and rust dulling the paint.
func _model_car() -> Node3D:
	var custom := _custom_model("hatchback")
	if custom != null:
		return custom
	var m := Node3D.new()
	var car := Kit.make("city/car_hatchback.gltf", size.z)
	if Kit.size_of(car) == Vector3.ONE:
		return _model_car_built()
	var sz := Kit.size_of(car)
	# a touch squatter than the library's, to fit the hitbox
	car.scale = Vector3(size.x / sz.x, size.y * 1.05 / sz.y, 1.0)
	car.position.y = center_y - size.y * 0.5
	m.add_child(car)
	var grime := StandardMaterial3D.new()
	grime.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grime.albedo_color = Color(0.45, 0.32, 0.2, 0.55)
	var tex := Build.texture("rust", "albedo")
	if tex != null:
		grime.albedo_texture = tex
		grime.uv1_triplanar = true
		grime.uv1_scale = Vector3.ONE * 0.8
	grime.roughness = 0.9
	# no stuck-on barnacle and weed blobs: on this body they floated off the
	# sides; the grime overlay does the aging
	_overlay(car, grime)
	return m


static func _overlay(node: Node, mat: Material) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).material_overlay = mat
	for c in node.get_children():
		_overlay(c, mat)


func _model_car_built() -> Node3D:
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
