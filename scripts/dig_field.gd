class_name DigField
extends Node3D
## The soft mud of a spot, 280 x 128 m of it: a grid of mud heights that
## shovels and the excavator really carve into. Most of it is never touched,
## so it only gets a mesh and real collision in the 8 m chunks someone has
## actually dug; the rest is the open flats.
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
const W := 1120           # cells along x (280 m)
const D := 512            # cells along z (128 m)
const NX := W + 1         # height samples along x
const NZ := D + 1
## local xz of the first sample (the field's own position is the centre)
const HALF := Vector2(W * CELL * 0.5, D * CELL * 0.5)
## where the field sits on the flats (centre), in the spot's own space
const CENTRE := Vector2(0.0, -2.0)
const FLOOR := -3.4       # bedrock: nobody digs deeper than this
const REPOSE := 0.24      # steepest step between neighbouring samples (~44 degrees)
const HEAP_MAX := 0.6     # spoil heaps don't pile higher than this
const CHUNK := 32         # cells per chunk (8 m square)
const CX := W / CHUNK
const CZ := D / CHUNK
## how far round a buried piece counts as "its sides" when working out how dug it is
const RING := 0.6
## mud left on top of a piece when it's buried
const COVER := 0.1
const MOUND := 0.16
## how far in from the edge of a buried piece's box the blade can still go down beside it
const EDGE := 0.3
## the blade stops this far under the top of a buried piece, so its top shows
## through the mud wherever its body stands that high, and where it doesn't
## (a car's bonnet under the roof line) there's still mud, never a hole
const SKIN := 0.12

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
var _body: StaticBody3D
## One shape per chunk. Untouched chunks are a plain box under the flats and
## draw nothing (the open flats show through); only once a spade's been in
## does a chunk get its own mud mesh and a proper collision surface.
var _shapes: Array[CollisionShape3D] = []
var _active := {}  # chunk -> MeshInstance3D
var _flat_box: BoxShape3D
var _chunk_mesh: PlaneMesh
var _mask_img: Image
## which chunks have their own mud (the flats leave a hole for those)
var mask: ImageTexture
var _mask_dirty := false
var _dirty_chunks := {}
var _tex_dirty := false
## sample rect that's changed since the last flush, and the one before (for whoever settles things on the mud)
var _changed_area := Rect2i()
var _last_changed := Rect2i()
var material: ShaderMaterial


func _init() -> void:
	name = "DigField"
	position = Vector3(CENTRE.x, 0.0, CENTRE.y)
	_h.resize(NX * NZ)
	_fill_floor()
	_img = Image.create_empty(NX, NZ, false, Image.FORMAT_RF)
	_tex = ImageTexture.create_from_image(_img)
	_mask_img = Image.create_empty(CX, CZ, false, Image.FORMAT_R8)
	mask = ImageTexture.create_from_image(_mask_img)

	_chunk_mesh = PlaneMesh.new()
	_chunk_mesh.size = Vector2(CHUNK * CELL, CHUNK * CELL)
	_chunk_mesh.subdivide_width = CHUNK - 1
	_chunk_mesh.subdivide_depth = CHUNK - 1
	# the mud moves in the vertex shader; keep it from being culled when it's dug deep
	var half_chunk := CHUNK * CELL * 0.5
	_chunk_mesh.custom_aabb = AABB(Vector3(-half_chunk, FLOOR - 0.5, -half_chunk), Vector3(half_chunk * 2.0, -FLOOR + HEAP_MAX + 1.0, half_chunk * 2.0))

	_flat_box = BoxShape3D.new()
	_flat_box.size = Vector3(CHUNK * CELL, 2.0, CHUNK * CELL)
	_body = StaticBody3D.new()
	_body.name = "MudCollider"
	add_child(_body)
	for c in CX * CZ:
		var cs := CollisionShape3D.new()
		cs.shape = _flat_box
		cs.position = _chunk_centre(c) + Vector3(0, -1.0, 0)
		_body.add_child(cs)
		_shapes.append(cs)


func _chunk_centre(c: int) -> Vector3:
	var cx := c % CX
	var cz := c / CX
	return Vector3((cx + 0.5) * CHUNK * CELL - HALF.x, 0.0, (cz + 0.5) * CHUNK * CELL - HALF.y)


## Hands the field its look: a copy of the flats material told to read heights.
func set_material(mat: ShaderMaterial) -> void:
	material = mat
	material.set_shader_parameter("field_mesh", true)
	material.set_shader_parameter("field_height", _tex)
	material.set_shader_parameter("field_size", Vector2(W * CELL, D * CELL))
	material.set_shader_parameter("cut_offset", CENTRE)
	for c in _active:
		(_active[c] as MeshInstance3D).material_override = material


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
	if _mask_dirty:
		_mask_dirty = false
		mask.update(_mask_img)
	_last_changed = _changed_area
	_changed_area = Rect2i()
	changed.emit()


## What moved in the last change, in the field's parent space (the world root).
func changed_rect() -> Rect2:
	var a := _last_changed
	if a.size.x <= 0:
		return rect()
	return Rect2(Vector2(a.position.x * CELL - HALF.x, a.position.y * CELL - HALF.y) + CENTRE, Vector2(a.size.x, a.size.y) * CELL)


## A chunk with any mud moved in it gets a mesh and collision of its own; one
## that's back to untouched flats goes back to being part of the open ground.
func _rebuild_chunk(c: int) -> void:
	var cx := c % CX
	var cz := c / CX
	var touched := false
	for z in range(cz * CHUNK, cz * CHUNK + CHUNK + 1):
		var row := z * NX
		for x in range(cx * CHUNK, cx * CHUNK + CHUNK + 1):
			if _h[row + x] != 0.0:
				touched = true
				break
		if touched:
			break
	if not touched:
		_deactivate(c)
		return
	_activate(c)
	# a plain triangle mesh of the mud (a scaled height map isn't reliable
	# under every physics engine)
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
	(_shapes[c].shape as ConcavePolygonShape3D).set_faces(faces)


func _activate(c: int) -> void:
	if _active.has(c):
		return
	var centre := _chunk_centre(c)
	var mi := MeshInstance3D.new()
	mi.name = "Mud%d" % c
	mi.mesh = _chunk_mesh
	mi.position = centre
	if material != null:
		mi.material_override = material
	mi.set_instance_shader_parameter("chunk_offset", Vector2(centre.x, centre.z))
	add_child(mi)
	_active[c] = mi
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	_shapes[c].shape = shape
	_shapes[c].position = Vector3.ZERO
	_mask_img.set_pixel(c % CX, c / CX, Color(1, 0, 0))
	_mask_dirty = true


func _deactivate(c: int) -> void:
	if not _active.has(c):
		return
	(_active[c] as Node).queue_free()
	_active.erase(c)
	_shapes[c].shape = _flat_box
	_shapes[c].position = _chunk_centre(c) + Vector3(0, -1.0, 0)
	_mask_img.set_pixel(c % CX, c / CX, Color(0, 0, 0))
	_mask_dirty = true


## How many chunks have been dug into (tests and the debug overlay).
func active_chunks() -> int:
	return _active.size()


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
	for cz in range(maxi((z0 - 1) / CHUNK, 0), mini(z1 / CHUNK, CZ - 1) + 1):
		for cx in range(maxi((x0 - 1) / CHUNK, 0), mini(x1 / CHUNK, CX - 1) + 1):
			_dirty_chunks[cz * CX + cx] = true
	_tex_dirty = true
	var area := Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)
	_changed_area = area if _changed_area.size.x <= 0 else _changed_area.merge(area)


## After a change to lots of the field at once: the whole height picture in
## one go, and every chunk that had mud of its own (plus `also`) looked at again.
func _mark_bulk(also: Array = []) -> void:
	_img.set_data(NX, NZ, false, Image.FORMAT_RF, _h.to_byte_array())
	_tex_dirty = true
	for c in _active:
		_dirty_chunks[c] = true
	for c in also:
		_dirty_chunks[c] = true
	_changed_area = Rect2i(0, 0, NX, NZ)


# --- Reading ----------------------------------------------------------------------------

## Global position -> sample coordinates (fractional).
func _to_grid(global: Vector3) -> Vector2:
	var l := to_local(global)
	return Vector2((l.x + HALF.x) / CELL, (l.z + HALF.y) / CELL)


func _grid_to_global(gx: float, gz: float, y: float = 0.0) -> Vector3:
	return to_global(Vector3(gx * CELL - HALF.x, y, gz * CELL - HALF.y))


func contains(global: Vector3) -> bool:
	if not is_visible_in_tree():
		return false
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
	var kept := {}
	for k in keep:
		for i in _samples_near(k, float(k[3])):
			kept[i] = true
	for c in _active:
		var cx := int(c) % CX
		var cz := int(c) / CX
		for z in range(cz * CHUNK, cz * CHUNK + CHUNK + 1):
			var row := z * NX
			for x in range(cx * CHUNK, cx * CHUNK + CHUNK + 1):
				if not kept.has(row + x):
					_h[row + x] = 0.0
	_mark_bulk()


## Bedrock under each sample: FLOOR in the middle, rising to the surface over
## the last few metres to the edge so the soft mud thins out into the packed
## flats instead of stopping at a cliff.
var _base_floor := PackedFloat32Array()
const EDGE_RAMP := 4.0
## [field-local xz, radius] of rock, wreck and junk sat on the mud: packed
## solid under them, the spade won't go in
var _pins: Array = []


func _build_base_floor() -> void:
	_base_floor.resize(NX * NZ)
	_base_floor.fill(FLOOR)
	var band := int(ceil((EDGE_RAMP + CELL) / CELL)) + 1
	for z in NZ:
		var row := z * NX
		var edge_z := mini(z, NZ - 1 - z)
		var xs: Array = range(NX) if edge_z < band else range(band) + range(NX - band, NX)
		for x in xs:
			var edge := mini(edge_z, mini(x, NX - 1 - x)) * CELL
			_base_floor[row + x] = lerpf(0.0, FLOOR, clampf((edge - CELL) / EDGE_RAMP, 0.0, 1.0))
	for p in _pins:
		_apply_pin(p[0], p[1])


func _apply_pin(at: Vector2, radius: float) -> void:
	var gx := (at.x + HALF.x) / CELL
	var gz := (at.y + HALF.y) / CELL
	var r := radius / CELL
	for z in range(maxi(int(gz - r), 0), mini(int(gz + r) + 2, NZ)):
		for x in range(maxi(int(gx - r), 0), mini(int(gx + r) + 2, NX)):
			if Vector2(x - gx, z - gz).length() <= r:
				_base_floor[z * NX + x] = 0.0
				if _floor.size() == NX * NZ:
					_floor[z * NX + x] = maxf(_floor[z * NX + x], 0.0)


func _fill_floor() -> void:
	if _base_floor.size() != NX * NZ:
		_build_base_floor()
	_floor = _base_floor.duplicate()


## Ground that can't be dug: whatever's sat on the mud there (a rock, an old
## wreck) is in the way. `at` is in the field's parent space (the world root).
func pin(at: Vector3, radius: float) -> void:
	var l := Vector2(at.x - position.x, at.z - position.z)
	if absf(l.x) > HALF.x + radius or absf(l.y) > HALF.y + radius:
		return
	_pins.append([l, radius])
	_apply_pin(l, radius)


## Something's buried right where a rock was pinned: the piece wins, the
## ground round it is diggable again.
func _unpin(box: Array, margin: float) -> void:
	var band := int(ceil((EDGE_RAMP + CELL) / CELL)) + 1
	for i in _samples_near(box, margin):
		if _base_floor[i] != 0.0:
			continue
		var x := i % NX
		var z := i / NX
		var edge := mini(mini(z, NZ - 1 - z), mini(x, NX - 1 - x))
		var base := FLOOR if edge >= band else lerpf(0.0, FLOOR, clampf((edge * CELL - CELL) / EDGE_RAMP, 0.0, 1.0))
		_base_floor[i] = base
		if _floor[i] == 0.0:
			_floor[i] = base


## A new spot's scenery is coming: forget the last one's rocks.
func clear_pins() -> void:
	if _pins.is_empty():
		return
	_pins.clear()
	_build_base_floor()
	_fill_floor()


## Back to untouched flats (another spot, or a fresh game).
func reset() -> void:
	_h.fill(0.0)
	_fill_floor()
	_mark_bulk()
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
		# never pushes mud up: a floor only stops the blade going lower
		for i in _samples_near(inner, 0.0):
			_floor[i] = maxf(_floor[i], minf(top - SKIN, _h[i]))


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
	_unpin(box, spread + 1.0)
	var dug: float = s.dig
	if dug > 0.0:
		var depth: float = (s.size.y as float) * dug * 0.75
		for i in _samples_near(box, RING + 0.5):
			var out := _box_dist(_sample_global(i), box)
			if out <= 0.0:
				_h[i] = top - SKIN if dug > 0.3 else _h[i]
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


## The dug part of the field, packed small for someone joining (or after the
## sea's been in): only chunks that have mud of their own, the rest is flats.
func pack() -> PackedByteArray:
	_flush()
	var ids := PackedInt32Array()
	var heights := PackedFloat32Array()
	for c in _active:
		var cx := int(c) % CX
		var cz := int(c) / CX
		ids.append(int(c))
		for z in range(cz * CHUNK, cz * CHUNK + CHUNK + 1):
			var row := z * NX + cx * CHUNK
			heights.append_array(_h.slice(row, row + CHUNK + 1))
	# deflate: unpack doesn't know the size up front, and Godot only unpacks
	# deflate and gzip without it (zstd came through as garbage on a joiner)
	return var_to_bytes([ids, heights]).compress(FileAccess.COMPRESSION_DEFLATE)


func unpack(data: PackedByteArray) -> void:
	var raw := data.decompress_dynamic(64 * 1024 * 1024, FileAccess.COMPRESSION_DEFLATE)
	var v: Variant = bytes_to_var(raw)
	if not (v is Array) or (v as Array).size() != 2:
		return
	var ids := PackedInt32Array(v[0])
	var heights := PackedFloat32Array(v[1])
	var per := (CHUNK + 1) * (CHUNK + 1)
	if heights.size() != ids.size() * per:
		return
	_h.fill(0.0)
	var k := 0
	for c in ids:
		if c < 0 or c >= CX * CZ:
			k += per
			continue
		var cx: int = c % CX
		var cz: int = c / CX
		for z in range(cz * CHUNK, cz * CHUNK + CHUNK + 1):
			var row := z * NX + cx * CHUNK
			for x in CHUNK + 1:
				_h[row + x] = heights[k]
				k += 1
	_mark_bulk(Array(ids))
