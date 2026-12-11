class_name DigField
extends Node3D
## The diggable patch of mudflat round the barge: a grid of mud heights that
## shovels and the excavator really carve into.
##
## Every dig takes mud out where the blade went in and the spoil lands where
## it's thrown. Mud won't stand steeper than its angle of repose, so walls
## slump into the hole and a deep hole has to be dug wide. Buried salvage is
## solid: the blade stops on top of it and mud that slides off it ends up in
## the trench. How free a piece is depends on how much mud is actually left
## over it and down its sides.
##
## The host runs every edit and sends the changed patch of heights to the
## clients, so everyone stands on exactly the same ground.

const CELL := 0.25
const W := 256            # cells along x
const D := 224            # cells along z
const NX := W + 1         # height samples along x
const NZ := D + 1
## local xz of the first sample (the field's own position is the centre)
const HALF := Vector2(W * CELL * 0.5, D * CELL * 0.5)
## where the field sits on the flats (centre), in the spot's own space
const CENTRE := Vector2(0.0, -2.0)
const FLOOR := -3.4       # bedrock: nobody digs deeper than this
const REPOSE := 0.24      # steepest step between neighbouring samples (~44 degrees)
const HEAP_MAX := 0.6     # spoil heaps don't pile higher than this
const CHUNK := 32         # cells per collision chunk
## how far round a buried piece counts as "its sides" when working out how dug it is
const RING := 0.6
## mud left on top of a piece when it's buried
const COVER := 0.1
const MOUND := 0.16
## how far in from the edge of a buried piece's box the blade can still go down beside it
const EDGE := 0.3

signal reset_done
## the mud's moved somewhere (fired once a frame at most)
signal changed

## goes up every time the field's wiped, so the host knows to reshape it
var generation := 0
var _h := PackedFloat32Array()
## lowest each sample can go: bedrock, or the top of something buried under it
var _floor := PackedFloat32Array()
var _img: Image
var _tex: ImageTexture
var _mesh: MeshInstance3D
var _body: StaticBody3D
var _chunks: Array[CollisionShape3D] = []
var _dirty_chunks := {}
var _tex_dirty := false
var material: ShaderMaterial


func _init() -> void:
	name = "DigField"
	position = Vector3(CENTRE.x, 0.0, CENTRE.y)
	_h.resize(NX * NZ)
	_floor.resize(NX * NZ)
	_fill_floor()
	_img = Image.create_empty(NX, NZ, false, Image.FORMAT_RF)
	_tex = ImageTexture.create_from_image(_img)

	var plane := PlaneMesh.new()
	plane.size = Vector2(W * CELL, D * CELL)
	plane.subdivide_width = W - 1
	plane.subdivide_depth = D - 1
	# the mud moves in the vertex shader; keep it from being culled when it's dug deep
	plane.custom_aabb = AABB(Vector3(-HALF.x, FLOOR - 0.5, -HALF.y), Vector3(HALF.x * 2.0, -FLOOR + HEAP_MAX + 1.0, HALF.y * 2.0))
	_mesh = MeshInstance3D.new()
	_mesh.name = "Mud"
	_mesh.mesh = plane
	add_child(_mesh)

	_body = StaticBody3D.new()
	_body.name = "MudCollider"
	add_child(_body)
	for cz in D / CHUNK:
		for cx in W / CHUNK:
			var cs := CollisionShape3D.new()
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			cs.shape = shape
			_body.add_child(cs)
			_chunks.append(cs)
	_mark_all()
	_stake_out()


## A rope line on stakes all the way round the edge, so it's plain where the
## mud's soft: weathered posts with orange tops and a sagging orange rope
## between them, low enough to step over.
func _stake_out() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var out := HALF + Vector2(0.15, 0.15)
	var corners := [Vector2(-out.x, -out.y), Vector2(out.x, -out.y), Vector2(out.x, out.y), Vector2(-out.x, out.y)]
	var spots: Array[Vector3] = []
	for c in 4:
		var a: Vector2 = corners[c]
		var b: Vector2 = corners[(c + 1) % 4]
		var n := maxi(int(round(a.distance_to(b) / 3.2)), 1)
		for i in n:
			var q := a.lerp(b, float(i) / n)
			spots.append(Vector3(q.x, 0, q.y))

	var stake := CylinderMesh.new()
	stake.top_radius = 0.045
	stake.bottom_radius = 0.055
	stake.height = 1.0
	stake.radial_segments = 6
	stake.material = Build.mat(Color(0.55, 0.42, 0.28), 0.9, 0.0, Build.Pattern.WOOD)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.05
	cap.bottom_radius = 0.06
	cap.height = 0.22
	cap.radial_segments = 6
	cap.material = Build.mat(Color(1.0, 0.42, 0.05), 0.7)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.022
	rope.bottom_radius = 0.022
	rope.height = 1.0
	rope.radial_segments = 5
	rope.material = Build.mat(Color(1.0, 0.5, 0.1), 0.8)

	var tops: Array[Vector3] = []
	var posts := _multi(stake, spots.size(), "Stakes")
	var caps := _multi(cap, spots.size(), "StakeTops")
	for i in spots.size():
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.07, 0.07), 0, rng.randf_range(-0.07, 0.07)))
		posts.set_instance_transform(i, Transform3D(lean, spots[i] + lean * Vector3(0, 0.35, 0)))
		caps.set_instance_transform(i, Transform3D(lean, spots[i] + lean * Vector3(0, 0.82, 0)))
		tops.append(spots[i] + lean * Vector3(0, 0.62, 0))
	# two straight pieces per span make a sag in the middle
	var ropes := _multi(rope, spots.size() * 2, "Rope")
	for i in tops.size():
		var a: Vector3 = tops[i]
		var b: Vector3 = tops[(i + 1) % tops.size()]
		var mid := (a + b) * 0.5 - Vector3(0, 0.12, 0)
		for k in 2:
			var p: Vector3 = a if k == 0 else mid
			var q: Vector3 = mid if k == 0 else b
			var along := q - p
			var y := along.normalized()
			var x := y.cross(Vector3.UP).normalized()
			if x.length() < 0.1:
				x = Vector3.RIGHT
			var z := x.cross(y)
			var basis := Basis(x, y * along.length(), z)
			ropes.set_instance_transform(i * 2 + k, Transform3D(basis, (p + q) * 0.5))


func _multi(mesh: Mesh, count: int, label: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.name = label
	mi.multimesh = mm
	add_child(mi)
	return mm


## Hands the field its look: a copy of the flats material told to read heights.
func set_material(mat: ShaderMaterial) -> void:
	material = mat
	material.set_shader_parameter("field_mesh", true)
	material.set_shader_parameter("field_height", _tex)
	material.set_shader_parameter("field_size", Vector2(W * CELL, D * CELL))
	_mesh.material_override = material


## The rectangle the flat ground should leave out for us, in the spot's space.
static func rect() -> Rect2:
	return Rect2(CENTRE - HALF, HALF * 2.0)


func _process(_delta: float) -> void:
	_flush()


func _flush() -> void:
	if _tex_dirty:
		_tex_dirty = false
		_tex.update(_img)
	if _dirty_chunks.is_empty():
		return
	for c in _dirty_chunks.keys():
		_rebuild_chunk(int(c))
	_dirty_chunks.clear()
	changed.emit()


## Collision for one chunk: a plain triangle mesh of the mud (a scaled height
## map isn't reliable under every physics engine).
func _rebuild_chunk(c: int) -> void:
	var cx := c % (W / CHUNK)
	var cz := c / (W / CHUNK)
	var faces := PackedVector3Array()
	faces.resize(CHUNK * CHUNK * 6)
	var k := 0
	for z in range(cz * CHUNK, cz * CHUNK + CHUNK):
		var z0 := z * CELL - HALF.y
		var z1 := z0 + CELL
		for x in range(cx * CHUNK, cx * CHUNK + CHUNK):
			var i := z * NX + x
			var x0 := x * CELL - HALF.x
			var x1 := x0 + CELL
			var a := Vector3(x0, _h[i], z0)
			var b := Vector3(x1, _h[i + 1], z0)
			var d := Vector3(x0, _h[i + NX], z1)
			var e := Vector3(x1, _h[i + NX + 1], z1)
			faces[k] = a
			faces[k + 1] = b
			faces[k + 2] = d
			faces[k + 3] = b
			faces[k + 4] = e
			faces[k + 5] = d
			k += 6
	(_chunks[c].shape as ConcavePolygonShape3D).set_faces(faces)


func _mark(x0: int, z0: int, x1: int, z1: int) -> void:
	x0 = clampi(x0, 0, NX - 1)
	z0 = clampi(z0, 0, NZ - 1)
	x1 = clampi(x1, 0, NX - 1)
	z1 = clampi(z1, 0, NZ - 1)
	for z in range(z0, z1 + 1):
		var row := z * NX
		for x in range(x0, x1 + 1):
			_img.set_pixel(x, z, Color(_h[row + x], 0, 0))
	# a sample on a chunk edge belongs to both chunks
	var per_row := W / CHUNK
	for cz in range(maxi((z0 - 1) / CHUNK, 0), mini(z1 / CHUNK, D / CHUNK - 1) + 1):
		for cx in range(maxi((x0 - 1) / CHUNK, 0), mini(x1 / CHUNK, W / CHUNK - 1) + 1):
			_dirty_chunks[cz * per_row + cx] = true
	_tex_dirty = true


func _mark_all() -> void:
	_mark(0, 0, NX - 1, NZ - 1)


# --- Reading ----------------------------------------------------------------------------

## Global position -> sample coordinates (fractional).
func _to_grid(global: Vector3) -> Vector2:
	var l := to_local(global)
	return Vector2((l.x + HALF.x) / CELL, (l.z + HALF.y) / CELL)


func _grid_to_global(gx: float, gz: float, y: float = 0.0) -> Vector3:
	return to_global(Vector3(gx * CELL - HALF.x, y, gz * CELL - HALF.y))


func contains(global: Vector3) -> bool:
	var g := _to_grid(global)
	return g.x >= 1.0 and g.y >= 1.0 and g.x <= NX - 2 and g.y <= NZ - 2


## Height of the mud under a point given in the field's parent space (the
## world root), measured from the untouched flats. 0 off the edge.
func height_local(p: Vector3) -> float:
	var gx := (p.x - position.x + HALF.x) / CELL
	var gz := (p.z - position.z + HALF.y) / CELL
	if gx < 0.0 or gz < 0.0 or gx > NX - 1 or gz > NZ - 1:
		return 0.0
	var x0 := mini(int(gx), NX - 2)
	var z0 := mini(int(gz), NZ - 2)
	var i := z0 * NX + x0
	var a := lerpf(_h[i], _h[i + 1], gx - x0)
	var b := lerpf(_h[i + NX], _h[i + NX + 1], gx - x0)
	return lerpf(a, b, gz - z0)


## Height of the mud at a global xz (the untouched flats off the edge of the
## field), in the scene: the flats themselves drop away under the barge as
## the tide lifts her.
func height_at(global: Vector3) -> float:
	var g := _to_grid(global)
	if g.x < 0.0 or g.y < 0.0 or g.x > NX - 1 or g.y > NZ - 1:
		return to_global(Vector3.ZERO).y
	var x0 := mini(int(g.x), NX - 2)
	var z0 := mini(int(g.y), NZ - 2)
	var fx := g.x - x0
	var fz := g.y - z0
	var i := z0 * NX + x0
	var a := lerpf(_h[i], _h[i + 1], fx)
	var b := lerpf(_h[i + NX], _h[i + NX + 1], fx)
	return to_global(Vector3(0, lerpf(a, b, fz), 0)).y


# --- Editing (host) ---------------------------------------------------------------------

## Scoops mud out round a point: a bowl `radius` across and `depth` deep in
## the middle. Returns [cubic metres taken, patch rect as Rect2i].
func dig(at: Vector3, radius: float, depth: float) -> Array:
	var g := _to_grid(at)
	var r := radius / CELL
	var x0 := maxi(int(floor(g.x - r)), 1)
	var x1 := mini(int(ceil(g.x + r)), NX - 2)
	var z0 := maxi(int(floor(g.y - r)), 1)
	var z1 := mini(int(ceil(g.y + r)), NZ - 2)
	if x0 > x1 or z0 > z1:
		return [0.0, Rect2i()]
	# the blade goes in where it hits the surface, not from some fixed level
	var removed := 0.0
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			# a ragged edge, not a perfect bowl
			var d := Vector2(x - g.x, z - g.y).length() / r * randf_range(0.85, 1.12)
			if d >= 1.0:
				continue
			var w := (1.0 - d * d)
			w *= w
			var i := z * NX + x
			var nh := maxf(_h[i] - depth * w * randf_range(0.85, 1.1), _floor[i])
			if nh < _h[i]:
				removed += _h[i] - nh
				_h[i] = nh
	var area := Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)
	area = _relax(area.grow(int(ceil(depth / REPOSE)) + 2))
	_mark(area.position.x, area.position.y, area.end.x - 1, area.end.y - 1)
	return [removed * CELL * CELL, area]


## Drops `volume` cubic metres of spoil in a heap round a point.
func dump(at: Vector3, volume: float, radius: float = 0.95) -> Rect2i:
	var g := _to_grid(at)
	var r := radius / CELL
	var x0 := maxi(int(floor(g.x - r)), 1)
	var x1 := mini(int(ceil(g.x + r)), NX - 2)
	var z0 := maxi(int(floor(g.y - r)), 1)
	var z1 := mini(int(ceil(g.y + r)), NZ - 2)
	if x0 > x1 or z0 > z1 or volume <= 0.0:
		return Rect2i()
	var weights := {}
	var total := 0.0
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x - g.x, z - g.y).length() / r
			if d >= 1.0:
				continue
			var w := (1.0 - d * d)
			weights[z * NX + x] = w
			total += w
	if total <= 0.0:
		return Rect2i()
	var per := volume / (CELL * CELL) / total
	for i in weights.keys():
		_h[i] = minf(_h[i] + per * float(weights[i]), HEAP_MAX)
	var area := _relax(Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1).grow(4))
	_mark(area.position.x, area.position.y, area.end.x - 1, area.end.y - 1)
	return area


## Lets over-steep mud slide downhill until it stands at its angle of repose.
## Returns the area it touched.
func _relax(area: Rect2i) -> Rect2i:
	var x0 := maxi(area.position.x, 1)
	var z0 := maxi(area.position.y, 1)
	var x1 := mini(area.end.x - 1, NX - 2)
	var z1 := mini(area.end.y - 1, NZ - 2)
	var offsets := [1, -1, NX, -NX]
	for pass_i in 10:
		var moved := false
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				var i := z * NX + x
				for o in offsets:
					var j: int = i + o
					var diff := _h[i] - _h[j]
					if diff <= REPOSE:
						continue
					# the top of a buried piece doesn't slump, only the mud on it
					var give := minf((diff - REPOSE) * 0.5, _h[i] - _floor[i])
					if give <= 0.0005:
						continue
					_h[i] -= give
					_h[j] += give
					moved = true
		if not moved:
			break
		# the slide can creep outwards
		x0 = maxi(x0 - 1, 1)
		z0 = maxi(z0 - 1, 1)
		x1 = mini(x1 + 1, NX - 2)
		z1 = mini(z1 + 1, NZ - 2)
	# the outer edge stays level with the flats round it
	return Rect2i(x0 - 1, z0 - 1, x1 - x0 + 3, z1 - z0 + 3)


## The sea fills every hole in again, apart from round things still buried.
## `keep` holds [global centre, yaw, half size xz, margin] per buried piece.
func silt_up(keep: Array) -> void:
	for z in NZ:
		for x in NX:
			var p := _grid_to_global(x, z)
			var kept := false
			for k in keep:
				if _in_box(p, k, float(k[3])):
					kept = true
					break
			if not kept:
				_h[z * NX + x] = 0.0
	_mark_all()


## Bedrock under each sample: FLOOR in the middle, rising to the surface over
## the last couple of metres to the edge so there's never a cliff at the
## field's border with nothing behind it.
var _base_floor := PackedFloat32Array()
const EDGE_RAMP := 2.5


func _fill_floor() -> void:
	if _base_floor.size() != NX * NZ:
		_base_floor.resize(NX * NZ)
		for z in NZ:
			for x in NX:
				var edge := minf(minf(x, NX - 1 - x), minf(z, NZ - 1 - z)) * CELL
				_base_floor[z * NX + x] = lerpf(0.0, FLOOR, clampf((edge - CELL) / EDGE_RAMP, 0.0, 1.0))
	_floor = _base_floor.duplicate()


## Back to untouched flats (another spot, or a fresh game).
func reset() -> void:
	_h.fill(0.0)
	_fill_floor()
	_mark_all()
	generation += 1
	reset_done.emit()


# --- Buried salvage (host) --------------------------------------------------------------

static func _box(s: Variant, size: Vector3) -> Array:
	var xf: Transform3D = s.global_transform
	return [xf.origin, xf.basis.get_euler().y, Vector2(size.x * 0.5, size.z * 0.5)]


## Is global p (xz) inside a piece's footprint grown by margin?
static func _in_box(p: Vector3, box: Array, margin: float) -> bool:
	var c: Vector3 = box[0]
	var yaw: float = box[1]
	var half: Vector2 = box[2]
	var dx := p.x - c.x
	var dz := p.z - c.z
	var lx := cos(yaw) * dx - sin(yaw) * dz
	var lz := sin(yaw) * dx + cos(yaw) * dz
	return absf(lx) <= half.x + margin and absf(lz) <= half.y + margin


## Distance outside the footprint (0 inside).
static func _box_dist(p: Vector3, box: Array) -> float:
	var c: Vector3 = box[0]
	var yaw: float = box[1]
	var half: Vector2 = box[2]
	var dx := p.x - c.x
	var dz := p.z - c.z
	var lx := absf(cos(yaw) * dx - sin(yaw) * dz) - half.x
	var lz := absf(sin(yaw) * dx + cos(yaw) * dz) - half.y
	return Vector2(maxf(lx, 0.0), maxf(lz, 0.0)).length()


## Samples (as grid indices) inside a box grown by margin.
func _samples_near(box: Array, margin: float) -> PackedInt32Array:
	var half: Vector2 = box[2]
	var reach := half.length() + margin
	var g := _to_grid(box[0])
	var r := reach / CELL
	var out := PackedInt32Array()
	for z in range(maxi(int(g.y - r), 1), mini(int(g.y + r) + 1, NZ - 1)):
		for x in range(maxi(int(g.x - r), 1), mini(int(g.x + r) + 1, NX - 1)):
			if _in_box(_grid_to_global(x, z), box, margin):
				out.append(z * NX + x)
	return out


func _sample_global(i: int) -> Vector3:
	return _grid_to_global(i % NX, i / NX)


## Rebuilds which samples sit on top of something buried. Call whenever a
## piece is buried or comes free.
func set_floors(items: Array) -> void:
	_fill_floor()
	for s in items:
		var box := _box(s, s.size)
		var top: float = s.top_y()
		# the blade stops on the middle of it; round the edge of its box the
		# body is mostly narrower than the box, so mud can come out right down
		# beside it
		var inner := box.duplicate()
		var half: Vector2 = box[2]
		inner[2] = Vector2(maxf(half.x - EDGE, half.x * 0.5), maxf(half.y - EDGE, half.y * 0.5))
		for i in _samples_near(inner, 0.0):
			_floor[i] = maxf(_floor[i], top + 0.02)
			if _h[i] < _floor[i]:
				_h[i] = _floor[i]


## A freshly buried piece: fill in whatever hole was there and heap a low
## mound of mud over it so the crew can spot it. If it was already part dug
## (a saved game, or coming back to a spot) open up a trench to match.
func bury(s: Variant) -> void:
	var box := _box(s, s.size)
	var top: float = s.top_y()
	var spread := 1.6
	for i in _samples_near(box, spread + 1.0):
		var p := _sample_global(i)
		var out := _box_dist(p, box)
		var bump := 1.0 - smoothstep(0.0, spread, out)
		var mound := maxf(top + COVER, 0.0) + MOUND * bump * (0.7 + 0.3 * sin(p.x * 3.1 + p.z * 2.3))
		_h[i] = maxf(mound * bump, 0.0) if out > 0.0 else top + COVER + MOUND
	var dug: float = s.dig
	if dug > 0.0:
		var depth: float = (s.size.y as float) * dug * 0.75
		for i in _samples_near(box, RING + 0.5):
			var out := _box_dist(_sample_global(i), box)
			if out <= 0.0:
				_h[i] = top + 0.02 if dug > 0.3 else _h[i]
			else:
				_h[i] = minf(_h[i], top - depth * (1.0 - smoothstep(RING, RING + 0.5, out)))
	var area := _area_round(box, spread + 2.0)
	area = _relax(area)
	_mark(area.position.x, area.position.y, area.end.x - 1, area.end.y - 1)


## Something's just come up out of the ground: the space it filled is a hole now.
func vacate(s: Variant) -> void:
	var box := _box(s, s.size)
	var bottom: float = s.top_y() - (s.size.y as float)
	for i in _samples_near(box, 0.0):
		_floor[i] = _base_floor[i]
		_h[i] = maxf(bottom, _floor[i])
	var area := _relax(_area_round(box, 1.0))
	_mark(area.position.x, area.position.y, area.end.x - 1, area.end.y - 1)


func _area_round(box: Array, margin: float) -> Rect2i:
	var half: Vector2 = box[2]
	var r := (half.length() + margin) / CELL
	var g := _to_grid(box[0])
	return Rect2i(int(g.x - r), int(g.y - r), int(2.0 * r) + 2, int(2.0 * r) + 2)


## How dug out a buried piece is, 0..1: the mud cleared off its top counts a
## bit, the trench down its sides counts most.
func exposure(s: Variant) -> float:
	var box := _box(s, s.size)
	var top: float = s.top_y()
	var deep: float = (s.size.y as float) * 0.55
	var top_sum := 0.0
	var top_n := 0
	var side_sum := 0.0
	var side_n := 0
	for i in _samples_near(box, RING):
		var p := _sample_global(i)
		if _box_dist(p, box) <= 0.0:
			top_sum += 1.0 - clampf((_h[i] - top - 0.03) / (COVER + MOUND), 0.0, 1.0)
			top_n += 1
		else:
			side_sum += clampf((top - _h[i]) / deep, 0.0, 1.0)
			side_n += 1
	var t := top_sum / maxf(top_n, 1)
	var sd := side_sum / maxf(side_n, 1)
	return clampf(t * 0.25 + sd * 0.75, 0.0, 1.0)


## Is the mud cleared away from a rigging point (global position)? Points on
## top need the mud off the top; points on the sides need digging down to.
func point_clear(s: Variant, p: Vector3) -> bool:
	var box := _box(s, s.size)
	var top: float = s.top_y()
	var on_top := p.y >= top - 0.12
	var g := _to_grid(p)
	var r := 0.55 / CELL
	var sum := 0.0
	var n := 0
	for z in range(maxi(int(g.y - r), 1), mini(int(g.y + r) + 1, NZ - 1)):
		for x in range(maxi(int(g.x - r), 1), mini(int(g.x + r) + 1, NX - 1)):
			var q := _grid_to_global(x, z)
			if Vector2(q.x - p.x, q.z - p.z).length() > 0.55:
				continue
			var inside := _box_dist(q, box) <= 0.0
			if inside != on_top:
				continue
			sum += _h[z * NX + x]
			n += 1
	if n == 0:
		return false
	return sum / n <= p.y + 0.06


# --- Sync -------------------------------------------------------------------------------

## The heights inside a patch, to send to the clients.
func patch(area: Rect2i) -> PackedFloat32Array:
	var a := area.intersection(Rect2i(0, 0, NX, NZ))
	var out := PackedFloat32Array()
	out.resize(a.size.x * a.size.y)
	var k := 0
	for z in range(a.position.y, a.end.y):
		for x in range(a.position.x, a.end.x):
			out[k] = _h[z * NX + x]
			k += 1
	return out


func clip(area: Rect2i) -> Rect2i:
	return area.intersection(Rect2i(0, 0, NX, NZ))


func apply_patch(area: Rect2i, heights: PackedFloat32Array) -> void:
	if heights.size() != area.size.x * area.size.y or area.size.x <= 0:
		return
	var k := 0
	for z in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			_h[z * NX + x] = heights[k]
			k += 1
	_mark(area.position.x, area.position.y, area.end.x - 1, area.end.y - 1)


## The whole field, packed small for someone joining (or after the sea's been in).
func pack() -> PackedByteArray:
	var raw := _h.to_byte_array()
	return raw.compress(FileAccess.COMPRESSION_ZSTD)


func unpack(data: PackedByteArray) -> void:
	var raw := data.decompress(NX * NZ * 4, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != NX * NZ * 4:
		return
	_h = raw.to_float32_array()
	_mark_all()
