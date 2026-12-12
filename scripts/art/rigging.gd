class_name Rigging
extends Node3D
## What hangs between the crane's hook and the load: a master ring looped
## through the hook, a joining link for each leg, then chain
## legs with grab hooks, or wire legs with shackles once the crew own the
## four-leg bridle, and the striped spreader bar on top of that. The pieces
## come out of models/custom/crane_rigging.glb; legs run along Y.
##
## Pulled tight it's all rigid and placed by hand. Let the hook down and the
## run of chain or wire in each leg becomes a short rope (RopeSim) as long as
## the leg was when tight, so it sags, drapes over the load and lies on the
## ground, with the ring, joining links and end fittings swinging on what
## they're hooked to.

const RopeSim := preload("res://scripts/rope_sim.gd")
const RopeEnv := preload("res://scripts/rope_env.gd")
const Stress := preload("res://shaders/stress.gdshader")

# the hook's bowl, measured off crane_hook.glb: the middle of the steel the ring
# loops round, and how thick that steel is
const BOWL := Vector3(0.1, -0.03, 0)
const BOWL_R := 0.0555
# the ring and joining link, as crane_rigging.py shapes them
const RING_MID := 0.113  # from the inside of its top to its middle
const RING_TUBE := 0.022
const JOIN_DROP := 0.11  # inside top to inside bottom
const LEG_GAP := 0.3  # radians between the legs round the bottom of the ring
const LINK := 0.088
const LINK_IN := 0.0445  # from a link's middle to the inside of its end
const CHAIN_END := 0.256  # up to the top of the end fitting's ring, on the inside
const WIRE_END := 0.31
const WIRE_TOP := 0.16
const WIRE_EYE := 0.0075  # from the top fitting's origin to the inside of its eye
# the eyes on the bar's clamps: how far out they are, and the hole's radius
const BAR_EYE := 0.18
const BAR_HOLE := 0.035
const MID_EYE := 0.191
const MID_HOLE := 0.044
# from an end fitting's origin up to where it bears on the eye
const HOOK_BITE := 0.005
const SHACKLE_BITE := -0.006
const MAX_LEGS := 4
const LEG_POINTS := 10
const STAY_POINTS := 6
const STRAND_BENDS := 3  # pieces a span of loose wire is drawn in where it bends
const RING_HANG := 0.22  # from the hook's bowl to the far end of the ring
const RING_FOOT := 0.248  # from the inside of the ring's top to the middle of the steel at its foot
const BAR_REST := 0.2  # how high the bar's middle sits when it's lying on something

enum { TIGHT, MEASURE, LOOSE }

## what loose legs land on; the crane hands over its own
var env: RopeEnv = RopeEnv.new()

var _ring: MeshInstance3D
var _links: MultiMeshInstance3D
var _ends: Array[MeshInstance3D] = []
var _joins: Array[MeshInstance3D] = []
var _wires: Array[MeshInstance3D] = []
var _tops: Array[MeshInstance3D] = []
var _wire_ends: Array[MeshInstance3D] = []
var _bar: MeshInstance3D
var _clamps: Array[MeshInstance3D] = []
var _mid_clamp: MeshInstance3D
var _strands: MultiMeshInstance3D

# the four legs, then the two wires that hold the bar up
var _sims: Array = []
var _top_dirs := PackedVector3Array()
var _end_dirs := PackedVector3Array()
var _seen := PackedInt32Array()
var _rests := PackedFloat32Array()
var _feet := PackedFloat32Array()
var _offs := PackedVector3Array()
var _frames: Array[Basis] = []
var _lens := PackedFloat32Array()
var _pass := TIGHT
var _stamp := 0
var _dt := 1.0 / 60.0
var _link_n := 0
var _strand_n := 0
var _hang := Vector3.ZERO
var _bar_live := false
var _bar_at := Vector3.ZERO
var _bar_vel := Vector3.ZERO
var _bar_drop := 0.5
var _bar_flip := 1.0
var _bar_pitch := 0.0

## How hard each leg is being worked, 0 (well inside its working load) to 1
## (about to part): the legs first, then the pair that holds the bar up. Set
## before string_up; the steel shows it (see stress.gdshader).
var leg_heat := PackedFloat32Array()
## The same for the ring everything hangs off, and the bar and its clamps.
var ring_heat := 0.0
var _heat_mats := {}   # piece -> its stress coat
var _heat_was := {}    # piece -> [heat, ends] last given to it
var _hot_spots: Array = []  # [where, heat] at each end of each leg, this frame
var _sparks: CPUParticles3D
var _spark_t := 0.0
var _strand_heat := 0.0
const SPARKS_FROM := 0.78  # heat at which the steel starts shedding sparks


func _init() -> void:
	for i in MAX_LEGS + 2:
		var sim: RopeSim = RopeSim.new()
		sim.env = env
		sim.setup(LEG_POINTS)
		sim.iterations = 4
		sim.bend = 0.6
		_sims.append(sim)
	_top_dirs.resize(MAX_LEGS + 2)
	_end_dirs.resize(MAX_LEGS + 2)
	_rests.resize(MAX_LEGS + 2)
	_seen.resize(MAX_LEGS + 2)
	_seen.fill(-10)
	leg_heat.resize(MAX_LEGS + 2)
	_feet.resize(MAX_LEGS)
	_offs.resize(MAX_LEGS)
	_frames.resize(LEG_POINTS)
	_lens.resize(LEG_POINTS)


## The crane's own idea of the ground and the load, so the legs land on the
## same things its rope does.
func use_env(e: RopeEnv) -> void:
	env = e
	for s in _sims:
		var sim: RopeSim = s
		sim.env = e


func _ready() -> void:
	# everything is strung up in world space, so no riding along with the crane
	top_level = true
	global_transform = Transform3D.IDENTITY
	var kit := Props.custom_model("crane_rigging")
	if kit == null:
		kit = _plain_kit()
	_ring = _piece(kit, "Ring")
	_bar = _piece(kit, "BarTube")
	_mid_clamp = _piece(kit, "BarMid")
	for i in 2:
		_clamps.append(_piece(kit, "BarEnd"))
	for i in MAX_LEGS:
		_ends.append(_piece(kit, "ChainEnd"))
	# two more for the pair that holds the bar up
	for i in MAX_LEGS + 2:
		_joins.append(_piece(kit, "JoinLink"))
		_wires.append(_piece(kit, "Wire"))
		_tops.append(_piece(kit, "WireTop"))
		_wire_ends.append(_piece(kit, "WireEnd"))
	_links = _run_of(kit, "Link", 400)
	# a loose wire is drawn a span at a time
	_strands = _run_of(kit, "Wire", (MAX_LEGS * (LEG_POINTS - 1) + 2 * (STAY_POINTS - 1)) * STRAND_BENDS)
	kit.free()
	_build_sparks()


## Plain stand-ins for the rigging pieces, for when the model isn't there.
static func _plain_kit() -> Node3D:
	var kit := Node3D.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.45, 0.46, 0.48)
	steel.metallic = 0.8
	steel.roughness = 0.4
	var shapes := {
		"Ring": _torus(0.06, 0.09),
		"BarTube": _rod(0.05, 1.0),
		"BarMid": _rod(0.08, 0.12),
		"BarEnd": _rod(0.07, 0.1),
		"ChainEnd": _torus(0.03, 0.05),
		"JoinLink": _torus(0.025, 0.04),
		"Wire": _rod(0.012, 1.0),
		"WireTop": _rod(0.02, 0.08),
		"WireEnd": _rod(0.02, 0.08),
		"Link": _torus(0.015, 0.03),
	}
	for name: String in shapes:
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = shapes[name]
		mi.mesh.surface_set_material(0, steel)
		kit.add_child(mi)
	return kit


static func _rod(r: float, length: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = length
	m.radial_segments = 8
	m.rings = 1
	return m


static func _torus(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 12
	m.ring_segments = 6
	return m


## Bright flecks spat off whatever's nearest to letting go.
func _build_sparks() -> void:
	_sparks = CPUParticles3D.new()
	var fleck := QuadMesh.new()
	fleck.size = Vector2(0.028, 0.028)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(2.2, 1.6, 0.8)
	fleck.material = mat
	_sparks.mesh = fleck
	_sparks.amount = 14
	_sparks.lifetime = 0.55
	_sparks.randomness = 0.6
	_sparks.direction = Vector3.UP
	_sparks.spread = 75.0
	_sparks.initial_velocity_min = 0.5
	_sparks.initial_velocity_max = 1.8
	_sparks.gravity = Vector3(0, -6.0, 0)
	_sparks.scale_amount_min = 0.5
	_sparks.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.98, 0.8, 1.0))
	ramp.set_color(1, Color(1.0, 0.3, 0.05, 0.0))
	ramp.add_point(0.45, Color(1.0, 0.7, 0.2, 1.0))
	_sparks.color_ramp = ramp
	_sparks.emitting = false
	_sparks.visible = true
	add_child(_sparks)


func _coat(per_instance: bool, mesh: Mesh) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Stress
	m.set_shader_parameter("per_instance", per_instance)
	if mesh != null:
		var box := mesh.get_aabb()
		m.set_shader_parameter("y_from", box.position.y)
		m.set_shader_parameter("y_to", box.position.y + maxf(box.size.y, 0.001))
	return m


## Shows a piece and tints it. ends: cooler through the middle of its length.
func _warm(mi: MeshInstance3D, heat: float, ends := 0.0) -> void:
	var m: ShaderMaterial = _heat_mats.get(mi)
	if m == null:
		return
	var was: Array = _heat_was.get(mi, [-1.0, -1.0])
	if absf(float(was[0]) - heat) < 0.002 and is_equal_approx(float(was[1]), ends):
		return
	_heat_was[mi] = [heat, ends]
	m.set_shader_parameter("heat", heat)
	m.set_shader_parameter("ends_hot", ends)
	# no second coat drawn at all while it's cold
	mi.material_overlay = m if heat > 0.01 else null


## Heat at a spot `u` of the way along a leg worked at `heat`: worst where it
## bears on its fittings, easing off through the middle.
static func _along(heat: float, u: float) -> float:
	return heat * (0.72 + 0.28 * pow(absf(u * 2.0 - 1.0), 1.5))


func _run_of(kit: Node3D, piece: String, most: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = (kit.find_child(piece, true, false) as MeshInstance3D).mesh
	mm.use_custom_data = true
	mm.instance_count = most
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	# they move every frame and never sit at the origin
	mmi.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	mmi.material_overlay = _coat(true, mm.mesh)
	add_child(mmi)
	return mmi


func _piece(kit: Node3D, piece: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var part := kit.find_child(piece, true, false) as MeshInstance3D
	if part != null:
		mi.mesh = part.mesh
		_heat_mats[mi] = _coat(false, part.mesh)
	mi.visible = false
	add_child(mi)
	return mi


## Hangs a load off the crane hook, given where the hook is, how it's turned,
## and the lifting eyes rigged: [middle with the hole along z, hole radius].
## wire: wire legs, not chain. apex: with the hoist rope slack, where the hook
## would be if every leg were tight; leave it out and the legs are tight.
func string_up(hook: Transform3D, eyes: Array, wire: bool, with_bar: bool, apex := Vector3.INF, delta := 1.0 / 60.0) -> void:
	for c in get_children():
		if c != _links and c != _strands and c != _sparks:
			(c as Node3D).visible = false
	_hot_spots.clear()
	if eyes.size() == 1:
		# no slings: the ring goes through the load's own eye
		_ring.visible = true
		_ring.global_transform = _ring_on(hook, _through(eyes[0], hook * BOWL))
	_stamp += 1
	_link_n = 0
	_strand_n = 0
	_pass = TIGHT
	if eyes.size() >= 2:
		eyes = eyes.slice(0, MAX_LEGS)
		_dt = clampf(delta, 1.0 / 240.0, 1.0 / 30.0)
		if apex.is_finite() and hook.origin.distance_squared_to(apex) > 0.0025:
			# how long everything is: strung up tight from an upright hook
			var z := hook.basis.z
			z.y = 0.0
			if z.length_squared() < 0.01:
				z = hook.basis.y
				z.y = 0.0
			z = z.normalized() if z.length_squared() > 0.0001 else Vector3.BACK
			_pass = MEASURE
			_string(Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), apex), eyes, wire, with_bar)
			_pass = LOOSE
		_string(hook, eyes, wire, with_bar)
	if _pass != LOOSE:
		_hang = Vector3.ZERO
		_bar_live = false
		_bar_pitch = 0.0
	_links.multimesh.visible_instance_count = _link_n
	_strands.multimesh.visible_instance_count = _strand_n
	_spit_sparks(delta)


## Sparks jump from one overworked fitting to another, a burst at a time.
func _spit_sparks(delta: float) -> void:
	var hot: Array = _hot_spots.filter(func(h: Array) -> bool: return float(h[1]) >= SPARKS_FROM)
	if hot.is_empty():
		_sparks.emitting = false
		_spark_t = 0.0
		return
	_spark_t -= delta
	if _spark_t <= 0.0 or not _sparks.emitting:
		var pick: Array = hot.pick_random()
		_sparks.global_position = pick[0]
		_spark_t = lerpf(0.5, 0.12, inverse_lerp(SPARKS_FROM, 1.0, float(pick[1])))
	_sparks.emitting = true


func _string(hook: Transform3D, eyes: Array, wire: bool, with_bar: bool) -> void:
	var pts: Array = eyes.map(func(e: Array) -> Vector3: return (e[0] as Transform3D).origin)
	var mid := Vector3.ZERO
	for p: Vector3 in pts:
		mid += p / pts.size()
	var ring := _ring_on(hook, mid)
	if _pass == LOOSE:
		ring = _ring_loose(hook, ring)
	if _pass != MEASURE:
		_ring.visible = true
		_ring.global_transform = ring
		_warm(_ring, ring_heat)
	# what each leg hangs on
	var tops: Array[Transform3D] = []
	tops.resize(eyes.size())
	if with_bar:
		_hang_bar(ring, pts, mid, tops)
	elif _pass == LOOSE:
		for i in eyes.size():
			tops[i] = _ring_foot(ring, _feet[i])
	else:
		# side by side round the bottom of the ring, so they don't cross
		var order: Array = range(pts.size())
		order.sort_custom(func(a: int, b: int) -> bool: return (pts[a] - pts[b]).dot(ring.basis.x) < 0.0)
		for k in order.size():
			var leg: int = order[k]
			_feet[leg] = (k - (order.size() - 1) * 0.5) * LEG_GAP
			tops[leg] = _ring_foot(ring, _feet[leg])
	for i in eyes.size():
		_leg(i, tops[i], eyes[i][0], eyes[i][1], wire)
	if _pass == LOOSE:
		# the ring swings to hang the way its legs fall away from it
		var pull := Vector3.ZERO
		if with_bar:
			pull = _top_dirs[MAX_LEGS] + _top_dirs[MAX_LEGS + 1]
		else:
			for i in eyes.size():
				pull += _top_dirs[i]
		_hang = _eased(_hang, pull if pull.length_squared() > 0.09 else Vector3.DOWN, 1.0 - exp(-10.0 * _dt))


## The ring with nothing pulling on it: still looped through the bowl, but
## hanging any way it likes, and lying down on whatever's under the hook.
func _ring_loose(hook: Transform3D, tight: Transform3D) -> Transform3D:
	var h := hook.orthonormalized()
	var bowl := h * BOWL
	if _hang == Vector3.ZERO:
		_hang = -tight.basis.y
	var up := -_lay(bowl, _hang, RING_HANG, 0.03, h.basis.z)
	var across := h.basis.x - up * h.basis.x.dot(up)
	if across.length_squared() < 0.01:
		across = h.basis.z - up * h.basis.z.dot(up)
	across = across.normalized()
	return Transform3D(Basis(up.cross(across), up, across), bowl + up * BOWL_R)


## Something `reach` long hanging from a spot along `dir`: the same, tipped up
## as far as it takes to lie on what's under it rather than go through.
## aside: the way to fall if it was hanging straight down.
func _lay(from: Vector3, dir: Vector3, reach: float, clear: float, aside: Vector3) -> Vector3:
	if from.y + dir.y * reach > env.ceiling:
		return dir
	var room := from.y - clear - env.support_y(from + dir * reach)
	if room >= -dir.y * reach:
		return dir
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length_squared() < 0.0004:
		flat = Vector3(aside.x, 0, aside.z)
	if flat.length_squared() < 0.0004:
		flat = Vector3.RIGHT
	var y := clampf(-room / reach, -1.0, 0.3)
	return flat.normalized() * sqrt(1.0 - y * y) + Vector3(0, y, 0)


## A direction turned part of the way toward another.
static func _eased(from: Vector3, to: Vector3, by: float) -> Vector3:
	if to.length_squared() < 0.000001:
		return from
	to = to.normalized()
	# near enough: leave it be, so what hangs off it can come to rest
	if from.distance_squared_to(to) < 0.000001:
		return from
	var d := from.lerp(to, by)
	return d.normalized() if d.length_squared() > 0.01 else to


## The spreader bar on its pair of wires, and what each leg hangs off under it.
func _hang_bar(ring: Transform3D, pts: Array, mid: Vector3, tops: Array[Transform3D]) -> void:
	var run := long_way(pts)
	var side := Vector3.UP.cross(run)
	var highest := -INF
	var half := 0.0
	for p: Vector3 in pts:
		highest = maxf(highest, p.y)
		half = maxf(half, absf((p - mid).dot(run)))
	half = clampf(half * 0.85, 0.4, 1.8)
	# under the ring, but never down among the load
	var top := _ring_foot(ring, 0.0).origin - Vector3(0, JOIN_DROP, 0)
	var bar := top - Vector3(0, clampf((top.y - highest) * 0.55, 0.35, 0.9), 0)
	var up := Vector3.UP
	var flip := 1.0 if run.dot(ring.basis.x) >= 0.0 else -1.0
	if _pass == MEASURE:
		_bar_drop = top.y - bar.y
		_bar_flip = flip
	elif _pass == LOOSE:
		flip = _bar_flip
		bar = _settle_bar(top, pts)
		# and it lies along whatever it's come down on
		var ends := PackedFloat32Array([0.0, 0.0])
		for e in 2:
			var end := bar + run * half * (1.0 if e == 0 else -1.0)
			ends[e] = maxf(env.support_y(end) + BAR_REST - end.y, 0.0)
		var pitch := asin(clampf((ends[0] - ends[1]) / half, -0.6, 0.6))
		_bar_pitch = lerpf(_bar_pitch, pitch, 1.0 - exp(-10.0 * _dt))
		run = run.rotated(side, -_bar_pitch)
		up = run.cross(side)
	var shown := _pass != MEASURE
	_warm(_bar, ring_heat * 0.6)
	_bar.visible = shown
	_bar.global_transform = Transform3D(Basis(-side, up, run * half * 2.0), bar)
	# a clamp's own axes, and the same turned so an eye's hole runs along z
	var held := Basis(-side, up, run)
	var eye := Basis(run, up, side)
	for e in 2:
		var sgn := 1.0 if e == 0 else -1.0
		var at := bar + run * half * sgn
		_clamps[e].visible = shown
		_warm(_clamps[e], ring_heat * 0.85)
		_clamps[e].global_transform = Transform3D(held, at)
		var foot := _ring_foot(ring, sgn * flip * LEG_GAP * 0.5)
		_leg(MAX_LEGS + e, foot, Transform3D(eye, at + up * BAR_EYE), BAR_HOLE, true)
	# share the legs out: the ones near an end off that clamp, the rest off the
	# clamp in the middle
	var groups := {-1: [], 0: [], 1: []}
	var along := 0.0
	for i in pts.size():
		var a: float = (pts[i] - mid).dot(run)
		var g := 0 if absf(a) < half * 0.6 else int(signf(a))
		groups[g].append(i)
		if g == 0:
			along += a
	for g: int in groups:
		var legs: Array = groups[g]
		if legs.is_empty():
			continue
		var at := bar + run * half * g
		var drop := BAR_EYE
		var hole := BAR_HOLE
		if g == 0:
			at = bar + run * along / legs.size()
			drop = MID_EYE
			hole = MID_HOLE
			_mid_clamp.visible = shown
			_warm(_mid_clamp, ring_heat * 0.85)
			_mid_clamp.global_transform = Transform3D(held, at)
		var under := Transform3D(eye, at - up * drop)
		legs.sort_custom(func(a: int, b: int) -> bool: return (pts[a] - pts[b]).dot(run) < 0.0)
		for k in legs.size():
			# two in one eye sit either side of the bottom of it
			var lean: float = (k - (legs.size() - 1) * 0.5) * 0.036
			tops[legs[k]] = _bite(under, hole, under.origin + run * lean - up * hole, -1.0)
	if _pass == MEASURE:
		for i in pts.size():
			_offs[i] = tops[i].origin - bar


## Where the middle of the bar comes to rest with the rigging loose: let
## down on its pair of wires as far as they and the legs under it allow, or
## onto whatever's in the way first.
func _settle_bar(top: Vector3, pts: Array) -> Vector3:
	var hung := top - Vector3(0, _bar_drop, 0)
	if not _bar_live or _bar_at.distance_squared_to(hung) > 9.0:
		_bar_live = true
		_bar_at = hung
		_bar_vel = Vector3.ZERO
		return hung
	var was := _bar_at
	_bar_vel.y -= 9.8 * _dt
	var b := was + _bar_vel * _dt
	for it in 2:
		var d := b - top
		if d.length_squared() > _bar_drop * _bar_drop:
			b = top + d.normalized() * _bar_drop
		for i in pts.size():
			var p: Vector3 = pts[i]
			var anchor := p - _offs[i]
			var reach := _rests[i] + JOIN_DROP
			d = b - anchor
			if d.length_squared() > reach * reach:
				b = anchor + d.normalized() * reach
		var fy := env.support_y(b) + BAR_REST
		if b.y < fy:
			b.y = fy
	_bar_vel = (b - was) / _dt * 0.9
	# lying still: stop it creeping
	if b.distance_squared_to(was) < 0.0000005:
		b = was
		_bar_vel = Vector3.ZERO
	_bar_at = b
	return b


## One leg, from what it hangs on down to its eye: a joining link, then chain
## or wire and the end fitting.
func _leg(i: int, top: Transform3D, eye: Transform3D, hole: float, wire: bool) -> void:
	var bite := _bite(eye, hole, top.origin, 0.35)
	if _pass == MEASURE:
		_rests[i] = maxf(top.origin.distance_to(bite.origin) - JOIN_DROP, 0.0)
		return
	if _pass == LOOSE and _loose_leg(i, top, eye, hole, wire):
		return
	var from := _join(i, top, bite.origin)
	if wire:
		_wire(i, from, bite)
	else:
		_chain(i, from, bite)


## The same with slack in it. The fittings swing on what they're looped
## through and the run between them goes where the rope sim puts it. Returns
## false if it's pulled out straight after all.
func _loose_leg(i: int, top: Transform3D, eye: Transform3D, hole: float, wire: bool) -> bool:
	var rest := _rests[i]
	# how much of it is stiff, at the top and at the bottom
	var k := 1.0
	var top_len := 0.0
	var end_len := CHAIN_END - HOOK_BITE
	if wire:
		k = minf(rest / (WIRE_END + WIRE_TOP + 0.05), 1.0)
		top_len = (WIRE_TOP + SHACKLE_BITE) * k
		end_len = (WIRE_END - SHACKLE_BITE) * k
	var flex := rest - top_len - end_len
	if flex < 0.15:
		return false
	var line := eye.origin - top.origin
	line = line.normalized() if line.length_squared() > 0.000001 else Vector3.DOWN
	var sim: RopeSim = _sims[i]
	if _seen[i] != _stamp - 1:
		sim.fresh = true
		_top_dirs[i] = line
		_end_dirs[i] = -line
	_seen[i] = _stamp

	var down := _lay(top.origin, _top_dirs[i], JOIN_DROP + top_len, 0.03, line)
	# the end fitting flops over onto whatever its eye's bolted to, but a chain's
	# hook can't fold flat against it
	var up := _lay(eye.origin, _end_dirs[i], hole + end_len, 0.03, -line)
	var out := eye.basis.inverse() * up
	var least := 0.06 if wire else 0.35
	if out.y < least:
		out.y = least
		up = (eye.basis * out).normalized()
	var bite := _bite(eye, hole, eye.origin + up, 0.35)
	var a := top.origin + down * (JOIN_DROP + top_len)
	var b := bite.origin + up * end_len
	sim.radius = 0.02 if wire else 0.03
	sim.set_span(STAY_POINTS if i >= MAX_LEGS else LEG_POINTS, flex)
	sim.step(a, b, _dt)
	if sim.taut:
		_top_dirs[i] = line
		_end_dirs[i] = -line
		return false
	var at := sim.pos
	var last := sim.count - 1
	var by := 1.0 - exp(-14.0 * _dt)
	# the fittings are heavier than the run between them: with slack to spare they
	# drop, rather than stand up on the end of it
	var heavy := Vector3.DOWN * 0.8 * clampf((flex - a.distance_to(b)) / (flex * 0.25), 0.0, 1.0)
	_top_dirs[i] = _eased(_top_dirs[i], (at[1] - a).normalized() + heavy, by)
	_end_dirs[i] = _eased(_end_dirs[i], (at[last - 1] - b).normalized() + heavy, by)

	var from := _join(i, top, top.origin + down)
	var end := _hung(up, bite.basis.z)
	if wire:
		_wire_ends[i].visible = true
		_wire_ends[i].global_transform = Transform3D(end.scaled_local(Vector3.ONE * k), bite.origin - up * SHACKLE_BITE * k)
		_tops[i].visible = true
		_tops[i].global_transform = Transform3D(_hung(-down, from.basis.z).scaled_local(Vector3.ONE * k), from.origin - down * WIRE_EYE * k)
		_warm(_wire_ends[i], leg_heat[i])
		_warm(_tops[i], leg_heat[i])
		for j in last:
			_strand_heat = _along(leg_heat[i], (j + 0.5) / last)
			_bent_strand(at[j - 1] if j > 0 else at[0] * 2.0 - at[1], at[j], at[j + 1], at[j + 2] if j + 1 < last else at[last] * 2.0 - at[last - 1])
	else:
		_ends[i].visible = true
		_ends[i].global_transform = Transform3D(end, bite.origin - up * HOOK_BITE)
		_warm(_ends[i], leg_heat[i])
		_drape_links(sim, from, end, flex, leg_heat[i])
	return true


## Chain links down a slack leg. Same count, spacing and quarter turns as
## _chain gives the leg pulled tight, only following the bends.
func _drape_links(sim: RopeSim, from: Transform3D, end: Basis, total: float, heat := 0.0) -> void:
	var at := sim.pos
	var last := sim.count - 1
	var gap := total - LINK_IN * 2.0
	var n := maxi(roundi(gap / LINK), 1)
	var pitch := gap / n
	# carry the end fitting's facing up the chain a span at a time, turning
	# it no more than each bend needs
	var frame := end
	var path := 0.0
	for j in range(last - 1, -1, -1):
		var d := at[j] - at[j + 1]
		var dist := d.length()
		_lens[j] = dist
		path += dist
		if dist > 0.0001:
			frame = _swung(frame, d / dist)
		_frames[j] = frame
	var top: Basis = _frames[0]
	var facing := top.x if n % 2 == 0 else top.z
	var twist := wrapf(facing.signed_angle_to(_hung(top.y, from.basis.z).z, top.y), -PI * 0.5, PI * 0.5)
	# the sim can leave it a shade short; share that out
	var squash := path / total
	var mm := _links.multimesh
	var span := 0
	var start := 0.0
	for j in n + 1:
		if _link_n >= mm.instance_count:
			break
		var s := (LINK_IN + pitch * j) * squash
		while span < last - 1 and s > start + _lens[span]:
			start += _lens[span]
			span += 1
		var f: Basis = _frames[span]
		var along := clampf((s - start) / maxf(_lens[span], 0.0001), 0.0, 1.0)
		var turn := twist * (1.0 - float(j) / n) + (PI * 0.5 if (n - j) % 2 == 0 else 0.0)
		mm.set_instance_transform(_link_n, Transform3D(Basis(f.y, turn) * f, at[span].lerp(at[span + 1], along)))
		var warm := _along(heat, float(j) / n)
		mm.set_instance_custom_data(_link_n, Color(warm, warm, fposmod(_link_n * 0.618, 1.0), 0.0))
		_link_n += 1


## A basis swung over the shortest way, so its y runs along `y`.
static func _swung(b: Basis, y: Vector3) -> Basis:
	var axis := b.y.cross(y)
	var s := axis.length()
	if s < 0.0001:
		return b if b.y.dot(y) > 0.0 else Basis(b.x, PI) * b
	return (Basis(axis / s, atan2(s, b.y.dot(y))) * b).orthonormalized()


## A span from p to q, bowed to run on smoothly from the ones either side.
func _bent_strand(before: Vector3, p: Vector3, q: Vector3, after: Vector3) -> void:
	if (p + q - before - after).length_squared() < 0.0004:
		_strand(p, q)
		return
	var from := p
	for k in range(1, STRAND_BENDS + 1):
		var to := p.cubic_interpolate(q, before, after, float(k) / STRAND_BENDS)
		_strand(from, to)
		from = to


## One piece of loose wire from p to q.
func _strand(p: Vector3, q: Vector3) -> void:
	var mm := _strands.multimesh
	if _strand_n >= mm.instance_count:
		return
	var d := q - p
	var dist := d.length()
	if dist < 0.0001:
		return
	var y := d / dist
	var x := y.cross(Vector3.UP)
	if x.length_squared() < 0.0025:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	# a touch over length, so there's no daylight at the bends
	mm.set_instance_transform(_strand_n, Transform3D(Basis(x, y * (dist + 0.01), x.cross(y)), p))
	mm.set_instance_custom_data(_strand_n, Color(_strand_heat, _strand_heat, fposmod(_strand_n * 0.618, 1.0), 0.0))
	_strand_n += 1


## Where something looped through an eye bears on it when it's pulled toward a
## spot: on the steel, y toward the middle of the eye, z along the steel.
## lowest: how far round toward the eye's own foot it can slide (-1 all the way).
static func _bite(eye: Transform3D, hole: float, toward: Vector3, lowest: float) -> Transform3D:
	var pull := eye.basis.inverse() * (toward - eye.origin)
	pull.z = 0.0
	pull = pull.normalized() if pull.length() > 0.001 else Vector3.UP
	if pull.y < lowest:
		pull = Vector3(sqrt(1.0 - lowest * lowest) * (1.0 if pull.x >= 0.0 else -1.0), lowest, 0)
	var y := eye.basis * -pull
	var z := eye.basis * Vector3(-pull.y, pull.x, 0)
	return Transform3D(Basis(y.cross(z), y, z), eye.origin - y * hole)


## Where the hook goes to hold a single eye by the ring, hanging along basis b.
static func hook_over(eye: Array, b: Basis) -> Vector3:
	var foot := _through(eye, (eye[0] as Transform3D).origin + b.y)
	return foot + b.y * (RING_FOOT - BOWL_R) - b * BOWL


## Where the ring's foot runs through an eye when it's pulled toward a spot.
static func _through(eye: Array, toward: Vector3) -> Vector3:
	var bite := _bite(eye[0], eye[1], toward, 0.0)
	return bite.origin + bite.basis.y * RING_TUBE


## Where the ring sits: its top inside the hook's bowl, square across the
## hook, and free to rock round the bowl toward the load.
static func _ring_on(hook: Transform3D, load_at: Vector3) -> Transform3D:
	var h := hook.orthonormalized()
	var bowl := h * BOWL
	var pull := h.basis.inverse() * (load_at - bowl)
	pull.x = 0.0
	pull.y = minf(pull.y, -maxf(absf(pull.z) * 0.5, 0.1))
	var up := (h.basis * -pull).normalized()
	var across := h.basis.x
	return Transform3D(Basis(up.cross(across), up, across), bowl + up * BOWL_R)


## A spot on the inside of the ring's foot, turned `round` radians from the
## bottom. z runs along the ring's steel there.
static func _ring_foot(ring: Transform3D, round: float) -> Transform3D:
	var at := Vector3(0.1 * sin(round) * (1.0 + 0.08 * cos(round)), -RING_MID - 0.135 * cos(round), 0)
	var inward := (Vector3(0, -RING_MID, 0) - at).normalized()
	var z := ring.basis * Vector3(-inward.y, inward.x, 0)
	var y := ring.basis * inward
	return Transform3D(Basis(y.cross(z), y, z), ring * (at + inward * RING_TUBE))


## Puts a joining link on the ring. Returns the inside of its bottom, with z
## along the steel there for the next piece to hang on.
func _join(i: int, foot: Transform3D, to: Vector3) -> Transform3D:
	var b := _hung(foot.origin - to, foot.basis.z)
	_joins[i].visible = true
	_joins[i].global_transform = Transform3D(b, foot.origin)
	_warm(_joins[i], leg_heat[i])
	_hot_spots.append([foot.origin - b.y * JOIN_DROP * 0.5, leg_heat[i]])
	return Transform3D(Basis(-b.z, b.y, b.x), foot.origin - b.y * JOIN_DROP)


## Y the way `up` goes, and z as near as can be along `grip`, the steel that
## the piece is looped over.
static func _hung(up: Vector3, grip: Vector3) -> Basis:
	var y := up.normalized()
	var z := grip - y * grip.dot(y)
	if z.length() < 0.05:
		z = y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK)
	z = z.normalized()
	return Basis(y.cross(z), y, z)


## The way the hook points are strung out, on the flat.
static func long_way(pts: Array) -> Vector3:
	var mid := Vector3.ZERO
	for p: Vector3 in pts:
		mid += p / pts.size()
	var xx := 0.0
	var zz := 0.0
	var xz := 0.0
	for p: Vector3 in pts:
		var d := p - mid
		xx += d.x * d.x
		zz += d.z * d.z
		xz += d.x * d.z
	var a := 0.5 * atan2(2.0 * xz, xx - zz)
	return Vector3(cos(a), 0, sin(a))


## A wire leg from the link it hangs on to the eye it's shackled to.
func _wire(i: int, from: Transform3D, bite: Transform3D) -> void:
	var up := from.origin - bite.origin
	var length := up.length()
	# a very short leg shrinks its fittings to suit
	var k := minf(length / (WIRE_END + WIRE_TOP + 0.05), 1.0)
	var end := _hung(up, bite.basis.z)
	var to := bite.origin - end.y * SHACKLE_BITE * k
	_wire_ends[i].visible = true
	_wire_ends[i].global_transform = Transform3D(end.scaled_local(Vector3.ONE * k), to)
	_tops[i].visible = true
	_tops[i].global_transform = Transform3D(_hung(up, from.basis.z).scaled_local(Vector3.ONE * k), from.origin + end.y * WIRE_EYE * k)
	_warm(_wire_ends[i], leg_heat[i])
	_warm(_tops[i], leg_heat[i])
	_warm(_wires[i], leg_heat[i], 1.0)
	_hot_spots.append([to + end.y * WIRE_END * k, leg_heat[i]])
	_wires[i].visible = true
	_wires[i].global_transform = Transform3D(end.scaled_local(Vector3(1, length - (WIRE_END + WIRE_TOP) * k, 1)), to + end.y * WIRE_END * k)


## A chain leg, the same.
func _chain(i: int, from: Transform3D, bite: Transform3D) -> void:
	var up := from.origin - bite.origin
	var end := _hung(up, bite.basis.z)
	var to := bite.origin - end.y * HOOK_BITE
	_ends[i].visible = true
	_ends[i].global_transform = Transform3D(end, to)
	_warm(_ends[i], leg_heat[i])
	_hot_spots.append([to + end.y * CHAIN_END, leg_heat[i]])
	# the first link hangs on what's above, the last one holds the end fitting,
	# and the ones between share out whatever's left over
	var first := from.origin - end.y * LINK_IN
	var gap := (first - to).dot(end.y) - CHAIN_END - LINK_IN
	if gap < 0.0:
		return
	var n := maxi(roundi(gap / LINK), 1)
	var pitch := gap / n
	# every other link is turned a quarter; counting up from the end fitting,
	# the top one may not match what it hangs on, so the chain twists to suit
	var top := end.x if n % 2 == 0 else end.z
	var twist := wrapf(top.signed_angle_to(_hung(end.y, from.basis.z).z, end.y), -PI * 0.5, PI * 0.5)
	for j in n + 1:
		if _link_n >= _links.multimesh.instance_count:
			break
		var turn := twist * (1.0 - float(j) / n) + (PI * 0.5 if (n - j) % 2 == 0 else 0.0)
		_links.multimesh.set_instance_transform(_link_n, Transform3D(Basis(end.y, turn) * end, first - end.y * pitch * j))
		var warm := _along(leg_heat[i], float(j) / n)
		_links.multimesh.set_instance_custom_data(_link_n, Color(warm, warm, fposmod(_link_n * 0.618, 1.0), 0.0))
		_link_n += 1
