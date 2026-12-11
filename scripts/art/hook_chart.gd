class_name HookChart
## The picture chart behind the shop counter: what to clip the hook to.
## Little models pinned to a board with rope for slings, so nobody has to read.

const PANEL := Vector2(1.5, 1.25)
const GOOD := Color(0.2, 0.62, 0.28)
const BAD := Color(0.8, 0.14, 0.1)

## caption, model, how big, where the slings go (0 = one end, 1 = the other),
## right or wrong, how far it's tipped over
const PANELS := [
	["LIGHT: ONE HOOK", "res://models/custom/ships_safe.glb", 0.45, [0.5], true, 0.0],
	["LONG: BOTH ENDS", "res://models/custom/rowboat.glb", 0.95, [0.08, 0.92], true, 0.0],
	["NOT ONE END!", "city/car_hatchback.gltf", 0.78, [0.06], false, 0.62],
	["HEAVY: FOUR SLINGS", "res://models/custom/bus.glb", 1.15, [0.1, 0.36, 0.64, 0.9], true, 0.0],
]


## Faces +z, centred on its middle.
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "HookChart"
	var wide := PANEL.x * PANELS.size() + 0.3
	var back := Build.box_mesh(Vector3(wide, PANEL.y + 0.65, 0.06), Props.WOOD_DARK)
	back.material_override = Build.mat(Props.WOOD_DARK, 0.85, 0.0, Build.Pattern.WOOD)
	root.add_child(back)
	root.add_child(_text("HOW TO HOOK IT", Vector3(0, PANEL.y * 0.5 + 0.13, 0.05), 80, Color(1.0, 0.84, 0.35), 0.0028, 12))
	for i in PANELS.size():
		var p := _panel(PANELS[i])
		p.position = Vector3((i - (PANELS.size() - 1) * 0.5) * PANEL.x, -0.17, 0.035)
		root.add_child(p)
	return root


static func _panel(d: Array) -> Node3D:
	var n := Node3D.new()
	var paper := Build.box_mesh(Vector3(PANEL.x - 0.1, PANEL.y, 0.015), Color(0.93, 0.88, 0.74))
	n.add_child(paper)
	var good: bool = d[4]
	var col := GOOD if good else BAD
	n.add_child(_text(str(d[0]), Vector3(0, -PANEL.y * 0.5 + 0.12, 0.02), 56, Color(0.18, 0.13, 0.1), 0.0021))
	n.add_child(_text("✓" if good else "✗", Vector3(PANEL.x * 0.5 - 0.2, PANEL.y * 0.5 - 0.17, 0.02), 100, col, 0.0024))

	var model := Kit.make_centered(str(d[1]), float(d[2]))
	var size := Vector3(Kit.size_of(model).z, Kit.size_of(model).y, Kit.size_of(model).x)
	model.rotation.y = PI * 0.5
	# pressed almost flat against the paper, side on
	var squash := Node3D.new()
	squash.scale = Vector3(1, 1, 0.16)
	squash.add_child(model)
	var load_node := Node3D.new()
	load_node.add_child(squash)
	load_node.rotation.z = float(d[5])
	load_node.position = Vector3(0, -0.2 if good else -0.1, 0.05)
	n.add_child(load_node)

	var eye := Vector3(0, 0.4, 0.07)
	var slings: Array = d[3]
	for f in slings:
		var at := Vector3((float(f) - 0.5) * size.x, size.y * (0.46 if slings.size() != 2 and good else 0.1), 0.02)
		var p := load_node.transform * at
		if not good:
			eye.x = p.x
		n.add_child(_rope(p, eye))
		var ring := Build.sphere_mesh(0.024, Color(1.0, 0.8, 0.1), 8)
		ring.position = p
		n.add_child(ring)
	n.add_child(_rope(eye, eye + Vector3(0, 0.16, 0)))
	var hook := Build.sphere_mesh(0.035, Color(0.85, 0.6, 0.1), 10)
	hook.position = eye
	n.add_child(hook)
	return n


static func _rope(a: Vector3, b: Vector3) -> MeshInstance3D:
	var r := Build.cylinder_mesh(0.008, a.distance_to(b), Color(0.2, 0.16, 0.12), 6)
	var y := (b - a).normalized()
	var x := y.cross(Vector3(0, 0, 1)).normalized()
	r.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	return r


static func _text(s: String, at: Vector3, size: int, col: Color, px: float, outline := 0) -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font = UIKit.heading_font()
	l.font_size = size
	l.outline_size = outline
	l.modulate = col
	l.pixel_size = px
	l.double_sided = false
	l.position = at
	return l
