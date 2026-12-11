class_name Solid
extends RefCounted
## Collision shapes cut from the models themselves, so things are solid where
## they're drawn. Loads that get swung about are wrapped in a few convex
## hulls; scenery that never moves can use its own triangles.

const DETAIL := 0.02  # points closer together than this count as one
const THIN := 0.03    # nothing's thinner than this, or it can't be a hull

static var _ways := PackedVector3Array()
static var _known := {}


## Every triangle drawn under a node, in the node's own space (or its
## parent's). Hidden pieces and anything whose name has a word in `skip` are left out.
static func faces(model: Node3D, in_parent := false, skip: Array = []) -> PackedVector3Array:
	var out := PackedVector3Array()
	for piece in _pieces(model, in_parent, skip):
		out.append_array((piece[1] as Transform3D) * (piece[0] as Mesh).get_faces())
	return out


## Each mesh drawn under a node, with where it goes.
static func _pieces(model: Node3D, in_parent := false, skip: Array = []) -> Array:
	var out := []
	var todo: Array = [[model, model.transform if in_parent else Transform3D.IDENTITY]]
	while not todo.is_empty():
		var n: Array = todo.pop_back()
		var node := n[0] as Node3D
		var mi := node as MeshInstance3D
		if mi != null and mi.mesh != null:
			out.append([mi.mesh, n[1]])
		for c in node.get_children():
			if not (c is Node3D) or not (c as Node3D).visible or c is CollisionObject3D:
				continue
			if skip.any(func(w: String) -> bool: return w in str(c.name)):
				continue
			todo.append([c, (n[1] as Transform3D) * (c as Node3D).transform])
	return out


## Convex hulls round a lump of triangles: one for each cell of a grid laid
## over it, so hollows and steps in the outline stay open. within: anything
## sticking out past this doesn't count.
static func hulls(tris: PackedVector3Array, cells := Vector3i.ONE, within := AABB()) -> Array[ConvexPolygonShape3D]:
	var out: Array[ConvexPolygonShape3D] = []
	if tris.is_empty():
		return out
	var lo := tris[0]
	var hi := tris[0]
	for p in tris:
		lo = lo.min(p)
		hi = hi.max(p)
	if within.has_volume():
		lo = lo.max(within.position)
		hi = hi.min(within.end)
	var step := (hi - lo) / Vector3(cells)
	var held: Array[Dictionary] = []
	held.resize(cells.x * cells.y * cells.z)
	for i in held.size():
		held[i] = {}
	for i in range(0, tris.size(), 3):
		var a := tris[i]
		var b := tris[i + 1]
		var c := tris[i + 2]
		var tlo := a.min(b).min(c)
		var thi := a.max(b).max(c)
		if tlo.x > hi.x or tlo.y > hi.y or tlo.z > hi.z or thi.x < lo.x or thi.y < lo.y or thi.z < lo.z:
			continue
		var from := _cell(tlo, lo, step, cells)
		var to := _cell(thi, lo, step, cells)
		for x in range(from.x, to.x + 1):
			for y in range(from.y, to.y + 1):
				for z in range(from.z, to.z + 1):
					var cut := PackedVector3Array([a, b, c])
					var at := lo + step * Vector3(x, y, z)
					if from != to or tlo.x < lo.x or tlo.y < lo.y or tlo.z < lo.z or thi.x > hi.x or thi.y > hi.y or thi.z > hi.z:
						cut = _clip(cut, at, at + step)
					var points := held[(x * cells.y + y) * cells.z + z]
					for p in cut:
						points[Vector3i((p / DETAIL).round())] = p
	for points in held:
		if points.size() < 4:
			continue
		var shape := ConvexPolygonShape3D.new()
		shape.points = _outermost(points.values())
		out.append(shape)
	return out


static func _cell(p: Vector3, lo: Vector3, step: Vector3, cells: Vector3i) -> Vector3i:
	var at := Vector3i.ZERO
	for k in 3:
		at[k] = clampi(int((p[k] - lo[k]) / maxf(step[k], 0.0001)), 0, cells[k] - 1)
	return at


## What's left of a polygon inside a box.
static func _clip(poly: PackedVector3Array, lo: Vector3, hi: Vector3) -> PackedVector3Array:
	for k in 3:
		for side: Array in [[1.0, lo[k]], [-1.0, -hi[k]]]:
			var kept := PackedVector3Array()
			for i in poly.size():
				var p := poly[i]
				var q := poly[(i + 1) % poly.size()]
				var dp: float = p[k] * side[0] - side[1]
				var dq: float = q[k] * side[0] - side[1]
				if dp >= 0.0:
					kept.append(p)
				if (dp >= 0.0) != (dq >= 0.0):
					kept.append(p.lerp(q, dp / (dp - dq)))
			poly = kept
			if poly.is_empty():
				return poly
	return poly


## The points furthest out each way: plenty for a hull, and few enough to be quick.
static func _outermost(points: Array) -> PackedVector3Array:
	if _ways.is_empty():
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				for z in [-1, 0, 1]:
					if x != 0 or y != 0 or z != 0:
						_ways.append(Vector3(x, y, z).normalized())
		for i in 40:
			var y := 1.0 - (i + 0.5) / 20.0
			var r := sqrt(1.0 - y * y)
			_ways.append(Vector3(cos(i * 2.39996) * r, y, sin(i * 2.39996) * r))
	var keep := {}
	for way in _ways:
		var best: Vector3 = points[0]
		var far := -INF
		for p: Vector3 in points:
			var d := way.dot(p)
			if d > far:
				far = d
				best = p
		keep[best] = true
	var out := PackedVector3Array(keep.keys())
	# a flat sheet gets a bit of thickness
	var box := AABB(out[0], Vector3.ZERO)
	for p in out:
		box = box.expand(p)
	for k in 3:
		if box.size[k] < THIN:
			var off := Vector3.ZERO
			off[k] = (THIN - box.size[k]) * 0.5
			var thick := PackedVector3Array()
			for p in out:
				thick.append(p + off)
				thick.append(p - off)
			out = thick
	return out


## Anything that doesn't come up this far is stepped over, not walked into.
const STEP_OVER := 0.35
## Nobody gets out this far, so the backdrop stays a backdrop.
const REACH := 110.0
## Small lumps get a hull; anything bigger can be hollow, so keeps its own triangles.
const LUMP := 2.2
## How long to spend on it in any one frame.
const FRAME_USEC := 1500
## The physics has to chew through each body's shapes as it's added, so they go
## in batches of about this many triangles. A hull's as much work as this many.
const BATCH := 3000
const HULL_WORK := 150


## Makes everything standing on the ground (at `ground`) in a group of scenery
## solid, where it's drawn. Leaves out weed and ropes (marked "soft"), and
## anything that's been given its own colliders. Does a little each frame so
## nobody notices. on: whether what's made should be solid yet.
static func scenery(group: Node3D, ground: float, on: Callable) -> void:
	var body := StaticBody3D.new()
	var weight := 0
	var since := Time.get_ticks_usec()
	for c in group.get_children():
		if weight >= BATCH or Time.get_ticks_usec() - since > FRAME_USEC:
			if weight > 0:
				_place(body, group, on)
				body = StaticBody3D.new()
				weight = 0
			await Engine.get_main_loop().process_frame
			if not is_instance_valid(group):
				body.free()
				return
			since = Time.get_ticks_usec()
			if not is_instance_valid(c):
				continue
		weight += _add_item(body, c as Node3D, ground)
	_place(body, group, on)


static func _place(body: StaticBody3D, group: Node3D, on: Callable) -> void:
	body.name = "Solid"
	if not on.call():
		body.process_mode = Node.PROCESS_MODE_DISABLED
	group.add_child(body, true)


## One thing's shape, and roughly how much work it'll be for the physics.
static func _add_item(body: StaticBody3D, item: Node3D, ground: float) -> int:
	if item == null or item is CollisionObject3D or not item.visible or item.has_meta("soft"):
		return 0
	if not item.find_children("*", "CollisionObject3D", true, false).is_empty():
		return 0
	var pieces := _pieces(item, true)
	if pieces.is_empty():
		return 0
	var box := _box(pieces[0])
	for piece in pieces:
		box = box.merge(_box(piece))
	var near := Vector3.ZERO.clamp(box.position, box.end)
	# most of what's lying about is too low to matter: don't look closer
	if box.end.y < ground + STEP_OVER or Vector2(near.x, near.z).length() > REACH:
		return 0
	if box.get_longest_axis_size() > LUMP:
		var tris := faces(item, true)
		var skin := ConcavePolygonShape3D.new()
		skin.set_faces(tris)
		_add(body, skin)
		return HULL_WORK + tris.size() / 3
	var points := PackedVector3Array()
	var top := -INF
	for piece in pieces:
		points.append_array((piece[1] as Transform3D) * _corners(piece[0]))
	for p in points:
		top = maxf(top, p.y)
	if top < ground + STEP_OVER:
		return 0
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	_add(body, hull)
	return HULL_WORK


static func _box(piece: Array) -> AABB:
	return (piece[1] as Transform3D) * (piece[0] as Mesh).get_aabb()


## A mesh's outermost points. Remembered for the ones off disk, as there's a
## lot of the same few rocks and barrels about.
static func _corners(mesh: Mesh) -> PackedVector3Array:
	if _known.has(mesh):
		return _known[mesh]
	var hull := mesh.create_convex_shape(true, false)
	var points := hull.points if hull != null else mesh.get_faces()
	if points.size() > 60:
		points = _outermost(points)
	if not mesh.resource_path.is_empty():
		_known[mesh] = points
	return points


static func _add(body: StaticBody3D, shape: Shape3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)


## Machinery that moves gets a body on a layer only the crew bump into, so a
## swinging cab or a digger driving by nudges people but never throws a load.
const CREW_ONLY := 2

static func moving(node: Node3D, shapes: Array) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = "Solid"
	body.sync_to_physics = false
	body.collision_layer = CREW_ONLY
	body.collision_mask = 0
	for shape: Shape3D in shapes:
		_add(body, shape)
	node.add_child(body)
	return body
