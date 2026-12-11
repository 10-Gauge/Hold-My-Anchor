class_name Rigging
extends Node3D
## What hangs between the crane's hook and the load: a master ring, then chain
## legs with grab hooks, or wire legs with shackles once the crew own the
## four-leg bridle, and the striped spreader bar on top of that. The pieces
## come out of models/custom/crane_rigging.glb; legs run along Y.

const RING_DROP := 0.2  # from the hook to where the legs hang off the ring
const LINK := 0.088
const CHAIN_END := 0.27  # how much of a leg its end fitting takes up
const WIRE_END := 0.31
const WIRE_TOP := 0.16
const BAR_EYE := 0.2  # from the middle of the bar to the eyes above and below
const TUBE := 0.05  # a little inside the tube's own radius, so the eye grips it
const MAX_LEGS := 4

var _ring: MeshInstance3D
var _links: MultiMeshInstance3D
var _ends: Array[MeshInstance3D] = []
var _wires: Array[MeshInstance3D] = []
var _tops: Array[MeshInstance3D] = []
var _wire_ends: Array[MeshInstance3D] = []
var _bar: MeshInstance3D
var _clamps: Array[MeshInstance3D] = []


func _ready() -> void:
	# everything is strung up in world space, so no riding along with the crane
	top_level = true
	global_transform = Transform3D.IDENTITY
	var kit := Props.custom_model("crane_rigging")
	_ring = _piece(kit, "Ring")
	_bar = _piece(kit, "BarTube")
	for i in 2:
		_clamps.append(_piece(kit, "BarEnd"))
	for i in MAX_LEGS:
		_ends.append(_piece(kit, "ChainEnd"))
	# two more wires for the pair that holds the bar up
	for i in MAX_LEGS + 2:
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
	mi.mesh = (kit.find_child(piece, true, false) as MeshInstance3D).mesh
	mi.visible = false
	add_child(mi)
	return mi


## Hangs a load's hook points off the crane hook. wire: wire legs, not chain.
func string_up(hook: Vector3, pts: Array, wire: bool, with_bar: bool) -> void:
	for c in get_children():
		if c != _links:
			(c as Node3D).visible = false
	var links := 0
	if pts.size() >= 2:
		var run := _long_way(pts)
		var side := Vector3.UP.cross(run)
		_ring.visible = true
		_ring.global_transform = Transform3D(Basis(run, Vector3.UP, -side), hook)
		var top := hook - Vector3(0, RING_DROP, 0)
		var mid := Vector3.ZERO
		var highest := -INF
		for p: Vector3 in pts:
			mid += p / pts.size()
			highest = maxf(highest, p.y)
		var half := 0.0
		if with_bar:
			for p: Vector3 in pts:
				half = maxf(half, absf((p - mid).dot(run)))
			half = clampf(half * 0.85, 0.4, 1.8)
			# under the ring, but never down among the load
			var bar := top - Vector3(0, clampf((top.y - highest) * 0.55, 0.35, 0.9), 0)
			_bar.visible = true
			_bar.global_transform = Transform3D(Basis(-side, Vector3.UP, run * half * 2.0), bar)
			for i in 2:
				var out := run * (half if i == 0 else -half)
				_clamps[i].visible = true
				_clamps[i].global_transform = Transform3D(Basis(-side, Vector3.UP, run), bar + out)
				_wire(MAX_LEGS + i, top, bar + out + Vector3(0, BAR_EYE, 0), run)
			top = bar - Vector3(0, BAR_EYE, 0)
		for i in mini(pts.size(), MAX_LEGS):
			var p: Vector3 = pts[i]
			var from := top
			if with_bar:
				var along := (p - mid).dot(run)
				if absf(along) < half * 0.6:
					# a point in the middle hangs straight off the tube
					from += run * along + Vector3(0, BAR_EYE - TUBE, 0)
				else:
					from += run * half * signf(along)
			if wire:
				_wire(i, from, p, run)
			else:
				links = _chain(i, from, p, run, links)
	_links.multimesh.visible_instance_count = links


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


## Y up the leg from `to` to `from`.
static func _along(from: Vector3, to: Vector3, run: Vector3) -> Basis:
	var y := (from - to).normalized()
	var z := run.cross(y)
	if z.length() < 0.05:
		z = Vector3.UP.cross(run)
	z = (z - y * z.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


func _wire(i: int, from: Vector3, to: Vector3, run: Vector3) -> void:
	var b := _along(from, to, run)
	var length := from.distance_to(to)
	# a very short leg shrinks its fittings to suit
	var k := minf(length / (WIRE_END + WIRE_TOP + 0.05), 1.0)
	_wire_ends[i].visible = true
	_wire_ends[i].global_transform = Transform3D(b.scaled_local(Vector3.ONE * k), to)
	_tops[i].visible = true
	_tops[i].global_transform = Transform3D(b.scaled_local(Vector3.ONE * k), from)
	_wires[i].visible = true
	_wires[i].global_transform = Transform3D(b.scaled_local(Vector3(1, length - (WIRE_END + WIRE_TOP) * k, 1)), to + b.y * WIRE_END * k)


## Returns how many links are in use so far.
func _chain(i: int, from: Vector3, to: Vector3, run: Vector3, used: int) -> int:
	var b := _along(from, to, run)
	var length := from.distance_to(to)
	_ends[i].visible = true
	_ends[i].global_transform = Transform3D(b, to)
	var n := maxi(ceili((length - CHAIN_END) / LINK), 0)
	var turned := Basis(b.z, b.y, -b.x)
	for j in n:
		if used >= _links.multimesh.instance_count:
			break
		# the top link sits on the ring; any slack in the count is taken up at the hook
		_links.multimesh.set_instance_transform(used, Transform3D(b if j % 2 == 1 else turned, from - b.y * LINK * (j + 0.35)))
		used += 1
	return used
