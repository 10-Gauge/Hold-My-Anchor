class_name Rigging
extends Node3D
## What hangs between the crane's hook and the load: a master ring looped
## through the hook, a joining link for each leg, then chain
## legs with grab hooks, or wire legs with shackles once the crew own the
## four-leg bridle, and the striped spreader bar on top of that. The pieces
## come out of models/custom/crane_rigging.glb; legs run along Y.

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


func _ready() -> void:
	# everything is strung up in world space, so no riding along with the crane
	top_level = true
	global_transform = Transform3D.IDENTITY
	var kit := Props.custom_model("crane_rigging")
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
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = (kit.find_child("Link", true, false) as MeshInstance3D).mesh
	mm.instance_count = 400
	mm.visible_instance_count = 0
	_links = MultiMeshInstance3D.new()
	_links.multimesh = mm
	# the links move every frame and never sit at the origin
	_links.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	add_child(_links)
	kit.free()


func _piece(kit: Node3D, piece: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var part := kit.find_child(piece, true, false) as MeshInstance3D
	if part != null:
		mi.mesh = part.mesh
	mi.visible = false
	add_child(mi)
	return mi


## Hangs a load off the crane hook, given where the hook is, how it's turned,
## and the lifting eyes rigged: [middle with the hole along z, hole radius].
## wire: wire legs, not chain.
func string_up(hook: Transform3D, eyes: Array, wire: bool, with_bar: bool) -> void:
	for c in get_children():
		if c != _links:
			(c as Node3D).visible = false
	var links := 0
	if eyes.size() >= 2:
		eyes = eyes.slice(0, MAX_LEGS)
		var pts: Array = eyes.map(func(e: Array) -> Vector3: return (e[0] as Transform3D).origin)
		var mid := Vector3.ZERO
		for p: Vector3 in pts:
			mid += p / pts.size()
		var ring := _ring_on(hook, mid)
		_ring.visible = true
		_ring.global_transform = ring
		# what each leg hangs on
		var tops: Array[Transform3D] = []
		tops.resize(eyes.size())
		if with_bar:
			_hang_bar(ring, pts, mid, tops)
		else:
			# side by side round the bottom of the ring, so they don't cross
			var order: Array = range(pts.size())
			order.sort_custom(func(a: int, b: int) -> bool: return (pts[a] - pts[b]).dot(ring.basis.x) < 0.0)
			for k in order.size():
				tops[order[k]] = _ring_foot(ring, (k - (order.size() - 1) * 0.5) * LEG_GAP)
		for i in eyes.size():
			var bite := _bite(eyes[i][0], eyes[i][1], tops[i].origin, 0.35)
			var from := _join(i, tops[i], bite.origin)
			if wire:
				_wire(i, from, bite)
			else:
				links = _chain(i, from, bite, links)
	_links.multimesh.visible_instance_count = links


## The spreader bar on its pair of wires, and what each leg hangs off under it.
func _hang_bar(ring: Transform3D, pts: Array, mid: Vector3, tops: Array[Transform3D]) -> void:
	var run := _long_way(pts)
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
	_bar.visible = true
	_bar.global_transform = Transform3D(Basis(-side, Vector3.UP, run * half * 2.0), bar)
	# a clamp's own axes, and the same turned so an eye's hole runs along z
	var held := Basis(-side, Vector3.UP, run)
	var eye := Basis(run, Vector3.UP, side)
	var flip := 1.0 if run.dot(ring.basis.x) >= 0.0 else -1.0
	for e in 2:
		var sgn := 1.0 if e == 0 else -1.0
		var at := bar + run * half * sgn
		_clamps[e].visible = true
		_clamps[e].global_transform = Transform3D(held, at)
		var foot := _ring_foot(ring, sgn * flip * LEG_GAP * 0.5)
		var bite := _bite(Transform3D(eye, at + Vector3(0, BAR_EYE, 0)), BAR_HOLE, foot.origin, 0.35)
		_wire(MAX_LEGS + e, _join(MAX_LEGS + e, foot, bite.origin), bite)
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
			_mid_clamp.visible = true
			_mid_clamp.global_transform = Transform3D(held, at)
		var under := Transform3D(eye, at - Vector3(0, drop, 0))
		legs.sort_custom(func(a: int, b: int) -> bool: return (pts[a] - pts[b]).dot(run) < 0.0)
		for k in legs.size():
			# two in one eye sit either side of the bottom of it
			var lean: float = (k - (legs.size() - 1) * 0.5) * 0.036
			tops[legs[k]] = _bite(under, hole, under.origin + run * lean - Vector3(0, hole, 0), -1.0)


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
static func _long_way(pts: Array) -> Vector3:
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
	_wires[i].visible = true
	_wires[i].global_transform = Transform3D(end.scaled_local(Vector3(1, length - (WIRE_END + WIRE_TOP) * k, 1)), to + end.y * WIRE_END * k)


## A chain leg, the same. Returns how many links are in use so far.
func _chain(i: int, from: Transform3D, bite: Transform3D, used: int) -> int:
	var up := from.origin - bite.origin
	var end := _hung(up, bite.basis.z)
	var to := bite.origin - end.y * HOOK_BITE
	_ends[i].visible = true
	_ends[i].global_transform = Transform3D(end, to)
	# the first link hangs on what's above, the last one holds the end fitting,
	# and the ones between share out whatever's left over
	var first := from.origin - end.y * LINK_IN
	var gap := (first - to).dot(end.y) - CHAIN_END - LINK_IN
	if gap < 0.0:
		return used
	var n := maxi(roundi(gap / LINK), 1)
	var pitch := gap / n
	# every other link is turned a quarter; counting up from the end fitting,
	# the top one may not match what it hangs on, so the chain twists to suit
	var top := end.x if n % 2 == 0 else end.z
	var twist := wrapf(top.signed_angle_to(_hung(end.y, from.basis.z).z, end.y), -PI * 0.5, PI * 0.5)
	for j in n + 1:
		if used >= _links.multimesh.instance_count:
			break
		var turn := twist * (1.0 - float(j) / n) + (PI * 0.5 if (n - j) % 2 == 0 else 0.0)
		_links.multimesh.set_instance_transform(used, Transform3D(Basis(end.y, turn) * end, first - end.y * pitch * j))
		used += 1
	return used
