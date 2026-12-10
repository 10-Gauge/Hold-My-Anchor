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
	match rng.randi() % 9:
		0: piece = Props.tire(rng.randf_range(0.32, 0.45))
		1: piece = Props.barrel([Color(0.2, 0.42, 0.55), Color(0.6, 0.2, 0.15), Color(0.3, 0.45, 0.25), Color(0.5, 0.45, 0.4)][rng.randi() % 4])
		2: piece = Props.crate(rng.randf_range(0.45, 0.7))
		3: piece = Props.bucket()
		4: piece = Props.rope_coil()
		5: piece = Props.lifebuoy()
		6: piece = Props.anchor()
		7: piece = _scrap_panel(rng)
		_: piece = _pipe(rng)
	# spiral outward and upward so early pieces form the base
	var a := i * 2.399 + rng.randf_range(-0.4, 0.4)
	var r := sqrt(fmod(i * 0.618, 1.0)) * 0.95
	var x := cos(a) * r * HALF.x
	var z := sin(a) * r * HALF.y
	var fill := float(i) / MAX_PIECES
	var dome := (1.0 - r * r) * MAX_HEIGHT * clampf(0.25 + fill * 1.1, 0.25, 1.0)
	piece.position = Vector3(x, dome * rng.randf_range(0.6, 1.0), z)
	piece.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-PI, PI), rng.randf_range(-0.6, 0.6))
	var base := rng.randf_range(0.75, 1.0)
	piece.scale = Vector3.ONE * base
	piece.set_meta("base_scale", base)
	add_child(piece)
	return piece


func _scrap_panel(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var col: Color = [Color(0.55, 0.28, 0.14), Color(0.25, 0.45, 0.4), Color(0.62, 0.2, 0.14), Color(0.8, 0.78, 0.7)][rng.randi() % 4]
	var panel := Build.box_mesh(Vector3(rng.randf_range(0.6, 1.1), 0.05, rng.randf_range(0.4, 0.8)), col, 0.7)
	n.add_child(Build.with_pattern(panel, Build.Pattern.PAINTED_METAL))
	return n


func _pipe(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var pipe := Build.cylinder_mesh(rng.randf_range(0.06, 0.12), rng.randf_range(0.8, 1.4), Color(0.55, 0.28, 0.14), 10)
	pipe.rotation.z = PI / 2
	n.add_child(Build.with_pattern(pipe, Build.Pattern.RUST))
	return n
