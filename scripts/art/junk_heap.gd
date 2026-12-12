extends Node3D
## The crew's haul, piled up on the foredeck. Grows by a few pieces for every
## big item delivered, so the barge visibly fills up over a session. The
## layout is rolled from the piece number, so every peer builds the same
## heap and it comes back the same from a save.

const MAX_PIECES := 70
const HALF := Vector2(2.7, 0.95)  # heap footprint (x, z half extents)
const MAX_HEIGHT := 2.1

var _count := 0
var _pieces: Array[Node3D] = []
var _drops: Array = []  # [node, from_y, to_y, t]
# how high the pile already reaches over each little square of deck, so every
# new piece lands on the deck or on top of what's under it, never in mid-air
const CELL := 0.1
const MARGIN := 0.9
var _gx := int(ceil((HALF.x + MARGIN) * 2.0 / CELL))
var _gz := int(ceil((HALF.y + MARGIN) * 2.0 / CELL))
var _top := PackedFloat32Array()


## Snap to a piece count with no animation (loading, late joiners).
func set_count(n: int) -> void:
	n = clampi(n, 0, MAX_PIECES)
	while _pieces.size() < n:
		var p := _make_piece(_pieces.size())
		_pieces.append(p)
	_count = n


## Add pieces with a little drop-and-bounce, for a fresh delivery.
func grow_to(n: int) -> void:
	n = clampi(n, 0, MAX_PIECES)
	var delay := 0.0
	while _pieces.size() < n:
		var p := _make_piece(_pieces.size())
		_pieces.append(p)
		var to_y := p.position.y
		p.position.y += 3.0
		p.visible = false
		_drops.append([p, p.position.y, to_y, -delay])
		delay += 0.18
	_count = n


func count() -> int:
	return _count


func _process(delta: float) -> void:
	for i in range(_drops.size() - 1, -1, -1):
		var d: Array = _drops[i]
		var node: Node3D = d[0]
		d[3] += delta
		var t: float = d[3]
		if t < 0.0:
			continue
		node.visible = true
		var k := minf(t / 0.35, 1.0)
		node.position.y = lerpf(d[1], d[2], k * k)
		if k >= 1.0:
			# squash on landing, then settle
			var s := 1.0 + sin(minf((t - 0.35) / 0.25, 1.0) * PI) * 0.18
			node.scale = Vector3(s, 2.0 - s, s) * float(node.get_meta("base_scale", 1.0))
			if not node.has_meta("landed"):
				node.set_meta("landed", true)
				Sfx.play(["clunk", "thud"][i % 2], node.global_position, -6.0, 0.15)
				Fx.dust(get_parent(), node.global_position)
			if t > 0.6:
				node.scale = Vector3.ONE * float(node.get_meta("base_scale", 1.0))
				_drops.remove_at(i)


func _make_piece(i: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001 + i * 131
	var piece: Node3D
	var kind := rng.randi() % 9
	match kind:
		0: piece = Props.tire(rng.randf_range(0.32, 0.45))
		1: piece = Props.barrel([Color(0.2, 0.42, 0.55), Color(0.6, 0.2, 0.15), Color(0.3, 0.45, 0.25), Color(0.5, 0.45, 0.4)][rng.randi() % 4])
		2: piece = Props.crate(rng.randf_range(0.45, 0.7))
		3: piece = Props.bucket()
		4: piece = Props.rope_coil()
		5: piece = Props.lifebuoy()
		6: piece = Props.anchor()
		7: piece = _scrap_panel(rng)
		_: piece = _pipe(rng)
	if kind == 5 or kind == 6:
		# the anchor and the lifebuoy stand up as models; in a pile they lie down
		var flat := Node3D.new()
		piece.rotation.x = PI / 2
		flat.add_child(piece)
		piece = flat
	# a few spots round the spiral; it lands on whichever has least under it,
	# so the pile spreads out over the deck and builds up into a mound
	var spots: Array[Vector3] = []
	for k in 6:
		var a := i * 2.399 + k * 2.1 + rng.randf_range(-0.4, 0.4)
		var r := sqrt(fmod(i * 0.618 + k * 0.37, 1.0)) * 0.95
		spots.append(Vector3(cos(a) * r * HALF.x, 0.0, sin(a) * r * HALF.y))
	var tilt := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
	var yaw := rng.randf_range(-PI, PI)
	var base := rng.randf_range(0.75, 1.0)
	piece.scale = Vector3.ONE * base
	piece.set_meta("base_scale", base)
	piece.rotation = Vector3(0.0, yaw, 0.0)
	var best := 0
	var best_rest := INF
	for k in spots.size():
		piece.position = spots[k]
		var h := _rest_height(_bounds(piece))
		if h < best_rest - 0.01:
			best_rest = h
			best = k
	piece.position = spots[best]
	# lying on the bare deck it sits nearly flat; up on the pile it can lean
	var lean := 1.0 if best_rest > 0.15 else 0.1
	piece.rotation = Vector3(tilt.x * lean, yaw, tilt.y * lean)
	var box := _bounds(piece)
	var rest := _rest_height(box)
	# junk nestles into the junk under it; on the deck it just sits there
	var sink := minf(box.size.y * 0.35, 0.22) if rest > 0.05 else 0.0
	# past the heap's dome it pushes down into the pile rather than stacking up
	var c := box.get_center()
	var dome := MAX_HEIGHT * maxf(1.0 - pow(c.x / (HALF.x + 0.4), 2.0) - pow(c.z / (HALF.y + 0.4), 2.0), 0.0)
	rest = minf(rest, maxf(dome - box.size.y * 0.5, 0.0) + sink)
	piece.position.y = maxf(rest - sink, 0.0) - box.position.y
	_raise(box, piece.position.y + box.end.y - sink * 0.5)
	add_child(piece)
	return piece


## The piece's box in heap space, at y = 0.
func _bounds(piece: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var parts := _meshes(piece, Transform3D.IDENTITY)
	if piece is MeshInstance3D:
		parts.append([piece, Transform3D.IDENTITY])
	for m in parts:
		var xf: Transform3D = piece.transform * m[1]
		var b: AABB = xf * (m[0] as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _meshes(n: Node, xf: Transform3D) -> Array:
	var out := []
	for c in n.get_children():
		if not c is Node3D:
			continue
		var cx: Transform3D = xf * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			out.append([c, cx])
		out.append_array(_meshes(c, cx))
	return out


func _cells(box: AABB, keep := 1.0) -> Rect2i:
	box = box.grow(0.0)
	var c := box.get_center()
	box.position.x = c.x - box.size.x * 0.5 * keep
	box.position.z = c.z - box.size.z * 0.5 * keep
	box.size.x *= keep
	box.size.z *= keep
	var x0 := clampi(int(floor((box.position.x + HALF.x + MARGIN) / CELL)), 0, _gx - 1)
	var x1 := clampi(int(floor((box.end.x + HALF.x + MARGIN) / CELL)), 0, _gx - 1)
	var z0 := clampi(int(floor((box.position.z + HALF.y + MARGIN) / CELL)), 0, _gz - 1)
	var z1 := clampi(int(floor((box.end.z + HALF.y + MARGIN) / CELL)), 0, _gz - 1)
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)


## The highest point of the pile under a footprint (0 is the deck).
func _rest_height(box: AABB) -> float:
	if _top.size() != _gx * _gz:
		_top.resize(_gx * _gz)
		_top.fill(0.0)
	var c := _cells(box, 0.5)
	var h := 0.0
	for z in range(c.position.y, c.end.y):
		for x in range(c.position.x, c.end.x):
			h = maxf(h, _top[z * _gx + x])
	return h


func _raise(box: AABB, top: float) -> void:
	var c := _cells(box, 0.8)
	for z in range(c.position.y, c.end.y):
		for x in range(c.position.x, c.end.x):
			_top[z * _gx + x] = maxf(_top[z * _gx + x], top)


func _scrap_panel(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var col: Color = [Color(0.55, 0.28, 0.14), Color(0.25, 0.45, 0.4), Color(0.62, 0.2, 0.14), Color(0.8, 0.78, 0.7)][rng.randi() % 4]
	var size := Vector3(rng.randf_range(0.6, 1.1), 0.05, rng.randf_range(0.4, 0.8))
	var made := Props.custom_model("scrap_panel")
	if made != null:
		made.scale = Vector3(size.x, 1.0, size.z / 0.6)
		ArtKit.tint(made, col)
		n.add_child(made)
		return n
	var panel := Build.box_mesh(size, col, 0.7)
	n.add_child(Build.with_pattern(panel, Build.Pattern.PAINTED_METAL))
	return n


func _pipe(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var r := rng.randf_range(0.06, 0.12)
	var length := rng.randf_range(0.8, 1.4)
	var made := Props.custom_model("scrap_pipe")
	if made != null:
		made.scale = Vector3(length, r / 0.09, r / 0.09)
		n.add_child(made)
		return n
	var pipe := Build.cylinder_mesh(r, length, Color(0.55, 0.28, 0.14), 10)
	pipe.rotation.z = PI / 2
	n.add_child(Build.with_pattern(pipe, Build.Pattern.RUST))
	return n
