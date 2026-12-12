extends Node3D
## The finds crate on deck. Sailors (and drones) drop small finds in here;
## it fills up with a glittering pile of junk and treasure, and every drop
## arcs in with a clatter. Purely visual: the host keeps the money.

const Finds := preload("res://scripts/finds.gd")
## what sits on top of the pile, most common first (matches finds.gd kinds)
const PILE_KINDS := ["coins", "bottle", "coins", "tin", "duck", "coins", "teapot", "boot", "compass", "coins", "watch", "bottle", "ring", "coins", "duck", "compass", "watch", "coins"]
const PILE_MAX := 160  # finds needed for a brimming crate
const INNER := Vector3(0.9, 0.62, 0.7)

var _pile: Node3D
var _pile_mesh: MeshInstance3D
var _total := 0
var _flying: Array = []  # [node, from, to, t, dur]
var _lid: Node3D
var _lid_t := 0.0


func _ready() -> void:
	var wood := Color(0.52, 0.36, 0.22)
	# open-topped crate: floor, four walls, corner posts, rope handles
	var floor_mesh := Build.box_mesh(Vector3(1.05, 0.06, 0.85), wood.darkened(0.2))
	floor_mesh.position.y = 0.03
	add_child(floor_mesh)
	for side in [[Vector3(0, 0.36, 0.42), Vector3(1.05, 0.64, 0.06)], [Vector3(0, 0.36, -0.42), Vector3(1.05, 0.64, 0.06)],
			[Vector3(0.52, 0.36, 0), Vector3(0.06, 0.64, 0.85)], [Vector3(-0.52, 0.36, 0), Vector3(0.06, 0.64, 0.85)]]:
		var wall := Build.box_mesh(side[1], wood)
		wall.position = side[0]
		add_child(wall)
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var post := Build.box_mesh(Vector3(0.09, 0.7, 0.09), wood.darkened(0.3))
			post.position = Vector3(cx * 0.52, 0.35, cz * 0.42)
			add_child(post)
	# iron strapping round the outside (four strips, so the inside stays open)
	for strap in [[Vector3(0, 0.55, 0.46), Vector3(1.1, 0.06, 0.02)], [Vector3(0, 0.55, -0.46), Vector3(1.1, 0.06, 0.02)],
			[Vector3(0.56, 0.55, 0), Vector3(0.02, 0.06, 0.9)], [Vector3(-0.56, 0.55, 0), Vector3(0.02, 0.06, 0.9)]]:
		var band := Build.box_mesh(strap[1], Color(0.3, 0.3, 0.32), 0.4)
		band.position = strap[0]
		add_child(Build.with_pattern(band, Build.Pattern.RUST))
	# stencilled sign
	var label := Label3D.new()
	label.text = "FINDS"
	label.font_size = 64
	label.pixel_size = 0.004
	label.outline_size = 0
	label.modulate = Color(0.95, 0.9, 0.75, 0.9)
	label.position = Vector3(0, 0.33, -0.455)
	label.rotation.y = PI
	add_child(label)
	var label2 := label.duplicate() as Label3D
	label2.position = Vector3(0.555, 0.33, 0)
	label2.rotation.y = PI / 2
	add_child(label2)
	# the finished crate in place of all of the above
	var made := Props.custom_model("stash_crate")
	if made != null:
		for c in get_children():
			if c is MeshInstance3D or c is Label3D:
				(c as Node3D).visible = false
		add_child(made)
	# lid propped open behind it
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.68, 0.43)
	add_child(_lid)
	var lid := Build.box_mesh(Vector3(1.1, 0.05, 0.86), wood.darkened(0.1))
	lid.position = Vector3(0, 0.0, 0.43)
	_lid.add_child(lid)
	var made_lid := Props.custom_model("stash_crate_lid")
	if made_lid != null:
		lid.visible = false
		_lid.add_child(made_lid)
	_lid.rotation.x = -1.9

	# the pile inside: a squashed dome that rises as the crate fills
	_pile = Node3D.new()
	add_child(_pile)
	var dome := SphereMesh.new()
	dome.radius = 0.5
	dome.height = 1.0
	_pile_mesh = MeshInstance3D.new()
	_pile_mesh.mesh = dome
	# a heap of mixed junk under the shiny bits, matte so it never mirrors the sky
	_pile_mesh.material_override = Build.mat(Color(0.46, 0.37, 0.26), 0.92, 0.1, Build.Pattern.RUST)
	_pile_mesh.scale = Vector3(0.98, 0.55, 0.78)
	_pile.add_child(_pile_mesh)
	# a crust of loose coins over the mound, then the actual finds on top
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var gold := Build.mat(Color(0.95, 0.76, 0.28), 0.5, 0.5)
	for i in 46:
		var coin := Build.cylinder_mesh(0.045, 0.012, Color(0.95, 0.76, 0.28), 10)
		coin.material_override = gold
		_place_on_pile(coin, rng, 0.012)
		coin.rotation = Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	for i in PILE_KINDS.size():
		var item: Node3D = Finds.model(PILE_KINDS[i])
		item.scale = Vector3.ONE * 0.9
		_place_on_pile(item, rng, 0.04)
		item.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-PI, PI), rng.randf_range(-0.35, 0.35))
	_set_fill(0.0)


func _place_on_pile(node: Node3D, rng: RandomNumberGenerator, lift: float) -> void:
	var bx := rng.randf_range(-0.38, 0.38)
	var bz := rng.randf_range(-0.28, 0.28)
	# sit on the mound's surface (radii 0.49 x 0.275 x 0.39)
	var d := 1.0 - (bx * bx) / (0.49 * 0.49) - (bz * bz) / (0.39 * 0.39)
	node.position = Vector3(bx, 0.275 * sqrt(maxf(0.0, d)) + lift, bz)
	_pile.add_child(node)


func set_total(n: int) -> void:
	_total = n
	_set_fill(float(n) / PILE_MAX)


func total() -> int:
	return _total


func _set_fill(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	_pile.visible = k > 0.0
	_pile.position.y = lerpf(0.1, 0.48, sqrt(k))
	_pile.scale = Vector3.ONE * lerpf(0.75, 1.0, k)


## Little things arcing in from someone's bag (or a drone).
func receive(from: Vector3, count: int, new_total: int) -> void:
	var shown := clampi(count, 1, 8)
	for i in shown:
		var bit: Node3D = Finds.model(PILE_KINDS[randi() % PILE_KINDS.size()])
		get_parent().add_child(bit)
		bit.global_position = from
		var to := global_position + Vector3(randf_range(-0.25, 0.25), 0.5, randf_range(-0.2, 0.2))
		_flying.append([bit, from, to, -i * 0.07, 0.45])
	_lid_t = 0.4
	get_tree().create_timer(0.45 + shown * 0.07).timeout.connect(func() -> void:
		set_total(new_total)
		Sfx.play("thud", global_position, -4.0)
		Sfx.play("coin", global_position, -6.0)
		Fx.sparkle(get_parent(), global_position + Vector3(0, 0.8, 0)))


func _process(delta: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var f: Array = _flying[i]
		f[3] += delta
		var t: float = f[3] / f[4]
		var node: Node3D = f[0]
		if t < 0.0:
			node.visible = false
			continue
		node.visible = true
		var a: Vector3 = f[1]
		var b: Vector3 = f[2]
		var p := a.lerp(b, minf(t, 1.0))
		p.y += sin(minf(t, 1.0) * PI) * 1.2
		node.global_position = p
		node.rotation += Vector3(9, 7, 5) * delta
		if t >= 1.0:
			node.queue_free()
			_flying.remove_at(i)
	# lid gives a little rattle when things land
	if _lid_t > 0.0:
		_lid_t -= delta
		_lid.rotation.x = -1.9 + sin(_lid_t * 40.0) * 0.06 * _lid_t
