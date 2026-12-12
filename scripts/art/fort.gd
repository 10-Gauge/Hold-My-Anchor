class_name Fort
## Fort Gannet's buildings: Gannet Arms (the gunsmith's at the head of the
## jetty), the old coast battery casemate, a lookout tower, the radio mast,
## a Nissen hut, the flagstaff, sandbagged gun pits, wire and tank traps.
## All in the island's own space (SeaAreas).

const ID := 9

static var _mats := {}


static func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"concrete": m = AreaArt.tex_mat("concrete", Color(0.78, 0.76, 0.72), 0.35, 0.95)
		"darkconc": m = AreaArt.tex_mat("concrete", Color(0.5, 0.5, 0.47), 0.35, 0.95)
		"render": m = AreaArt.tex_mat("concrete", Color(0.93, 0.9, 0.82), 0.4, 0.9)
		"trim": m = AreaArt.tex_mat("wood", Color(0.18, 0.3, 0.26), 0.8, 0.7)
		"plank": m = AreaArt.tex_mat("wood", Color(0.78, 0.6, 0.42), 0.7, 0.85)
		"darkplank": m = AreaArt.tex_mat("wood", Color(0.36, 0.27, 0.2), 0.7, 0.85)
		"tin": m = AreaArt.tex_mat("rust", Color(0.72, 0.6, 0.52), 0.5, 0.6, 0.4)
		"rust": m = AreaArt.tex_mat("rust", Color(0.9, 0.8, 0.75), 0.8, 0.7, 0.5)
		"olive": m = AreaArt.tex_mat("rust", Color(0.4, 0.44, 0.3), 0.6, 0.6, 0.35)
		"steel": m = AreaArt.tex_mat("rust", Color(0.38, 0.38, 0.38), 0.8, 0.45, 0.7)
		"sandbag": m = AreaArt.tex_mat("sand", Color(0.78, 0.68, 0.5), 2.0, 0.95)
		"hessian": m = AreaArt.tex_mat("thatch", Color(0.7, 0.6, 0.45), 2.0, 0.95)
		"white": m = AreaArt.tex_mat("wood", Color(0.95, 0.95, 0.92), 0.5, 0.6)
		"wire":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.3, 0.24, 0.2)
			s.metallic = 0.6
			s.roughness = 0.6
			m = s
		"glow":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(1.0, 0.2, 0.15)
			s.emission_enabled = true
			s.emission = Color(1.0, 0.15, 0.1)
			s.emission_energy_multiplier = 4.0
			m = s
		"lamp":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(1.0, 0.9, 0.7)
			s.emission_enabled = true
			s.emission = Color(1.0, 0.82, 0.55)
			s.emission_energy_multiplier = 3.0
			m = s
		"glass":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.5, 0.6, 0.62, 0.35)
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.roughness = 0.05
			s.metallic = 0.3
			m = s
	_mats[key] = m
	return m


static func _h(x: float, z: float) -> float:
	return SeaAreas.height(ID, x, z)


## The highest and lowest ground under a rectangle (centre, half size, yaw).
static func _ground_span(c: Vector2, half: Vector2, yaw: float) -> Vector2:
	var lo := INF
	var hi := -INF
	for i in 5:
		for j in 5:
			var l := Vector2(lerpf(-half.x, half.x, i / 4.0), lerpf(-half.y, half.y, j / 4.0)).rotated(-yaw)
			var y := _h(c.x + l.x, c.y + l.y)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	return Vector2(lo, hi)


static func _blk(parent: Node3D, size: Vector3, pos: Vector3, mat: String, body: StaticBody3D = null, basis := Basis()) -> MeshInstance3D:
	return AreaArt.block(parent, size, Transform3D(basis, pos), _mat(mat), body)


static func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: String, sides := 6) -> MeshInstance3D:
	var mi := ArtKit.tube(PackedVector3Array([a, b]), PackedFloat32Array([r, r]), _mat(mat), sides)
	parent.add_child(mi)
	return mi


static func _prop(parent: Node3D, name: String, size: float, pos: Vector3, yaw: float, measure: int = Kit.LONGEST) -> Node3D:
	var n := Kit.make(Props.PH + name + "/" + name + ".gltf", size, measure)
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	return n


## The finished model `name` from models/custom, or null when it isn't there.
static func _model(name: String) -> Node3D:
	return Props.custom_model(name)


## Hides the shapes standing straight under `root` (meshes, multimeshes,
## lettering), keeping foundations sunk below `keep_below`, the waving flag
## and anything in `keep` - the model stands in for the rest. Colliders,
## lights and kit props are left alone.
static func _hide_shapes(root: Node3D, keep_below := -INF, keep: Array = []) -> void:
	for c in root.get_children():
		if c in keep:
			continue
		if c is GeometryInstance3D:
			var g := c as GeometryInstance3D
			if g.material_override is ShaderMaterial:
				continue
			g.visible = false
			# a foundation sunk into the ground keeps its size in the model's concrete
			if g is MeshInstance3D and g.position.y < keep_below:
				var mi := g as MeshInstance3D
				var foot := _model("fort_footing")
				if foot == null or mi.mesh == null:
					mi.visible = true
					continue
				foot.transform = mi.transform
				foot.scale = mi.mesh.get_aabb().size
				root.add_child(foot)


static func _label(parent: Node3D, text: String, pos: Vector3, yaw: float, px: float, col: Color, size := 96) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 0
	l.modulate = col
	l.pixel_size = px
	l.double_sided = false
	l.position = pos
	l.rotation.y = yaw
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var font: Font = load("res://fonts/LilitaOne-Regular.ttf")
	if font != null:
		l.font = font
	parent.add_child(l)
	return l


# --- Gannet Arms ----------------------------------------------------------------------

## The gunsmith's: a whitewashed storefront with a tall false front facing the
## jetty, a plank porch under a tin awning, and the shop floor inside where
## the stock stands (World.GUN_STANDS). Inside: a counter, gun racks, crates
## of shells, a mounted gannet over the till.
static func gannet_arms(dress: Node3D, solid: StaticBody3D) -> void:
	var y := SeaAreas.STORE_Y
	var x0 := 50.4
	var x1 := 60.4
	var z0 := 3.8
	var z1 := 14.2
	var cz := (z0 + z1) * 0.5
	var t := 0.3
	var wall_h := 3.6
	var root := Node3D.new()
	root.name = "GannetArms"
	dress.add_child(root)
	# footings, floor and porch
	_blk(root, Vector3(x1 - x0 + 0.4, 1.2, z1 - z0 + 0.4), Vector3((x0 + x1) * 0.5, y - 0.8, cz), "darkconc", solid)
	_blk(root, Vector3(x1 - x0, 0.08, z1 - z0), Vector3((x0 + x1) * 0.5, y - 0.04, cz), "plank")
	var px0 := 47.6
	_blk(root, Vector3(x0 - px0, 0.2, z1 - z0 + 1.0), Vector3((px0 + x0) * 0.5, y - 0.1, cz), "darkplank", solid)
	for k in 2:
		_blk(root, Vector3(0.45, 0.18, 3.4), Vector3(px0 - 0.2 - k * 0.4, y - 0.29 - k * 0.18, cz), "darkplank", solid)
	# walls: the west wall has the door and two windows, the rest are plain
	# but for a window each side
	var door := Vector2(cz - 1.3, cz + 1.3)
	var door_h := 2.7
	_wall_x(root, solid, x0, z0, z1, y, wall_h, t, [door, Vector2(z0 + 0.9, z0 + 2.7), Vector2(z1 - 2.7, z1 - 0.9)], [door_h, 2.3, 2.3])
	_wall_x(root, solid, x1, z0, z1, y, wall_h, t, [], [])
	_wall_z(root, solid, z0, x0, x1, y, wall_h, t, [Vector2(54.6, 56.6)])
	_wall_z(root, solid, z1, x0, x1, y, wall_h, t, [Vector2(54.6, 56.6)])
	# the door frame and a door swung in
	for s in [door.x, door.y]:
		_blk(root, Vector3(t + 0.1, door_h, 0.12), Vector3(x0, y + door_h * 0.5, s), "trim")
	_blk(root, Vector3(t + 0.1, 0.14, door.y - door.x + 0.12), Vector3(x0, y + door_h + 0.07, cz), "trim")
	var leaf := _blk(root, Vector3(0.06, door_h - 0.1, 1.2), Vector3(x0 + 0.65, y + door_h * 0.5, door.y - 0.45), "trim", null, Basis(Vector3.UP, 1.2))
	leaf.name = "Door"
	# the window glass and shutters on the front
	for w in [Vector2(z0 + 0.9, z0 + 2.7), Vector2(z1 - 2.7, z1 - 0.9)]:
		var wc: float = (w.x + w.y) * 0.5
		_blk(root, Vector3(0.03, 1.2, w.y - w.x), Vector3(x0, y + 1.7, wc), "glass")
		_blk(root, Vector3(0.12, 0.06, w.y - w.x), Vector3(x0, y + 1.7, wc), "trim")
		_blk(root, Vector3(0.12, 1.2, 0.06), Vector3(x0, y + 1.7, wc), "trim")
		_blk(root, Vector3(0.35, 0.08, w.y - w.x + 0.2), Vector3(x0 - 0.12, y + 1.06, wc), "trim")
		for s in [-1.0, 1.0]:
			_blk(root, Vector3(0.05, 1.3, 0.9), Vector3(x0 - 0.2, y + 1.7, wc + s * ((w.y - w.x) * 0.5 + 0.48)), "trim")
	# side windows
	for zz in [z0, z1]:
		_blk(root, Vector3(2.0, 1.2, 0.03), Vector3(55.6, y + 1.7, zz), "glass")
		_blk(root, Vector3(2.0, 0.06, 0.1), Vector3(55.6, y + 1.7, zz), "trim")
	# the roof: tin on rafters, ridge along x
	var span := (z1 - z0) * 0.5 + 0.5
	var rise := 1.5
	var pitch := atan2(rise, span)
	var slope_len := sqrt(span * span + rise * rise)
	for s in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, s * pitch)
		var c := Vector3((x0 + x1) * 0.5 + 0.3, y + wall_h + rise * 0.5, cz - s * span * 0.5)
		_blk(root, Vector3(x1 - x0 + 1.0, 0.08, slope_len), c, "tin", null, b)
		_blk(root, Vector3(x1 - x0 + 0.6, 0.06, slope_len - 0.4), c - b.y * 0.1, "darkplank", null, b)
		# corrugation ribs
		var ribs := 20
		for k in ribs:
			var rx := x0 - 0.15 + (k + 0.5) * (x1 - x0 + 0.9) / ribs
			_blk(root, Vector3(0.05, 0.05, slope_len), Vector3(rx, c.y, c.z) + b.y * 0.05, "tin", null, b)
	_blk(root, Vector3(x1 - x0 + 1.0, 0.16, 0.3), Vector3((x0 + x1) * 0.5 + 0.3, y + wall_h + rise + 0.04, cz), "rust")
	AreaArt.add_box(solid, Vector3(x1 - x0 + 1.0, 0.3, z1 - z0 + 1.0), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, y + wall_h + rise * 0.5, cz)))
	# the east gable
	var gable := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(z1 - z0 + 0.2, rise, t)
	gable.mesh = pm
	gable.material_override = _mat("render")
	gable.position = Vector3(x1, y + wall_h + rise * 0.5, cz)
	gable.rotation.y = PI / 2
	root.add_child(gable)
	# the false front: tall and square, with the name painted across it
	var ff_top := y + wall_h + rise + 1.4
	_blk(root, Vector3(0.25, ff_top - (y + wall_h), z1 - z0 + 0.6), Vector3(x0 - 0.05, (ff_top + y + wall_h) * 0.5, cz), "render", solid)
	_blk(root, Vector3(0.4, 0.2, z1 - z0 + 0.9), Vector3(x0 - 0.1, ff_top + 0.1, cz), "trim")
	_blk(root, Vector3(0.32, 0.12, z1 - z0 + 0.7), Vector3(x0 - 0.1, y + wall_h + 0.05, cz), "trim")
	_blk(root, Vector3(0.05, 1.5, z1 - z0 - 1.0), Vector3(x0 - 0.2, y + wall_h + 1.05, cz), "trim")
	_label(root, "GANNET ARMS", Vector3(x0 - 0.24, y + wall_h + 1.18, cz), -PI / 2, 0.0088, Color(0.98, 0.9, 0.62), 128)
	_label(root, "GUNSMITH · DIVING · SHELLS", Vector3(x0 - 0.24, y + wall_h + 0.6, cz), -PI / 2, 0.004, Color(0.95, 0.92, 0.85), 96)
	_label(root, "EST. 1946", Vector3(x0 - 0.2, ff_top - 0.25, cz), -PI / 2, 0.003, Color(0.2, 0.3, 0.26), 96)
	# the porch awning on posts
	var aw_y := y + 3.0
	for zz in [z0 - 0.3, cz - 2.0, cz + 2.0, z1 + 0.3]:
		_rod(root, Vector3(px0 + 0.25, y, zz), Vector3(px0 + 0.25, aw_y, zz), 0.08, "trim", 8)
		AreaArt.add_box(solid, Vector3(0.18, 3.0, 0.18), Transform3D(Basis(), Vector3(px0 + 0.25, y + 1.5, zz)))
	_blk(root, Vector3(x0 - px0 + 0.4, 0.06, z1 - z0 + 1.2), Vector3((px0 + x0) * 0.5, aw_y + 0.18, cz), "tin", null, Basis(Vector3.BACK, -0.14))
	_blk(root, Vector3(0.12, 0.16, z1 - z0 + 1.0), Vector3(px0 + 0.25, aw_y, cz), "trim")
	# porch rail with a gap for the steps
	for s in [-1.0, 1.0]:
		var za: float = cz + s * 2.0
		var zb: float = cz + s * ((z1 - z0) * 0.5 + 0.3)
		_blk(root, Vector3(0.08, 0.08, absf(zb - za)), Vector3(px0 + 0.25, y + 0.95, (za + zb) * 0.5), "trim", solid)
		for k in 6:
			var zz := lerpf(za, zb, (k + 0.5) / 6.0)
			_blk(root, Vector3(0.05, 0.9, 0.05), Vector3(px0 + 0.25, y + 0.45, zz), "white")
	# a bench, a barrel and a lifebuoy on the porch
	_blk(root, Vector3(0.4, 0.08, 1.8), Vector3(x0 - 0.5, y + 0.45, z0 + 1.6), "darkplank")
	for zz in [z0 + 0.9, z0 + 2.3]:
		_blk(root, Vector3(0.36, 0.45, 0.08), Vector3(x0 - 0.5, y + 0.22, zz), "darkplank")
	_prop(root, "wooden_barrels_01", 0.95, Vector3(x0 - 0.7, y, z1 - 0.8), 0.4, Kit.HEIGHT)
	_prop(root, "lifebuoy", 0.75, Vector3(x0 - 0.17, y + 2.2, z1 - 0.5), -PI / 2)
	# a lamp over the door
	_rod(root, Vector3(x0 - 0.15, y + 3.05, cz), Vector3(x0 - 0.6, y + 3.05, cz), 0.025, "steel")
	var bulb := MeshInstance3D.new()
	bulb.mesh = ArtKit.sphere(0.09, 8)
	bulb.material_override = _mat("lamp")
	bulb.position = Vector3(x0 - 0.6, y + 2.92, cz)
	root.add_child(bulb)
	var shade := ArtKit.lathe(PackedVector2Array([Vector2(0.22, -0.05), Vector2(0.06, 0.1), Vector2(0.0, 0.12)]), _mat("trim"), 12)
	shade.position = Vector3(x0 - 0.6, y + 2.92, cz)
	root.add_child(shade)
	_interior(root, solid, x0, x1, z0, z1, y, wall_h)
	var made := _model("fort_gannet_arms")
	if made != null:
		_hide_shapes(root)
		made.position = Vector3((x0 + x1) * 0.5, y, cz)
		root.add_child(made)


## A wall along z at `x`, from z0 to z1, with `holes` [z from, z to] cut
## from the floor up to `hole_tops`.
static func _wall_x(root: Node3D, solid: StaticBody3D, x: float, z0: float, z1: float, y: float, h: float, t: float, holes: Array, tops: Array) -> void:
	var cuts: Array = []
	for i in holes.size():
		cuts.append([holes[i], tops[i]])
	cuts.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).x < (b[0] as Vector2).x)
	var z := z0 - t * 0.5
	for c: Array in cuts:
		var hole: Vector2 = c[0]
		var top: float = c[1]
		var bottom := 0.0 if top > 2.5 else 1.1
		if hole.x > z:
			_blk(root, Vector3(t, h, hole.x - z), Vector3(x, y + h * 0.5, (z + hole.x) * 0.5), "render", solid)
		# above the hole, and below it for a window
		_blk(root, Vector3(t, h - top, hole.y - hole.x), Vector3(x, y + (h + top) * 0.5, (hole.x + hole.y) * 0.5), "render", solid)
		if bottom > 0.0:
			_blk(root, Vector3(t, bottom, hole.y - hole.x), Vector3(x, y + bottom * 0.5, (hole.x + hole.y) * 0.5), "render", solid)
		z = hole.y
	_blk(root, Vector3(t, h, z1 + t * 0.5 - z), Vector3(x, y + h * 0.5, (z + z1 + t * 0.5) * 0.5), "render", solid)
	# a skirting of tarred boards along the foot
	_blk(root, Vector3(t + 0.04, 0.35, z1 - z0 + t), Vector3(x, y + 0.17, (z0 + z1) * 0.5), "darkplank")


static func _wall_z(root: Node3D, solid: StaticBody3D, z: float, x0: float, x1: float, y: float, h: float, t: float, windows: Array) -> void:
	var x := x0
	for w: Vector2 in windows:
		_blk(root, Vector3(w.x - x, h, t), Vector3((x + w.x) * 0.5, y + h * 0.5, z), "render", solid)
		_blk(root, Vector3(w.y - w.x, h - 2.3, t), Vector3((w.x + w.y) * 0.5, y + (h + 2.3) * 0.5, z), "render", solid)
		_blk(root, Vector3(w.y - w.x, 1.1, t), Vector3((w.x + w.y) * 0.5, y + 0.55, z), "render", solid)
		x = w.y
	_blk(root, Vector3(x1 - x, h, t), Vector3((x + x1) * 0.5, y + h * 0.5, z), "render", solid)


static func _interior(root: Node3D, solid: StaticBody3D, x0: float, x1: float, z0: float, z1: float, y: float, h: float) -> void:
	var cz := (z0 + z1) * 0.5
	# the counter along the back, with the till and a bell
	var cx := x1 - 1.1
	_blk(root, Vector3(0.7, 1.0, 5.2), Vector3(cx + 0.35, y + 0.5, cz), "darkplank", solid)
	_blk(root, Vector3(0.85, 0.06, 5.4), Vector3(cx + 0.35, y + 1.03, cz), "plank")
	_blk(root, Vector3(0.4, 0.3, 0.4), Vector3(cx + 0.4, y + 1.21, cz + 1.6), "steel")
	_blk(root, Vector3(0.3, 0.12, 0.34), Vector3(cx + 0.35, y + 1.4, cz + 1.6), "rust", null, Basis(Vector3.BACK, 0.4))
	var bell := ArtKit.lathe(PackedVector2Array([Vector2(0.08, 0), Vector2(0.07, 0.04), Vector2(0.02, 0.08), Vector2(0.0, 0.09)]), _mat("rust"), 10)
	bell.position = Vector3(cx + 0.2, y + 1.06, cz - 1.4)
	root.add_child(bell)
	# gun racks on the back wall: long guns stood in a row
	for row in 2:
		var ry := y + 1.5 + row * 0.85
		_blk(root, Vector3(0.12, 0.1, 6.5), Vector3(x1 - 0.25, ry, cz), "darkplank")
		for k in 8:
			var gz := cz - 2.9 + k * 0.82
			_long_gun(root, Vector3(x1 - 0.32, ry - 0.45, gz), k + row * 8)
	# the gannet over the till
	_stuffed_gannet(root, Vector3(x1 - 0.3, y + 3.15, cz))
	# side walls: shelves of shell boxes, a chalk price board, crates stacked
	for side in [-1.0, 1.0]:
		var wz: float = cz + side * ((z1 - z0) * 0.5 - 0.35)
		for k in 3:
			_blk(root, Vector3(2.4, 0.05, 0.4), Vector3(52.0, y + 0.9 + k * 0.6, wz), "plank")
			for b in 6:
				var col: String = ["olive", "rust", "trim"][(b + k) % 3]
				_blk(root, Vector3(0.24, 0.16, 0.18), Vector3(51.1 + b * 0.36, y + 1.01 + k * 0.6, wz), col)
	_prop(root, "ammo_box", 0.55, Vector3(x1 - 0.5, y, z0 + 0.6), 0.3)
	_prop(root, "old_military_crate", 1.0, Vector3(x1 - 0.7, y, z1 - 0.7), -0.2)
	_prop(root, "ammo_box", 0.55, Vector3(x1 - 0.6, y + 0.52, z1 - 0.7), 1.1)
	_prop(root, "metal_jerrycan", 0.5, Vector3(x0 + 0.5, y, z1 - 0.5), 0.5, Kit.HEIGHT)
	var board := ArtKit.sign_board("NO CREDIT\nNO REFUNDS\nNO SHOOTING INDOORS", 1.6, 1.0, Color(0.15, 0.18, 0.16), Color(0.95, 0.95, 0.9), 0.0, 48)
	board.position = Vector3(x1 - 0.2, y + 2.1, z0 + 1.6)
	board.rotation.y = -PI / 2
	root.add_child(board)
	# a hanging lamp
	_rod(root, Vector3(55.4, y + h + 1.2, cz), Vector3(55.4, y + h - 0.4, cz), 0.015, "steel")
	var shade := ArtKit.lathe(PackedVector2Array([Vector2(0.38, -0.1), Vector2(0.1, 0.12), Vector2(0.0, 0.14)]), _mat("trim"), 14)
	shade.position = Vector3(55.4, y + h - 0.5, cz)
	root.add_child(shade)
	var bulb := MeshInstance3D.new()
	bulb.mesh = ArtKit.sphere(0.08, 8)
	bulb.material_override = _mat("lamp")
	bulb.position = Vector3(55.4, y + h - 0.58, cz)
	root.add_child(bulb)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.62)
	light.light_energy = 3.0
	light.omni_range = 11.0
	light.shadow_enabled = false
	light.position = Vector3(55.4, y + h - 0.8, cz)
	root.add_child(light)
	# a rag rug inside the door
	_blk(root, Vector3(1.6, 0.02, 2.4), Vector3(x0 + 1.1, y + 0.01, cz), "hessian")


## A long gun stood on its butt in a rack: stock, action and barrel.
static func _long_gun(root: Node3D, base: Vector3, k: int) -> void:
	var lean := Basis(Vector3.BACK, 0.06)
	var wood := "darkplank" if k % 3 else "plank"
	_blk(root, Vector3(0.06, 0.5, 0.12), base + lean * Vector3(0, 0.25, 0), wood, null, lean)
	_blk(root, Vector3(0.05, 0.18, 0.07), base + lean * Vector3(0, 0.58, 0), "steel", null, lean)
	var barrel_len := 0.75 + (k % 4) * 0.08
	_rod(root, base + lean * Vector3(0, 0.62, 0.0), base + lean * Vector3(0, 0.62 + barrel_len, 0.0), 0.016, "steel", 6)
	if k % 2 == 0:
		_rod(root, base + lean * Vector3(0, 0.62, 0.03), base + lean * Vector3(0, 0.6 + barrel_len * 0.8, 0.03), 0.014, "steel", 6)


## The shop's mascot: a gannet in a flying pose on a board.
static func _stuffed_gannet(root: Node3D, at: Vector3) -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.94, 0.9)
	white.roughness = 0.8
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.9, 0.75, 0.45)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.1, 0.1, 0.1)
	var plaque := ArtKit.lathe(PackedVector2Array([Vector2(0.45, 0), Vector2(0.45, 0.05), Vector2(0.0, 0.05)]), _mat("darkplank"), 16)
	plaque.position = at
	plaque.rotation.z = PI / 2
	plaque.scale = Vector3(1.0, 1.0, 0.6)
	root.add_child(plaque)
	var bird := Node3D.new()
	bird.position = at + Vector3(-0.3, 0, 0)
	bird.rotation.y = -PI / 2
	root.add_child(bird)
	var body := MeshInstance3D.new()
	body.mesh = ArtKit.sphere(0.16, 10)
	body.scale = Vector3(1.0, 0.9, 2.2)
	body.material_override = white
	bird.add_child(body)
	var head := MeshInstance3D.new()
	head.mesh = ArtKit.sphere(0.1, 10)
	head.material_override = gold
	head.position = Vector3(0, 0.06, 0.38)
	bird.add_child(head)
	var beak := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.0
	bm.bottom_radius = 0.035
	bm.height = 0.22
	beak.mesh = bm
	beak.material_override = white
	beak.position = Vector3(0, 0.05, 0.55)
	beak.rotation.x = PI / 2
	bird.add_child(beak)
	for s in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.85, 0.03, 0.24)
		wing.mesh = wm
		wing.material_override = white
		wing.position = Vector3(s * 0.5, 0.04, 0.02)
		wing.rotation = Vector3(0, s * -0.15, s * 0.18)
		bird.add_child(wing)
		var tip := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.3, 0.035, 0.2)
		tip.mesh = tm
		tip.material_override = dark
		tip.position = Vector3(s * 0.95, 0.12, -0.02)
		tip.rotation = Vector3(0, s * -0.15, s * 0.18)
		bird.add_child(tip)
		var eye := MeshInstance3D.new()
		eye.mesh = ArtKit.sphere(0.02, 6)
		eye.material_override = dark
		eye.position = Vector3(s * 0.07, 0.09, 0.44)
		bird.add_child(eye)


# --- The battery ----------------------------------------------------------------------

## The old coast battery: a thick concrete casemate dug into the hilltop,
## its gun still looking out to sea through the slit, a blast door hanging
## open at the back and the rooms inside left as the garrison left them.
static func bunker(dress: Node3D, id: int, solid: StaticBody3D) -> void:
	var c := SeaAreas.BUNKER_POS
	var yaw := 0.15  # the slit faces east, out to sea
	var half := Vector2(6.0, 4.2)
	var span := _ground_span(c, half + Vector2(1.0, 1.0), yaw)
	var fy := span.y + 0.15
	var root := Node3D.new()
	root.name = "Battery"
	root.position = Vector3(c.x, fy, c.y)
	root.rotation.y = yaw
	dress.add_child(root)
	var body := StaticBody3D.new()
	body.name = "SolidBattery"
	root.add_child(body)
	var t := 0.7
	var h := 2.8
	var depth := fy - span.x + 0.8
	# foundations down into the hill, then the floor slab
	_blk(root, Vector3(half.x * 2.0 + 0.4, depth, half.y * 2.0 + 0.4), Vector3(0, -depth * 0.5, 0), "darkconc", body)
	# walls: slit on the east (+x), door on the west, a partition inside
	var slit_w := 4.0
	var slit_lo := 1.1
	var slit_hi := 1.75
	_blk(root, Vector3(t, h, half.y * 2.0), Vector3(half.x - t * 0.5, h * 0.5, 0), "concrete").visible = false
	# east wall built round the slit
	_blk(root, Vector3(t, slit_lo, half.y * 2.0), Vector3(half.x - t * 0.5, slit_lo * 0.5, 0), "concrete", body)
	_blk(root, Vector3(t, h - slit_hi, half.y * 2.0), Vector3(half.x - t * 0.5, (h + slit_hi) * 0.5, 0), "concrete", body)
	for s in [-1.0, 1.0]:
		var w := half.y - slit_w * 0.5
		_blk(root, Vector3(t, slit_hi - slit_lo, w), Vector3(half.x - t * 0.5, (slit_lo + slit_hi) * 0.5, s * (slit_w * 0.5 + w * 0.5)), "concrete", body)
	# west wall with the doorway
	var door_w := 1.4
	for s in [-1.0, 1.0]:
		var w := half.y - door_w * 0.5
		_blk(root, Vector3(t, h, w), Vector3(-half.x + t * 0.5, h * 0.5, s * (door_w * 0.5 + w * 0.5)), "concrete", body)
	_blk(root, Vector3(t, h - 2.1, door_w), Vector3(-half.x + t * 0.5, (h + 2.1) * 0.5, 0), "concrete", body)
	for s in [-1.0, 1.0]:
		_blk(root, Vector3(half.x * 2.0, h, t), Vector3(0, h * 0.5, s * (half.y - t * 0.5)), "concrete", body)
	# partition: the magazine at the back, the gun room in front
	_blk(root, Vector3(0.3, h, half.y * 2.0 - 3.2), Vector3(-1.2, h * 0.5, -0.6 - 0.0), "concrete", body)
	# the roof slab, thick and chamfered, with earth heaped on and grass
	_blk(root, Vector3(half.x * 2.0 + 1.0, 0.9, half.y * 2.0 + 1.0), Vector3(0, h + 0.45, 0), "concrete", body)
	_blk(root, Vector3(half.x * 2.0 + 1.6, 0.25, half.y * 2.0 + 1.6), Vector3(0, h + 0.12, 0), "darkconc")
	# a visor over the slit
	_blk(root, Vector3(1.4, 0.25, slit_w + 1.2), Vector3(half.x + 0.6, slit_hi + 0.35, 0), "concrete", body, Basis(Vector3.BACK, -0.12))
	# turf on the roof: a low mound of rock-mesh earth, grassed
	var turf := AreaArt.rock_material("cliff", Color(0.45, 0.5, 0.3))
	for k in 5:
		var tp := Vector3(-half.x + 1.4 + k * 2.3, h + 0.9, (k % 2) * 0.8 - 0.4)
		AreaArt.boulder(root, tp, Vector3(3.6, 0.8, half.y * 2.0 + 0.4), 4400 + k, turf)
	var tuft := ArtKit.tuft_mesh(97, 0.5, Color(0.42, 0.52, 0.22), 12)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tuft
	mm.instance_count = 50
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	for i in 50:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)), Vector3(rng.randf_range(-half.x, half.x), h + 1.1 + rng.randf_range(0.0, 0.2), rng.randf_range(-half.y, half.y))))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = ArtKit.leaf_material()
	root.add_child(mmi)
	# the gun: a long barrel on a pivot mount, poking out through the slit
	var gun := Node3D.new()
	gun.name = "Gun"
	gun.position = Vector3(2.2, 0, 0)
	root.add_child(gun)
	var mount := ArtKit.lathe(PackedVector2Array([Vector2(1.0, 0.0), Vector2(1.0, 0.2), Vector2(0.6, 0.35), Vector2(0.5, 0.9), Vector2(0.0, 0.95)]), _mat("olive"), 16)
	gun.add_child(mount)
	AreaArt.add_box(body, Vector3(2.0, 1.0, 2.0), Transform3D(Basis(), Vector3(2.2, 0.5, 0)))
	_blk(gun, Vector3(1.8, 0.9, 0.18), Vector3(0, 1.15, 0.5), "olive")
	_blk(gun, Vector3(1.8, 0.9, 0.18), Vector3(0, 1.15, -0.5), "olive")
	_blk(gun, Vector3(1.6, 0.5, 0.8), Vector3(-0.3, 1.35, 0), "olive")
	var barrel := ArtKit.tube(PackedVector3Array([Vector3(-0.9, 1.4, 0), Vector3(1.0, 1.42, 0), Vector3(4.6, 1.5, 0), Vector3(4.65, 1.5, 0)]), PackedFloat32Array([0.24, 0.2, 0.13, 0.16]), _mat("olive"), 12)
	gun.add_child(barrel)
	_blk(gun, Vector3(0.12, 0.7, 1.3), Vector3(0.6, 1.5, 0), "steel")
	# a wheel for the traverse, and the breech
	var wheel := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.27
	wheel.mesh = tm
	wheel.material_override = _mat("steel")
	wheel.position = Vector3(-0.4, 1.1, 0.75)
	wheel.rotation.x = PI / 2
	gun.add_child(wheel)
	# magazine: shells racked along the wall, crates, a table with a map and
	# a telephone, bunks
	for k in 7:
		var sp := Vector3(-half.x + 1.0, 0.0, -half.y + 1.0 + k * 0.32)
		var shell := ArtKit.lathe(PackedVector2Array([Vector2(0.11, 0), Vector2(0.11, 0.5), Vector2(0.1, 0.62), Vector2(0.04, 0.78), Vector2(0.0, 0.8)]), _mat("rust" if k % 2 else "olive"), 10)
		shell.position = sp
		root.add_child(shell)
	_prop(root, "old_military_crate", 1.1, Vector3(-half.x + 1.4, 0, half.y - 1.2), 0.1)
	_prop(root, "ammo_box", 0.6, Vector3(-half.x + 2.6, 0, half.y - 0.9), -0.4)
	_prop(root, "ammo_box", 0.6, Vector3(0.6, 0, -half.y + 1.0), 0.9)
	# table
	var tp := Vector3(-0.2, 0, half.y - 1.3)
	_blk(root, Vector3(1.6, 0.06, 0.9), tp + Vector3(0, 0.78, 0), "darkplank", body)
	for s in [Vector2(-0.7, -0.38), Vector2(0.7, -0.38), Vector2(-0.7, 0.38), Vector2(0.7, 0.38)]:
		_blk(root, Vector3(0.06, 0.76, 0.06), tp + Vector3(s.x, 0.38, s.y), "darkplank")
	_blk(root, Vector3(0.9, 0.01, 0.6), tp + Vector3(0.1, 0.815, 0), "hessian")
	_blk(root, Vector3(0.22, 0.12, 0.16), tp + Vector3(-0.55, 0.87, 0.15), "olive")
	# a dim bulb in a cage
	var bulb := MeshInstance3D.new()
	bulb.mesh = ArtKit.sphere(0.06, 8)
	bulb.material_override = _mat("lamp")
	bulb.position = Vector3(0.5, h - 0.15, 0)
	root.add_child(bulb)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 1.1
	lamp.omni_range = 7.0
	lamp.position = Vector3(0.5, h - 0.4, 0)
	root.add_child(lamp)
	# the blast door, hanging open on its hinges outside the doorway
	var door := _blk(root, Vector3(0.12, 2.0, 1.5), Vector3(-half.x - 0.6, 1.0, door_w * 0.5 + 0.6), "rust", body, Basis(Vector3.UP, -1.1))
	door.name = "BlastDoor"
	for k in 3:
		_blk(root, Vector3(0.05, 0.1, 1.3), Vector3(-half.x - 0.68, 0.4 + k * 0.6, door_w * 0.5 + 0.6), "steel", null, Basis(Vector3.UP, -1.1))
	# the battery's number stencilled by the door, and a sandbagged blast wall
	_label(root, "BATTERY Nº 3", Vector3(-half.x - 0.01, 2.4, -1.8), -PI / 2, 0.004, Color(0.95, 0.92, 0.8), 96)
	_sandbag_wall(root, body, Vector3(-half.x - 2.6, 0, 0), 3.4, 3, 0.0)
	# a concrete apron round the door so it doesn't sit on a hillside
	_blk(root, Vector3(3.2, depth, half.y * 2.0 + 0.4), Vector3(-half.x - 1.6, -depth * 0.5 - 0.02, 0), "darkconc", body)
	var made := _model("fort_battery")
	if made != null:
		_hide_shapes(root, -0.1)
		gun.visible = false
		root.add_child(made)


## A straight wall of sandbags `length` long, `rows` high, centred on `at`,
## running along z (turned by `yaw`).
static func _sandbag_wall(root: Node3D, body: StaticBody3D, at: Vector3, length: float, rows: int, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _sandbag_mesh()
	var xfs: Array[Transform3D] = []
	for r in rows:
		var n := int(length / 0.62)
		for k in n:
			var z := -length * 0.5 + (k + 0.5 + (r % 2) * 0.5) * length / (n + 0.5)
			xfs.append(Transform3D(b * Basis(Vector3.UP, randf_range(-0.1, 0.1) + PI / 2), at + b * Vector3(0, 0.12 + r * 0.22, z)))
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat("sandbag")
	root.add_child(mmi)
	AreaArt.add_box(body, Vector3(0.5, rows * 0.22 + 0.05, length), Transform3D(b, at + Vector3(0, rows * 0.11, 0)))


static func _sandbag_mesh() -> Mesh:
	if not _mats.has("_bagmesh"):
		var cap := CapsuleMesh.new()
		cap.radius = 0.2
		cap.height = 0.62
		cap.radial_segments = 8
		cap.rings = 3
		var st := SurfaceTool.new()
		st.create_from(cap, 0)
		# lie it down and squash it flat
		var mesh := st.commit()
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		var arr := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in idx:
			var v := verts[i]
			var n := norms[i]
			out.set_normal(Vector3(n.y, n.x / 0.55, n.z).normalized())
			out.set_uv(uvs[i])
			out.add_vertex(Vector3(v.y, v.x * 0.55, v.z))
		out.generate_tangents()
		_mats["_bagmesh"] = out.commit()
	return _mats["_bagmesh"]


# --- Lookout, mast, huts --------------------------------------------------------------

## A timber lookout tower with a roofed platform, a ladder and a searchlight.
static func tower(dress: Node3D, id: int, solid: StaticBody3D, at: Vector2) -> void:
	var g := _ground_span(at, Vector2(1.8, 1.8), 0.0)
	var root := Node3D.new()
	root.position = Vector3(at.x, g.x, at.y)
	root.rotation.y = 0.5
	dress.add_child(root)
	var top := 7.5 + (g.y - g.x)
	var base := 1.9
	var head := 1.4
	var legs: Array[Vector3] = []
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var a := Vector3(s.x * base, -0.4, s.y * base)
		var b := Vector3(s.x * head, top, s.y * head)
		_rod(root, a, b + Vector3(0, 3.0, 0) * 0.0, 0.13, "darkplank", 6)
		legs.append(a)
		AreaArt.add_box(solid, Vector3(0.3, top, 0.3), Transform3D(Basis(Vector3.UP, 0.5), root.position + Basis(Vector3.UP, 0.5) * ((a + b) * 0.5)))
	# cross bracing on each face, in bays
	for bay in 3:
		var y0 := -0.2 + bay * top / 3.0
		var y1 := y0 + top / 3.0
		for f in 4:
			var s0: Vector2 = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)][f]
			var s1: Vector2 = [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)][f]
			var w0 := lerpf(base, head, y0 / top)
			var w1 := lerpf(base, head, y1 / top)
			_rod(root, Vector3(s0.x * w0, y0, s0.y * w0), Vector3(s1.x * w1, y1, s1.y * w1), 0.05, "darkplank", 5)
			_rod(root, Vector3(s1.x * w0, y0, s1.y * w0), Vector3(s0.x * w1, y1, s0.y * w1), 0.05, "darkplank", 5)
			_rod(root, Vector3(s0.x * w1, y1, s0.y * w1), Vector3(s1.x * w1, y1, s1.y * w1), 0.06, "darkplank", 5)
	# the platform, rails, a little roof
	_blk(root, Vector3(head * 2.0 + 0.8, 0.14, head * 2.0 + 0.8), Vector3(0, top, 0), "plank")
	for f in 4:
		var b := Basis(Vector3.UP, f * PI / 2)
		_blk(root, Vector3(head * 2.0 + 0.8, 0.06, 0.06), b * Vector3(0, top + 1.0, head + 0.37), "darkplank", null, b)
		_blk(root, Vector3(head * 2.0 + 0.8, 0.5, 0.04), b * Vector3(0, top + 0.35, head + 0.38), "plank", null, b)
		_rod(root, b * Vector3(head + 0.37, top, head + 0.37), b * Vector3(head + 0.37, top + 2.4, head + 0.37), 0.05, "darkplank", 5)
	var roof := ArtKit.lathe(PackedVector2Array([Vector2(2.6, top + 2.4), Vector2(0.0, top + 3.2)]), _mat("tin"), 4)
	roof.rotation.y = PI / 4
	root.add_child(roof)
	# ladder up the west leg
	var lx := -base - 0.1
	_rod(root, Vector3(lx, -0.4, -0.25), Vector3(-head - 0.1, top, -0.25), 0.03, "darkplank", 5)
	_rod(root, Vector3(lx, -0.4, 0.25), Vector3(-head - 0.1, top, 0.25), 0.03, "darkplank", 5)
	var rungs := int(top / 0.32)
	for k in rungs:
		var t := float(k) / rungs
		var x := lerpf(lx, -head - 0.1, t)
		_rod(root, Vector3(x, -0.4 + t * (top + 0.4), -0.25), Vector3(x, -0.4 + t * (top + 0.4), 0.25), 0.02, "darkplank", 4)
	# searchlight on a yoke, aimed out to sea
	var sl := Node3D.new()
	sl.name = "Searchlight"
	sl.position = Vector3(head - 0.2, top + 0.9, 0)
	sl.rotation = Vector3(0, -0.4, -0.15)
	root.add_child(sl)
	var drum := ArtKit.lathe(PackedVector2Array([Vector2(0.0, -0.3), Vector2(0.32, -0.28), Vector2(0.34, 0.25), Vector2(0.36, 0.3), Vector2(0.0, 0.3)]), _mat("olive"), 14)
	drum.rotation.z = -PI / 2
	sl.add_child(drum)
	var lens := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.3
	lm.bottom_radius = 0.3
	lm.height = 0.02
	lens.mesh = lm
	lens.material_override = _mat("glass")
	lens.position.x = 0.31
	lens.rotation.z = PI / 2
	sl.add_child(lens)
	_blk(sl, Vector3(0.06, 0.7, 0.8), Vector3(0, -0.35, 0), "steel")
	var made := _model("fort_tower")
	if made != null:
		_hide_shapes(root)
		sl.visible = false
		# the model's platform is 7.5 up; stretch the legs for a sloping foot
		made.position.y = -0.4
		made.scale.y = (top + 0.4) / 7.9
		var inner := made.get_child(0) as Node3D
		inner.position.y = 0.4
		root.add_child(made)


## A lattice radio mast with guy wires and a red light on top, and the
## operator's shed at its foot.
static func radio_mast(dress: Node3D, id: int, at: Vector2) -> void:
	var y0 := _h(at.x, at.y)
	var root := Node3D.new()
	root.position = Vector3(at.x, y0 - 0.2, at.y)
	dress.add_child(root)
	var hgt := 22.0
	var r := 0.55
	var corners: Array[Vector3] = []
	for k in 3:
		var a := k * TAU / 3.0
		corners.append(Vector3(cos(a) * r, 0, sin(a) * r))
	for c in corners:
		_rod(root, c, c * 0.5 + Vector3(0, hgt, 0), 0.04, "white", 5)
	# zigzag lacing between the legs
	var bays := 16
	for b in bays:
		var ya := hgt * b / bays
		var yb := hgt * (b + 1) / bays
		var sa := 1.0 - 0.5 * ya / hgt
		var sb := 1.0 - 0.5 * yb / hgt
		for k in 3:
			var c0 := corners[k]
			var c1 := corners[(k + 1) % 3]
			var mat := "glow" if false else ("white" if b % 2 == 0 else "trim")
			_rod(root, c0 * sa + Vector3(0, ya, 0), c1 * sb + Vector3(0, yb, 0), 0.018, "white", 4)
			_rod(root, c0 * sb + Vector3(0, yb, 0), c1 * sb + Vector3(0, yb, 0), 0.018, mat, 4)
	# aerials and the warning light
	_rod(root, Vector3(0, hgt, 0), Vector3(0, hgt + 3.0, 0), 0.03, "steel", 5)
	for k in 2:
		_rod(root, Vector3(-1.2, hgt - 2.0 - k * 3.0, 0), Vector3(1.2, hgt - 2.0 - k * 3.0, 0), 0.025, "steel", 4)
	var beacon := MeshInstance3D.new()
	beacon.mesh = ArtKit.sphere(0.14, 8)
	beacon.material_override = _mat("glow")
	beacon.position.y = hgt + 3.05
	root.add_child(beacon)
	var bl := OmniLight3D.new()
	bl.light_color = Color(1, 0.2, 0.1)
	bl.light_energy = 1.5
	bl.omni_range = 6.0
	bl.position.y = hgt + 3.1
	root.add_child(bl)
	# guy wires: three anchors out at two heights
	for k in 3:
		var a := k * TAU / 3.0 + PI / 3.0
		var dx := Vector2(cos(a), sin(a)) * 12.0
		var gy := _h(at.x + dx.x, at.y + dx.y) - (y0 - 0.2)
		var anchor := Vector3(dx.x, gy, dx.y)
		_blk(root, Vector3(0.6, 0.4, 0.6), anchor + Vector3(0, 0.1, 0), "darkconc")
		for hh in [hgt * 0.45, hgt * 0.9]:
			var s: float = 1.0 - 0.5 * hh / hgt
			_rod(root, anchor + Vector3(0, 0.3, 0), Vector3(cos(a) * r * s, hh, sin(a) * r * s), 0.008, "wire", 3)
	# the shed
	var shed := Node3D.new()
	shed.position = Vector3(3.2, _h(at.x + 3.2, at.y) - (y0 - 0.2), 0)
	shed.rotation.y = 0.3
	root.add_child(shed)
	_blk(shed, Vector3(2.6, 2.2, 2.0), Vector3(0, 1.0, 0), "plank")
	_blk(shed, Vector3(2.9, 0.1, 2.4), Vector3(0, 2.15, 0), "tin", null, Basis(Vector3.RIGHT, 0.1))
	_blk(shed, Vector3(0.9, 1.8, 0.05), Vector3(0.6, 0.9, 1.01), "trim")
	_blk(shed, Vector3(0.7, 0.5, 0.05), Vector3(-0.6, 1.3, 1.01), "glass")
	_rod(shed, Vector3(-1.0, 2.1, -0.6), Vector3(-3.0, 4.0, -0.6), 0.01, "wire", 3)
	var made := _model("fort_radio_mast")
	if made != null:
		var wires: Array = []
		for c in root.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).material_override == _mat("wire"):
				wires.append(c)
		_hide_shapes(root, -INF, wires + [bl])
		beacon.visible = false
		root.add_child(made)
		for k in 3:
			var a := k * TAU / 3.0 + PI / 3.0
			var dx := Vector2(cos(a), sin(a)) * 12.0
			var anchor := _model("fort_guy_anchor")
			if anchor != null:
				anchor.position = Vector3(dx.x, _h(at.x + dx.x, at.y + dx.y) - (y0 - 0.2), dx.y)
				root.add_child(anchor)
	var hut := _model("fort_radio_shed")
	if hut != null:
		_hide_shapes(shed)
		hut.position.y = -0.1
		shed.add_child(hut)


## A Nissen hut: a half-round shed of corrugated iron with timber ends.
static func nissen_hut(dress: Node3D, id: int, solid: StaticBody3D, at: Vector2, yaw: float) -> void:
	var length := 11.0
	var r := 2.9
	var g := _ground_span(at, Vector2(length * 0.5, r), yaw)
	var root := Node3D.new()
	root.position = Vector3(at.x, g.y - 0.1, at.y)
	root.rotation.y = yaw
	dress.add_child(root)
	var depth := g.y - g.x + 0.5
	_blk(root, Vector3(length + 0.6, depth, r * 2.0 + 0.4), Vector3(0, -depth * 0.5 + 0.1, 0), "darkconc")
	# the shell: a corrugated half cylinder along x
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 60
	var segs := 4
	for i in around:
		var a0 := PI * i / around
		var a1 := PI * (i + 1) / around
		var r0 := r + 0.05 * sin(a0 * r * 9.0)
		var r1 := r + 0.05 * sin(a1 * r * 9.0)
		for j in segs:
			var x0 := -length * 0.5 + length * j / segs
			var x1 := -length * 0.5 + length * (j + 1) / segs
			var p := [Vector3(x0, sin(a0) * r0, cos(a0) * r0), Vector3(x1, sin(a0) * r0, cos(a0) * r0),
				Vector3(x0, sin(a1) * r1, cos(a1) * r1), Vector3(x1, sin(a1) * r1, cos(a1) * r1)]
			var n0 := Vector3(0, sin(a0), cos(a0))
			var n1 := Vector3(0, sin(a1), cos(a1))
			var nn := [n0, n0, n1, n1]
			var uv := [Vector2(x0, a0 * r), Vector2(x1, a0 * r), Vector2(x0, a1 * r), Vector2(x1, a1 * r)]
			for k in [0, 2, 1, 1, 2, 3]:
				st.set_normal(nn[k])
				st.set_uv(uv[k])
				st.add_vertex(p[k])
			for k in [0, 1, 2, 1, 3, 2]:
				st.set_normal(-(nn[k] as Vector3))
				st.set_uv(uv[k])
				st.add_vertex(p[k])
	st.generate_tangents()
	var shell := MeshInstance3D.new()
	shell.mesh = st.commit()
	shell.material_override = _mat("tin")
	root.add_child(shell)
	AreaArt.add_box(solid, Vector3(length, r * 1.6, r * 2.0), Transform3D(Basis(Vector3.UP, yaw), root.position + Basis(Vector3.UP, yaw) * Vector3(0, r * 0.8, 0)))
	# ends: planked half discs with a door and windows
	for s in [-1.0, 1.0]:
		var end := Node3D.new()
		end.position.x = s * length * 0.5
		end.rotation.y = PI / 2 if s > 0 else -PI / 2
		root.add_child(end)
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.08
		cm.radial_segments = 24
		disc.mesh = cm
		disc.material_override = _mat("plank")
		disc.rotation.x = PI / 2
		end.add_child(disc)
		# the bottom half of the disc is buried in the slab
		_blk(end, Vector3(1.1, 2.1, 0.12), Vector3(0, 1.05, 0.03), "trim")
		for w in [-1.0, 1.0]:
			_blk(end, Vector3(0.8, 0.7, 0.1), Vector3(w * 1.6, 1.4, 0.03), "glass")
			_blk(end, Vector3(0.9, 0.08, 0.14), Vector3(w * 1.6, 1.02, 0.05), "trim")
	# a stovepipe and a row of oil drums down the side
	_rod(root, Vector3(-2.0, r * 0.9, 1.0), Vector3(-2.0, r + 1.4, 1.0), 0.1, "rust", 8)
	for k in 4:
		var drum := ArtKit.lathe(PackedVector2Array([Vector2(0.29, 0), Vector2(0.3, 0.05), Vector2(0.29, 0.45), Vector2(0.3, 0.5), Vector2(0.29, 0.88), Vector2(0.0, 0.88)]), _mat("olive" if k % 2 else "rust"), 12)
		drum.position = Vector3(-3.0 + k * 0.66, 0.1, r + 0.5)
		root.add_child(drum)
	var made := _model("fort_nissen_hut")
	if made != null:
		_hide_shapes(root, -0.1)
		for c in root.get_children():
			if c is Node3D and not (c is GeometryInstance3D) and c != made:
				(c as Node3D).visible = false
		made.position.y = 0.1
		root.add_child(made)


## The flagstaff: a white mast with a yard, halyards and a flag streaming
## out in the wind.
static func flagpole(dress: Node3D, id: int, at: Vector2) -> void:
	var y0 := _h(at.x, at.y)
	var root := Node3D.new()
	root.position = Vector3(at.x, y0, at.y)
	dress.add_child(root)
	_blk(root, Vector3(1.6, 0.4, 1.6), Vector3(0, 0.05, 0), "concrete")
	var pole := ArtKit.tube(PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 10.0, 0)]), PackedFloat32Array([0.1, 0.05]), _mat("white"), 8)
	root.add_child(pole)
	_rod(root, Vector3(-0.9, 7.2, 0), Vector3(0.9, 7.2, 0), 0.035, "white", 5)
	var ball := MeshInstance3D.new()
	ball.mesh = ArtKit.sphere(0.1, 8)
	ball.material_override = _mat("rust")
	ball.position.y = 10.05
	root.add_child(ball)
	_rod(root, Vector3(0.08, 1.2, 0), Vector3(0.08, 10.0, 0), 0.006, "wire", 3)
	var flag := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.4, 1.5)
	pm.subdivide_width = 16
	pm.subdivide_depth = 6
	pm.orientation = PlaneMesh.FACE_Z
	flag.mesh = pm
	flag.material_override = _flag_mat()
	flag.position = Vector3(1.25, 9.1, 0)
	root.add_child(flag)
	var made := _model("fort_flagpole")
	if made != null:
		_hide_shapes(root)
		root.add_child(made)


static func _flag_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 field : source_color = vec3(0.12, 0.2, 0.42);
uniform vec3 cross_col : source_color = vec3(0.92, 0.9, 0.84);
uniform vec3 band : source_color = vec3(0.72, 0.12, 0.1);
varying vec2 fuv;
void vertex() {
	float along = UV.x;
	VERTEX.z += sin(TIME * 4.0 - along * 7.0) * 0.18 * along + sin(TIME * 6.3 - along * 13.0 + UV.y * 3.0) * 0.05 * along;
	VERTEX.y -= along * along * 0.15;
	fuv = UV;
}
void fragment() {
	vec3 c = field;
	float cx = abs(fuv.x - 0.3);
	float cy = abs(fuv.y - 0.5);
	if (cx < 0.07 || cy < 0.1) c = cross_col;
	if (cx < 0.035 || cy < 0.05) c = band;
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


# --- Defences -------------------------------------------------------------------------

## A sandbagged ring with an old twin anti-aircraft gun in it.
static func gun_pit(dress: Node3D, id: int, solid: StaticBody3D, at: Vector2, rng: RandomNumberGenerator) -> void:
	var y0 := _h(at.x, at.y)
	var root := Node3D.new()
	root.position = Vector3(at.x, y0 - 0.15, at.y)
	root.rotation.y = rng.randf() * TAU
	dress.add_child(root)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _sandbag_mesh()
	var xfs: Array[Transform3D] = []
	var r := 2.6
	for row in 3:
		var n := int(TAU * r / 0.6)
		for k in n:
			var a := (k + (row % 2) * 0.5) * TAU / n
			if a > TAU - 0.6:
				continue  # the gap to walk in by
			var p := Vector3(cos(a) * r, 0.12 + row * 0.22, sin(a) * r)
			xfs.append(Transform3D(Basis(Vector3.UP, -a + rng.randf_range(-0.08, 0.08)), p))
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat("sandbag")
	root.add_child(mmi)
	for k in 8:
		var a := (k + 0.5) * (TAU - 0.6) / 8.0
		var c := Vector3(cos(a) * r, 0.4, sin(a) * r)
		AreaArt.add_box(solid, Vector3(0.5, 0.8, 2.0), Transform3D(Basis(Vector3.UP, root.rotation.y), root.position + Basis(Vector3.UP, root.rotation.y) * c) * Transform3D(Basis(Vector3.UP, -a), Vector3.ZERO))
	# the gun: pedestal, seat, twin barrels cocked up at the sky
	var ped := ArtKit.lathe(PackedVector2Array([Vector2(0.55, 0.0), Vector2(0.55, 0.12), Vector2(0.22, 0.22), Vector2(0.18, 0.9), Vector2(0.0, 0.95)]), _mat("olive"), 12)
	root.add_child(ped)
	AreaArt.add_box(solid, Vector3(0.9, 1.2, 0.9), Transform3D(Basis(), root.position + Vector3(0, 0.6, 0)))
	var head := Node3D.new()
	head.name = "Gun"
	head.position.y = 1.0
	head.rotation = Vector3(0, rng.randf() * TAU, 0)
	root.add_child(head)
	_blk(head, Vector3(0.7, 0.4, 0.5), Vector3(0, 0.1, 0), "olive")
	_blk(head, Vector3(0.05, 0.6, 0.6), Vector3(0.0, 0.35, 0.0), "steel")
	for s in [-0.16, 0.16]:
		var b := ArtKit.tube(PackedVector3Array([Vector3(-0.3, 0.2, s), Vector3(1.6, 1.0, s)]), PackedFloat32Array([0.05, 0.035]), _mat("steel"), 6)
		head.add_child(b)
	_blk(head, Vector3(0.3, 0.05, 0.3), Vector3(-0.6, -0.15, 0), "darkplank")
	# a spent shell box and an empty tin in the bottom
	_prop(root, "ammo_box", 0.5, Vector3(1.1, 0.0, -0.9), rng.randf() * TAU)
	var made := _model("fort_gun_pit")
	if made != null:
		_hide_shapes(root)
		head.visible = false
		root.add_child(made)


## A barbed wire fence along `pts`: angled pickets, strands sagging between,
## and a coil of concertina at the foot.
static func wire_line(dress: Node3D, id: int, pts: Array) -> void:
	var root := Node3D.new()
	dress.add_child(root)
	var posts: Array[Vector3] = []
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := maxi(1, int(a.distance_to(b) / 3.2))
		for k in n:
			var p := a.lerp(b, float(k) / n)
			posts.append(Vector3(p.x, _h(p.x, p.y), p.y))
	var last: Vector2 = pts[pts.size() - 1]
	posts.append(Vector3(last.x, _h(last.x, last.y), last.y))
	for p in posts:
		var picket := _model("fort_picket")
		if picket != null:
			picket.position = p
			root.add_child(picket)
		else:
			_rod(root, p + Vector3(0, -0.3, 0), p + Vector3(0.05, 1.35, 0.03), 0.04, "darkplank", 5)
	for strand in 3:
		var hy := 0.35 + strand * 0.4
		for i in posts.size() - 1:
			var a := posts[i] + Vector3(0, hy, 0)
			var b := posts[i + 1] + Vector3(0, hy, 0)
			var mid := (a + b) * 0.5 - Vector3(0, 0.1, 0)
			var w := ArtKit.tube(PackedVector3Array([a, mid, b]), PackedFloat32Array([0.008, 0.008, 0.008]), _mat("wire"), 3)
			root.add_child(w)
	# concertina coil along the foot, every other bay
	for i in range(0, posts.size() - 1, 2):
		var a := posts[i]
		var b := posts[i + 1]
		var dir := (b - a)
		var len := dir.length()
		var fwd := dir / maxf(len, 0.01)
		var side := fwd.cross(Vector3.UP).normalized()
		var coil := PackedVector3Array()
		var radii := PackedFloat32Array()
		var turns := int(len / 0.35)
		var steps := turns * 8
		for s in steps + 1:
			var t := float(s) / steps
			var ang := t * turns * TAU
			var g := a.lerp(b, t)
			g.y = _h(g.x, g.z)
			coil.append(g + fwd * 0.0 + side * (0.45 * cos(ang) + 0.6) + Vector3(0, 0.45 + 0.42 * sin(ang), 0))
			radii.append(0.008)
		var c := ArtKit.tube_mesh(coil, radii, 3, false)
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = _mat("wire")
		root.add_child(mi)


## A Czech hedgehog: three steel angles crossed at the middle.
static func hedgehog() -> Node3D:
	var made := _model("fort_hedgehog")
	if made != null:
		return made
	var root := Node3D.new()
	var dirs := [Vector3(1, 1, 0), Vector3(-1, 1, 1), Vector3(0, 1, -1)]
	for d: Vector3 in dirs:
		var dir := d.normalized()
		var b := Basis.looking_at(dir, Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.9 else Vector3.UP)
		for k in 2:
			var flange := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.18, 0.02, 2.0) if k == 0 else Vector3(0.02, 0.18, 2.0)
			flange.mesh = bm
			flange.material_override = _mat("rust")
			flange.basis = b
			flange.position = Vector3(0, 0.75, 0) + b * (Vector3(0, 0.09, 0) if k == 1 else Vector3(0.09, 0, 0)) * 0.0
			root.add_child(flange)
	return root
