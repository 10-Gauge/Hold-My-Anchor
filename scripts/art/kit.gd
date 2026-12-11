class_name Kit
## Ready-made models (see models/CREDITS.md). Loads them once, sizes them in
## real metres and hands back fresh copies.
##
##   Kit.make("city/car_sedan.gltf", 4.3)          # longest side 4.3 m
##   Kit.make("medieval/decoration/props/barrel.gltf", 0.9, Kit.HEIGHT)

const ROOT := "res://models/kaykit/"
enum { LONGEST, HEIGHT, WIDTH }

static var _scenes: Dictionary = {}
static var _bounds: Dictionary = {}


static func scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		var res: Resource = load(path if path.begins_with("res://") else ROOT + path)
		_scenes[path] = res as PackedScene
		if res == null:
			push_warning("Missing model: " + path)
		else:
			_tame_glow(_scenes[path])
	return _scenes[path]


## Some scanned models come with plain white emission over everything, which
## blows out to a white blob. Their materials are shared, so once is enough.
static func _tame_glow(ps: PackedScene) -> void:
	var inst := ps.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i) as BaseMaterial3D
			if m != null and m.emission_enabled and m.emission_texture == null and m.emission == Color.WHITE:
				m.emission_enabled = false
	inst.free()


## The model's bounding box at its own scale.
static func bounds(path: String) -> AABB:
	if _bounds.has(path):
		return _bounds[path]
	var box := AABB()
	var ps := scene(path)
	if ps != null:
		var inst := ps.instantiate()
		var boxes: Array[AABB] = []
		_gather(inst, Transform3D.IDENTITY, boxes)
		inst.free()
		if not boxes.is_empty():
			box = boxes[0]
			for b in boxes:
				box = box.merge(b)
	_bounds[path] = box
	return box


static func _gather(node: Node, xf: Transform3D, boxes: Array[AABB]) -> void:
	var here := xf
	if node is Node3D:
		here = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		boxes.append(here * (node as MeshInstance3D).get_aabb())
	for c in node.get_children():
		_gather(c, here, boxes)


## A copy of the model. With `size` > 0 it's scaled evenly so the measured
## side (longest, height or width) comes out at `size` metres. The model
## stands on y = 0 and is centred over the origin.
static func make(path: String, size: float = 0.0, measure: int = LONGEST) -> Node3D:
	var root := Node3D.new()
	var ps := scene(path)
	if ps == null:
		return root
	var inst := ps.instantiate() as Node3D
	var box := bounds(path)
	var s := 1.0
	if size > 0.0 and box.size.length() > 0.0001:
		var ext := maxf(box.size.x, maxf(box.size.y, box.size.z))
		match measure:
			HEIGHT: ext = box.size.y
			WIDTH: ext = maxf(box.size.x, box.size.z)
		s = size / maxf(ext, 0.0001)
	var c := box.get_center()
	inst.scale = Vector3.ONE * s
	inst.position = Vector3(-c.x * s, -box.position.y * s, -c.z * s)
	root.add_child(inst)
	root.set_meta("kit_size", box.size * s)
	return root


## Like make(), but centred on the origin in every axis: for things that get
## spun round or hung up (tyres, life rings, wall boxes).
static func make_centered(path: String, size: float = 0.0, measure: int = LONGEST) -> Node3D:
	var root := make(path, size, measure)
	if root.get_child_count() > 0:
		var h: float = Kit.size_of(root).y
		(root.get_child(0) as Node3D).position.y -= h * 0.5
	return root


## Real-world size of a model made with make().
static func size_of(node: Node3D) -> Vector3:
	return node.get_meta("kit_size", Vector3.ONE)


## A solid box round a model made with make(), for things the crew bump into.
static func solid(node: Node3D, shrink: float = 0.9) -> Node3D:
	var sz := size_of(node) * shrink
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sz
	shape.shape = box
	shape.position.y = sz.y * 0.5
	body.add_child(shape)
	node.add_child(body)
	return node


## Every model in a folder (by file name), for picking at random.
static func list(folder: String, prefix: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(ROOT + folder)
	if dir == null:
		return out
	for f in dir.get_files():
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if not (name.ends_with(".gltf") or name.ends_with(".glb")):
			continue
		if not prefix.is_empty() and not name.begins_with(prefix):
			continue
		var full := folder.path_join(name)
		if not out.has(full):
			out.append(full)
	return out
