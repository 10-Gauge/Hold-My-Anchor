extends Node3D
## Small finds scattered over the mud at low tide: bottles, boots, coins,
## crabs, the odd gold ring. Every peer spawns the same set from a seed the
## host picks, then the host says which ones have been picked up.

## name, value, weight (how common), builder
const KINDS := [
	["a bottle", 2, 10, "bottle"],
	["a soggy boot", 1, 10, "boot"],
	["a tin of mystery fish", 3, 8, "tin"],
	["a handful of coins", 6, 7, "coins"],
	["a confused crab", 4, 6, "crab"],
	["a rubber duck", 5, 5, "duck"],
	["a china teapot", 9, 4, "teapot"],
	["a brass compass", 14, 3, "compass"],
	["a pocket watch", 22, 2, "watch"],
	["a gold ring", 40, 1, "ring"],
]

const AREA_MIN_R := 9.0
const AREA_MAX_R := 42.0

var _items: Array[Node3D] = []
var _info: Array = []  # [kind index] per item
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	for i in _items.size():
		var n := _items[i]
		if n != null and n.visible:
			n.rotation.y += delta * 0.8
			n.get_child(0).position.y = 0.12 + sin(_t * 2.0 + i) * 0.04
			var tw := maxf(0.0, sin(_t * 3.0 + i * 1.7))
			(n.get_child(1) as Node3D).scale = Vector3.ONE * (0.3 + tw * 1.2)


func clear() -> void:
	for n in _items:
		if n != null:
			n.queue_free()
	_items.clear()
	_info.clear()


func spawn(seed_value: int, count: int) -> void:
	clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var total_weight := 0
	for k in KINDS:
		total_weight += int(k[2])
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 20:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(AREA_MIN_R * AREA_MIN_R, AREA_MAX_R * AREA_MAX_R))
		var pos := Vector3(cos(a) * r, 0.0, sin(a) * r * 0.8 - 6.0)
		if _blocked(pos):
			continue
		var pick := rng.randi() % total_weight
		var kind_index := 0
		for ki in KINDS.size():
			pick -= int(KINDS[ki][2])
			if pick < 0:
				kind_index = ki
				break
		var node := Node3D.new()
		node.name = "Find%d" % placed
		node.position = pos
		node.rotation.y = rng.randf() * TAU
		var holder := Node3D.new()
		holder.add_child(model(str(KINDS[kind_index][3])))
		node.add_child(holder)
		node.add_child(_glint())
		add_child(node)
		_items.append(node)
		_info.append(kind_index)
		placed += 1


func count() -> int:
	return _items.size()


func is_available(index: int) -> bool:
	return index >= 0 and index < _items.size() and _items[index] != null and _items[index].visible


func position_of(index: int) -> Vector3:
	return _items[index].global_position


func remaining() -> int:
	var n := 0
	for i in _items.size():
		if is_available(i):
			n += 1
	return n


func find_name(index: int) -> String:
	return str(KINDS[_info[index]][0])


func find_value(index: int) -> int:
	return int(KINDS[_info[index]][1])


func take(index: int) -> void:
	if index >= 0 and index < _items.size() and _items[index] != null:
		_items[index].visible = false


func taken_indices() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in _items.size():
		if not is_available(i):
			out.append(i)
	return out


## Nearest available find within `radius` of `pos`, or -1.
func nearest(pos: Vector3, radius: float) -> int:
	var best := -1
	var best_d := radius
	for i in _items.size():
		if not is_available(i):
			continue
		var d := Vector2(pos.x - _items[i].global_position.x, pos.z - _items[i].global_position.z).length()
		if d <= best_d and absf(pos.y - _items[i].global_position.y) < 2.5:
			best_d = d
			best = i
	return best


func _blocked(p: Vector3) -> bool:
	# the barge, its ramp, and the patch right where the big items get buried
	if absf(p.x) < 6.5 and p.z > -9.0 and p.z < 9.5:
		return true
	if p.x > 4.5 and p.x < 12.5 and absf(p.z) < 2.5:
		return true
	return false


func _glint() -> MeshInstance3D:
	# a little twinkle above each find so they catch your eye across the mud
	var g := Build.sphere_mesh(0.035, Color(1, 0.95, 0.7), 6)
	g.material_override = Build.emissive(Color(1.0, 0.92, 0.6), 4.0)
	g.position.y = 0.4
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g


## The little model for one kind of find. Also used for the pile in the finds crate.
static func model(kind: String) -> Node3D:
	var n := Node3D.new()
	match kind:
		"bottle":
			var b := Build.cylinder_mesh(0.07, 0.24, Color(0.25, 0.55, 0.3, 0.85), 8)
			b.material_override = Build.mat(Color(0.25, 0.55, 0.3), 0.1)
			b.rotation.z = PI / 2
			n.add_child(b)
			var neck := Build.cylinder_mesh(0.03, 0.1, Color(0.25, 0.55, 0.3), 6)
			neck.rotation.z = PI / 2
			neck.position.x = 0.16
			n.add_child(neck)
		"boot":
			var leg := Build.box_mesh(Vector3(0.14, 0.3, 0.16), Color(0.2, 0.15, 0.1))
			leg.position.y = 0.1
			n.add_child(leg)
			var foot := Build.box_mesh(Vector3(0.14, 0.1, 0.3), Color(0.2, 0.15, 0.1))
			foot.position = Vector3(0, -0.02, -0.08)
			n.add_child(foot)
		"tin":
			var t := Build.cylinder_mesh(0.08, 0.06, Color(0.75, 0.75, 0.78), 10)
			n.add_child(t)
			var lbl := Build.cylinder_mesh(0.082, 0.03, Color(0.85, 0.3, 0.2), 10)
			n.add_child(lbl)
		"coins":
			for i in 5:
				var c := Build.cylinder_mesh(0.05, 0.015, Color(0.95, 0.78, 0.25), 10)
				c.material_override = Build.mat(Color(0.95, 0.78, 0.25), 0.25, 0.8)
				c.position = Vector3(randf_range(-0.08, 0.08), i * 0.016 - 0.03, randf_range(-0.08, 0.08))
				n.add_child(c)
		"crab":
			var body := Build.sphere_mesh(0.1, Color(0.9, 0.35, 0.2), 8)
			body.scale = Vector3(1.4, 0.55, 1.0)
			n.add_child(body)
			for sx in [-1, 1]:
				var claw := Build.sphere_mesh(0.05, Color(0.9, 0.35, 0.2), 6)
				claw.position = Vector3(sx * 0.12, 0.0, -0.1)
				n.add_child(claw)
				var eye := Build.sphere_mesh(0.018, Color(0.05, 0.05, 0.05), 4)
				eye.position = Vector3(sx * 0.04, 0.07, -0.07)
				n.add_child(eye)
		"duck":
			var body := Build.sphere_mesh(0.1, Color(1.0, 0.85, 0.15), 10)
			body.scale = Vector3(1.0, 0.8, 1.2)
			n.add_child(body)
			var head := Build.sphere_mesh(0.065, Color(1.0, 0.85, 0.15), 8)
			head.position = Vector3(0, 0.1, -0.07)
			n.add_child(head)
			var beak := Build.box_mesh(Vector3(0.05, 0.02, 0.05), Color(1.0, 0.5, 0.1))
			beak.position = Vector3(0, 0.09, -0.14)
			n.add_child(beak)
		"teapot":
			var pot := Build.sphere_mesh(0.11, Color(0.92, 0.92, 0.95), 10)
			pot.material_override = Build.mat(Color(0.92, 0.92, 0.95), 0.2)
			n.add_child(pot)
			var spout := Build.cylinder_mesh(0.02, 0.12, Color(0.92, 0.92, 0.95), 6)
			spout.rotation.z = -0.8
			spout.position = Vector3(0.12, 0.03, 0)
			n.add_child(spout)
			var band := Build.cylinder_mesh(0.112, 0.025, Color(0.2, 0.35, 0.7), 10)
			n.add_child(band)
		"compass":
			var c := Build.cylinder_mesh(0.08, 0.04, Color(0.8, 0.6, 0.25), 12)
			c.material_override = Build.mat(Color(0.8, 0.6, 0.25), 0.3, 0.7)
			n.add_child(c)
			var face := Build.cylinder_mesh(0.065, 0.045, Color(0.95, 0.93, 0.85), 12)
			n.add_child(face)
		"watch":
			var w := Build.cylinder_mesh(0.06, 0.03, Color(0.85, 0.85, 0.85), 12)
			w.material_override = Build.mat(Color(0.85, 0.85, 0.88), 0.2, 0.9)
			w.rotation.x = PI / 2
			n.add_child(w)
			var chain := Build.torus_mesh(0.01, 0.04, Color(0.85, 0.85, 0.88), 8)
			chain.position.y = 0.08
			n.add_child(chain)
		"ring":
			var r := Build.torus_mesh(0.025, 0.06, Color(1.0, 0.82, 0.3), 12)
			r.material_override = Build.mat(Color(1.0, 0.82, 0.3), 0.15, 1.0)
			r.rotation.x = PI / 2
			n.add_child(r)
			var gem := Build.sphere_mesh(0.025, Color(0.3, 0.8, 0.9), 6)
			gem.material_override = Build.emissive(Color(0.3, 0.8, 0.9), 1.5)
			gem.position.y = 0.06
			n.add_child(gem)
	return n
