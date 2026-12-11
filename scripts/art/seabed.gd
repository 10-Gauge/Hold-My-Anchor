class_name Seabed
## The places on the sea floor, each a Node3D with the local seabed at y = 0
## (SeaPlaces sets how far down that is). Everything you can swim into has
## colliders, so it holds the diver out of the rock and the steel.
##
## freighter(): a steel cargo ship sitting on the bottom with a list. A torn
##   hole in the starboard side lets you into the hold; a ramp climbs to the
##   tween deck (cabins, a mess), stairs climb to the main deck, and the
##   bridge at the stern has a door. Open cargo hatches drop back down.
## trench(): a long cleft in the seabed, its walls broken rock with spurs
##   jutting out, girders, a mast and a torn hull plate wedged across it,
##   a chain hanging down, and a faint glow of sea life at the bottom.
## reef(): a coral garden on a sandy rise: brain and boulder corals,
##   branching and staghorn corals, sea fans, sponges, anemones, sea grass.
## galleon(): an old wooden wreck broken in two, ribs showing, the stern
##   castle on its side, a snapped mast, cannons and shot spilled about.
## trawler_wreck(): a modern fishing boat lying on her side, nets trailing.

const SAND := Color(0.72, 0.66, 0.5)
const SAND_DARK := Color(0.42, 0.4, 0.33)
const ROCK := Color(0.38, 0.38, 0.38)
const ROCK_DARK := Color(0.22, 0.23, 0.25)
const RUST := Color(0.5, 0.25, 0.14)
const RUST_DARK := Color(0.3, 0.16, 0.1)
const HULL_BLACK := Color(0.14, 0.15, 0.16)
const STEEL := Color(0.4, 0.42, 0.42)
const ALGAE := Color(0.3, 0.42, 0.25)
const OLD_WOOD := Color(0.3, 0.26, 0.18)
const KELP := Color(0.32, 0.42, 0.16)
const BRASS := Color(0.75, 0.58, 0.25)


# --- Shared bits --------------------------------------------------------------------------

## A lumpy, faceted rock `size` across (baked, so its collider matches),
## solid unless `solid` is false.
static func rock(size: Vector3, col: Color, rng: RandomNumberGenerator, solid := true) -> Node3D:
	var n := Node3D.new()
	n.name = "Rock"
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 9
	sm.rings = 6
	var arrays := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 2.2
	for i in verts.size():
		var v := verts[i]
		var d := 1.0 + noise.get_noise_3dv(v * 2.0) * 0.45
		verts[i] = Vector3(v.x * size.x, maxf(v.y, -0.3) * size.y, v.z * size.z) * d
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in idx.size():
		var v := verts[idx[i]]
		var shade := 0.88 + fposmod(v.x * 3.7 + v.z * 5.3 + v.y * 1.3, 1.0) * 0.18
		st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
		st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _vertex_mat(0.95)
	n.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_convex_shape()
		body.add_child(cs)
		n.add_child(body)
	return n


## Painted lettering (a ship's name, a door sign).
static func _label(text: String, px: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIKit.heading_font()
	l.font_size = 64
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 0
	l.double_sided = false
	return l



static func _vertex_mat(rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	return m


## A rippled patch of seabed `radius` across, sloping away at the rim, with
## a collider. `col` tints it (sand, mud, coral sand).
static func floor_patch(radius: float, col: Color, rng: RandomNumberGenerator, lumps: float = 0.6) -> Node3D:
	var n := Node3D.new()
	n.name = "Floor"
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.05
	var steps := 36
	var cell := radius * 2.0 / steps
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in steps:
		for k in steps:
			var x0 := -radius + i * cell
			var z0 := -radius + k * cell
			var p := [Vector3(x0, 0, z0), Vector3(x0 + cell, 0, z0), Vector3(x0, 0, z0 + cell), Vector3(x0 + cell, 0, z0 + cell)]
			for j in 4:
				var q: Vector3 = p[j]
				q.y = _patch_height(q.x, q.z, radius, noise, lumps)
				p[j] = q
			for tri in [[0, 1, 2], [1, 3, 2]]:
				for v: Vector3 in face_up(p[tri[0]], p[tri[1]], p[tri[2]]):
					var shade := 0.9 + noise.get_noise_2d(v.x * 6.0, v.z * 6.0) * 0.15
					st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
					st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _vertex_mat(1.0)
	n.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	n.add_child(body)
	return n


static func _patch_height(x: float, z: float, radius: float, noise: FastNoiseLite, lumps: float) -> float:
	var r := Vector2(x, z).length() / radius
	var rim := smoothstep(0.75, 1.0, r) * -4.0
	var ripple := sin(x * 0.9 + noise.get_noise_2d(x * 3.0, z * 3.0) * 4.0) * 0.08
	return noise.get_noise_2d(x, z) * lumps * 2.0 + ripple + rim


## The three corners of a triangle in the order that faces it upwards.
static func face_up(a: Vector3, b: Vector3, c: Vector3) -> Array[Vector3]:
	if (c - a).cross(b - a).y >= 0.0:
		return [a, b, c]
	return [a, c, b]


## A strand of kelp `height` tall: a wavy ribbon of blades up a stem.
static func kelp(height: float, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	n.name = "Kelp"
	var segs := int(height / 0.6) + 1
	var prev := Vector3.ZERO
	var sway := rng.randf() * TAU
	for i in segs:
		var p := Vector3(sin(sway + i * 0.7) * 0.25, (i + 1) * height / segs, cos(sway + i * 0.5) * 0.2)
		var stem := Build.cylinder_mesh(0.03, 1.0, KELP.darkened(0.2), 5)
		Build.stretch_between(stem, prev, p)
		n.add_child(stem)
		var blade := Build.box_mesh(Vector3(0.13, 0.5, 0.015), KELP.darkened(rng.randf() * 0.2))
		blade.position = p + Vector3(0.07 * (1 if i % 2 == 0 else -1), -0.15, 0)
		blade.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, (0.5 if i % 2 == 0 else -0.5))
		n.add_child(blade)
		prev = p
	return n


## A crust of barnacles: little pale cones in a patch, on whatever `parent` is.
static func barnacles(parent: Node3D, at: Vector3, normal: Vector3, count: int, spread: float, rng: RandomNumberGenerator) -> void:
	var basis := Basis.looking_at(normal, Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT)
	for i in count:
		var b := Build.cylinder_mesh(0.05, 0.06, Color(0.85, 0.82, 0.74), 6, 0.02)
		var off := basis * Vector3(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread), 0)
		b.position = at + off
		b.basis = Basis(Quaternion(Vector3.UP, normal.normalized()))
		parent.add_child(b)


## Turns everything under `node` old and sunk: colours pulled towards a
## murky green-brown, as if it's been down there for `years`.
static func age(node: Node, amount: float) -> void:
	var murk := Color(0.25, 0.3, 0.22)
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var mat: Material = m.material_override
		if mat == null and m.mesh != null and m.mesh.get_surface_count() > 0:
			mat = m.mesh.surface_get_material(0)
		if mat is ShaderMaterial:
			var sm := (mat as ShaderMaterial).duplicate() as ShaderMaterial
			var c: Variant = sm.get_shader_parameter("albedo")
			if c is Color:
				sm.set_shader_parameter("albedo", (c as Color).lerp(murk, amount))
				m.material_override = sm
		elif mat is BaseMaterial3D:
			var bm := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
			bm.albedo_color = bm.albedo_color.lerp(murk, amount)
			bm.emission_enabled = false
			m.material_override = bm


## A box with a collider, coloured, for building hulls and decks.
static func _plate(parent: Node3D, size: Vector3, pos: Vector3, col: Color, solid := true) -> MeshInstance3D:
	var mi := Build.box_mesh(size, col)
	mi.position = pos
	parent.add_child(mi)
	if solid:
		parent.add_child(Build.static_collider(size, pos))
	return mi


## A floor `thick` deep over `rect` (x, z, w, d) at height y, leaving the
## rectangles in `holes` open. Cut into a grid on every hole edge.
static func _deck(parent: Node3D, rect: Rect2, y: float, thick: float, holes: Array, col: Color) -> void:
	var xs: Array[float] = [rect.position.x, rect.end.x]
	var zs: Array[float] = [rect.position.y, rect.end.y]
	for h: Rect2 in holes:
		xs.append_array([h.position.x, h.end.x])
		zs.append_array([h.position.y, h.end.y])
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		for k in zs.size() - 1:
			var cell := Rect2(xs[i], zs[k], xs[i + 1] - xs[i], zs[k + 1] - zs[k])
			if cell.size.x < 0.01 or cell.size.y < 0.01:
				continue
			var mid := cell.get_center()
			var open := not rect.has_point(mid)
			for h: Rect2 in holes:
				open = open or h.has_point(mid)
			if open:
				continue
			Build.with_pattern(_plate(parent, Vector3(cell.size.x, thick, cell.size.y), Vector3(mid.x, y - thick * 0.5, mid.y), col), Build.Pattern.RUST)


## A run of stairs from `a` (bottom, top surface of the lower floor) up to
## `b`, `width` wide: steps to look at, one smooth slope to walk or swim up.
static func _stairs(parent: Node3D, a: Vector3, b: Vector3, width: float, col: Color) -> void:
	var run := Vector2(b.x - a.x, b.z - a.z)
	var steps := maxi(int((b.y - a.y) / 0.3), 2)
	var yaw := atan2(run.x, run.y)
	var step_run := run.length() / steps
	for i in steps:
		var t := (i + 0.5) / steps
		var s := Build.box_mesh(Vector3(width, (b.y - a.y) / steps * (i + 1), step_run), col)
		var p := a.lerp(b, t)
		s.position = Vector3(p.x, a.y + (b.y - a.y) / steps * (i + 1) * 0.5, p.z)
		s.rotation.y = yaw
		parent.add_child(s)
	_slope(parent, a, b, width)
	# a handrail up each side
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * (width * 0.5 - 0.05)
	for sx in [-1.0, 1.0]:
		var rail := Build.cylinder_mesh(0.035, 1.0, STEEL, 6)
		Build.stretch_between(rail, a + side * sx + Vector3(0, 0.9, 0), b + side * sx + Vector3(0, 0.9, 0))
		parent.add_child(rail)
		for t in [0.1, 0.5, 0.9]:
			var post := Build.cylinder_mesh(0.03, 0.9, STEEL, 5)
			post.position = a.lerp(b, t) + side * sx + Vector3(0, 0.45, 0)
			parent.add_child(post)


## An invisible sloped collider from a to b, `width` wide.
static func _slope(parent: Node3D, a: Vector3, b: Vector3, width: float) -> void:
	var body := StaticBody3D.new()
	var d := b - a
	var length := d.length()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.2, length)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.position = (a + b) * 0.5 - Vector3(0, 0.1, 0)
	body.basis = Basis.looking_at(-d.normalized(), Vector3.UP)
	parent.add_child(body)


# --- The freighter ------------------------------------------------------------------------

const SHIP_HALF_W := 6.0
const SHIP_MID := 15.0      # the open hull runs z -15..15
const SHIP_H := 9.0
const HOLD_Y := 0.6
const TWEEN_Y := 4.7
const DECK_Y := 9.0
const BREACH := Rect2(-5.0, 0.6, 5.0, 3.6)  # z, y, length, height on the starboard side

static func freighter(seed_val: int = 7411) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var root := Node3D.new()
	root.name = "Freighter"
	var ship := Node3D.new()
	ship.name = "Ship"
	# she settled with a list to port, the torn side turned up a little
	ship.rotation = Vector3(0.03, 0.0, 0.09)
	ship.position = Vector3(0, -0.9, 0)
	root.add_child(ship)
	var w := SHIP_HALF_W
	# the bottom and the sides of the open middle
	_plate(ship, Vector3(w * 2, HOLD_Y, SHIP_MID * 2), Vector3(0, HOLD_Y * 0.5, 0), RUST_DARK)
	_hull_side(ship, -1, rng)
	_hull_side(ship, 1, rng)
	# bow and stern are solid, closed off by bulkheads
	_bow(ship, rng)
	_stern(ship)
	for z in [-SHIP_MID, SHIP_MID]:
		_plate(ship, Vector3(w * 2, SHIP_H - HOLD_Y, 0.3), Vector3(0, HOLD_Y + (SHIP_H - HOLD_Y) * 0.5, z), RUST)
	# decks: holes for the ramp (A), the drop down from the cargo hatch (B),
	# the cargo hatch itself (C) and the stairs (D)
	var a_hole := Rect2(-5.0, 5.0, 3.0, 5.5)
	var b_hole := Rect2(-2.0, -11.0, 4.0, 6.0)
	var c_hole := Rect2(-2.0, -11.0, 4.0, 6.0)
	var d_hole := Rect2(2.5, -10.0, 3.0, 6.5)
	var inside := Rect2(-w + 0.2, -SHIP_MID, w * 2 - 0.4, SHIP_MID * 2)
	_deck(ship, inside, TWEEN_Y, 0.3, [a_hole, b_hole], STEEL.darkened(0.2))
	_deck(ship, Rect2(-w, -SHIP_MID, w * 2, SHIP_MID * 2), DECK_Y, 0.3, [c_hole, d_hole], RUST.lerp(STEEL, 0.4))
	# hatch coamings round the openings on the main deck, the lid fallen off
	for r: Rect2 in [c_hole, d_hole]:
		_coaming(ship, r, DECK_Y)
	var lid := Build.box_mesh(Vector3(4.4, 0.25, 6.4), RUST)
	lid.position = Vector3(-3.5, DECK_Y + 0.6, -8.0)
	lid.rotation = Vector3(0.1, 0.3, -0.35)
	ship.add_child(lid)
	# ramp: hold floor up to the tween deck through hole A
	var ra := Vector3(-3.5, HOLD_Y, 0.5)
	var rb := Vector3(-3.5, TWEEN_Y, 10.0)
	var ramp := Build.box_mesh(Vector3(2.6, 0.15, ra.distance_to(rb)), STEEL)
	ramp.position = (ra + rb) * 0.5 - Vector3(0, 0.08, 0)
	ramp.basis = Basis.looking_at(-(rb - ra).normalized(), Vector3.UP)
	ship.add_child(ramp)
	for k in 10:
		var cleat := Build.box_mesh(Vector3(2.4, 0.05, 0.08), STEEL.lightened(0.1))
		cleat.position = ra.lerp(rb, (k + 0.5) / 10.0) + Vector3(0, 0.02, 0)
		ship.add_child(cleat)
	_slope(ship, ra, rb, 2.6)
	# stairs: tween deck up to the main deck through hole D
	_stairs(ship, Vector3(4.0, TWEEN_Y, -2.5), Vector3(4.0, DECK_Y, -9.6), 2.6, STEEL)
	_hold(ship, rng)
	_tween_deck(ship, rng)
	_bridge(ship, rng)
	_deck_dressing(ship, rng)
	# a cold light in the hold so the inside isn't pitch black
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.45, 0.7, 0.8)
	glow.light_energy = 0.8
	glow.omni_range = 16.0
	glow.position = Vector3(0, 3.0, -3.0)
	ship.add_child(glow)
	# what fell off her: the foremast, a lifeboat, a spill of containers
	var mast := Build.cylinder_mesh(0.3, 16.0, RUST, 10)
	mast.rotation = Vector3(0, 0.5, PI / 2 - 0.12)
	mast.position = Vector3(13, 1.2, 6)
	root.add_child(mast)
	root.add_child(Build.static_collider(Vector3(0.6, 0.6, 15.0), Vector3(13, 1.2, 6)))
	var boat := Props.rowboat(Color(0.85, 0.45, 0.1))
	boat.position = Vector3(-14, 0.2, -10)
	boat.rotation = Vector3(0.0, 1.1, 2.6)
	age(boat, 0.35)
	root.add_child(boat)
	for i in 3:
		var box := _container([Color(0.15, 0.35, 0.6), Color(0.7, 0.2, 0.15), Color(0.2, 0.5, 0.3)][i])
		box.position = Vector3(-15.0 + i * 3.5, 1.2 + (0.0 if i != 1 else 0.0), 12.0 + i * 2.0)
		box.rotation = Vector3(0, 0.3 + i * 0.6, (0.0 if i != 2 else 1.4))
		age(box, 0.4)
		root.add_child(box)
	var anchor := Props.anchor()
	anchor.scale = Vector3.ONE * 2.2
	anchor.position = Vector3(4, 0.2, 32)
	anchor.rotation = Vector3(0, 0.6, 1.3)
	age(anchor, 0.5)
	root.add_child(anchor)
	for k in 18:
		var link := Build.torus_mesh(0.12, 0.22, RUST_DARK, 8)
		link.position = Vector3(3.0 + sin(k * 0.3) * 0.6, 0.15, 21.5 + k * 0.6)
		link.rotation = Vector3(PI / 2 if k % 2 == 0 else 0.0, 0, PI / 2)
		root.add_child(link)
	return root


## One side of the hull: black topsides, a rusty boot topping, a white
## band, portholes, rust streaks and barnacles. Starboard (+1) has the hole.
static func _hull_side(ship: Node3D, sx: int, rng: RandomNumberGenerator) -> void:
	var x := sx * (SHIP_HALF_W - 0.175)
	var t := 0.35
	if sx < 0:
		_plate(ship, Vector3(t, SHIP_H, SHIP_MID * 2), Vector3(x, SHIP_H * 0.5, 0), HULL_BLACK)
	else:
		var z0 := BREACH.position.x
		var z1 := BREACH.end.x
		var y1 := BREACH.end.y
		_plate(ship, Vector3(t, SHIP_H, z0 + SHIP_MID), Vector3(x, SHIP_H * 0.5, (-SHIP_MID + z0) * 0.5), HULL_BLACK)
		_plate(ship, Vector3(t, SHIP_H, SHIP_MID - z1), Vector3(x, SHIP_H * 0.5, (SHIP_MID + z1) * 0.5), HULL_BLACK)
		_plate(ship, Vector3(t, SHIP_H - y1, z1 - z0), Vector3(x, y1 + (SHIP_H - y1) * 0.5, (z0 + z1) * 0.5), HULL_BLACK)
		# torn plates bent outward round the hole
		for i in 9:
			var edge := i % 3
			var p: Vector3
			match edge:
				0: p = Vector3(x, rng.randf_range(BREACH.position.y, y1), z0 + rng.randf_range(-0.2, 0.3))
				1: p = Vector3(x, rng.randf_range(BREACH.position.y, y1), z1 + rng.randf_range(-0.3, 0.2))
				_: p = Vector3(x, y1 + rng.randf_range(-0.1, 0.2), rng.randf_range(z0, z1))
			var shard := Build.box_mesh(Vector3(0.06, rng.randf_range(0.6, 1.4), rng.randf_range(0.4, 0.9)), RUST)
			shard.position = p + Vector3(0.35, 0, 0)
			shard.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.9, 0.9), rng.randf_range(0.4, 1.0))
			ship.add_child(shard)
	var out := sx * (SHIP_HALF_W + 0.01)
	var boot := Build.box_mesh(Vector3(0.04, 2.6, SHIP_MID * 2), RUST)
	boot.position = Vector3(out, 1.3, 0)
	ship.add_child(boot)
	var band := Build.box_mesh(Vector3(0.04, 0.3, SHIP_MID * 2), Color(0.8, 0.78, 0.72))
	band.position = Vector3(out, SHIP_H - 0.9, 0)
	ship.add_child(band)
	for k in 9:
		var z := -13.0 + k * 3.2
		if sx > 0 and z > BREACH.position.x - 0.5 and z < BREACH.end.x + 0.5:
			continue
		var port := Build.cylinder_mesh(0.28, 0.06, BRASS.darkened(0.4), 12)
		port.rotation.z = PI / 2
		port.position = Vector3(out + sx * 0.02, 6.4, z)
		ship.add_child(port)
		var glass := Build.cylinder_mesh(0.2, 0.07, Color(0.05, 0.12, 0.14), 12)
		glass.rotation.z = PI / 2
		glass.position = port.position + Vector3(sx * 0.01, 0, 0)
		ship.add_child(glass)
		# rust weeping down from each porthole
		var streak := Build.box_mesh(Vector3(0.03, rng.randf_range(1.5, 3.5), 0.18), RUST.darkened(0.1))
		streak.position = Vector3(out + sx * 0.015, 6.2 - streak.mesh.get_aabb().size.y * 0.5, z + rng.randf_range(-0.1, 0.1))
		ship.add_child(streak)
	for k in 6:
		barnacles(ship, Vector3(out, rng.randf_range(0.5, 3.0), rng.randf_range(-14, 14)), Vector3(sx, 0, 0), 14, 0.6, rng)
	# the name on each bow
	var name_l := _label("GANNET", 0.04, Color(0.82, 0.8, 0.72))
	name_l.position = Vector3(out + sx * 0.02, SHIP_H - 1.8, 12.0)
	name_l.rotation.y = sx * PI / 2
	ship.add_child(name_l)


static func _bow(ship: Node3D, rng: RandomNumberGenerator) -> void:
	var outline := PackedVector2Array([Vector2(-SHIP_HALF_W, SHIP_MID), Vector2(SHIP_HALF_W, SHIP_MID),
		Vector2(4.6, 19.0), Vector2(2.2, 21.8), Vector2(0, 22.6), Vector2(-2.2, 21.8), Vector2(-4.6, 19.0)])
	var h := SHIP_H + 0.6
	var mesh := Build.extrude_mesh(outline, h)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Build.mat(HULL_BLACK)
	mi.rotation.x = PI / 2
	mi.position.y = h * 0.5
	ship.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_convex_shape()
	cs.rotation.x = PI / 2
	cs.position.y = h * 0.5
	body.add_child(cs)
	ship.add_child(body)
	var deck := Build.extrude(outline, 0.05, RUST.lerp(STEEL, 0.4))
	deck.rotation.x = PI / 2
	deck.position.y = h + 0.03
	ship.add_child(deck)
	# the windlass and the bitts on the foredeck, the chain down the hawse
	var windlass := Build.cylinder_mesh(0.5, 2.2, STEEL.darkened(0.2), 12)
	windlass.rotation.z = PI / 2
	windlass.position = Vector3(0, h + 0.5, 17.5)
	ship.add_child(windlass)
	for sx in [-2.5, 2.5]:
		var bitt := Build.cylinder_mesh(0.22, 0.7, STEEL.darkened(0.2), 10)
		bitt.position = Vector3(sx, h + 0.35, 16.2)
		ship.add_child(bitt)
	var hawse := Build.cylinder_mesh(0.35, 0.1, Color(0.05, 0.05, 0.05), 12)
	hawse.rotation = Vector3(0, -0.5, PI / 2)
	hawse.position = Vector3(3.6, h - 1.5, 19.6)
	ship.add_child(hawse)
	for k in 7:
		var link := Build.torus_mesh(0.1, 0.19, RUST_DARK, 8)
		link.position = Vector3(3.6, h - 1.9 - k * 0.45, 19.9 + k * 0.12)
		link.rotation = Vector3(0, (PI / 2 if k % 2 == 0 else 0.0), 0)
		ship.add_child(link)
	barnacles(ship, Vector3(2.5, 1.5, 20.6), Vector3(0.6, 0, 0.8), 20, 0.8, rng)


static func _stern(ship: Node3D) -> void:
	var outline := PackedVector2Array([Vector2(-SHIP_HALF_W, -SHIP_MID), Vector2(SHIP_HALF_W, -SHIP_MID),
		Vector2(5.6, -19.5), Vector2(4.0, -21.4), Vector2(0, -22.0), Vector2(-4.0, -21.4), Vector2(-5.6, -19.5)])
	var mesh := Build.extrude_mesh(outline, SHIP_H)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Build.mat(HULL_BLACK)
	mi.rotation.x = PI / 2
	mi.position.y = SHIP_H * 0.5
	ship.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_convex_shape()
	cs.rotation.x = PI / 2
	cs.position.y = SHIP_H * 0.5
	body.add_child(cs)
	ship.add_child(body)
	var deck := Build.extrude(outline, 0.05, RUST.lerp(STEEL, 0.4))
	deck.rotation.x = PI / 2
	deck.position.y = SHIP_H + 0.03
	ship.add_child(deck)
	# rudder and a four-bladed screw under the stern
	var rudder := Build.box_mesh(Vector3(0.3, 4.0, 2.4), RUST_DARK)
	rudder.position = Vector3(0, 2.4, -23.0)
	rudder.rotation.y = 0.4
	ship.add_child(rudder)
	var hub := Build.sphere_mesh(0.45, BRASS.darkened(0.3), 10)
	hub.position = Vector3(0, 1.8, -22.2)
	ship.add_child(hub)
	for k in 4:
		var blade := Build.box_mesh(Vector3(0.12, 1.4, 0.6), BRASS.darkened(0.35))
		var holder := Node3D.new()
		holder.position = hub.position
		holder.rotation.z = k * PI / 2 + 0.3
		blade.position.y = 0.75
		blade.rotation.y = 0.5
		holder.add_child(blade)
		ship.add_child(holder)


## A raised steel lip round a deck opening.
static func _coaming(ship: Node3D, r: Rect2, y: float) -> void:
	var hgt := 0.7
	for side in 4:
		var horizontal := side < 2
		var size := Vector3(r.size.x + 0.3, hgt, 0.15) if horizontal else Vector3(0.15, hgt, r.size.y)
		var pos := Vector3(r.get_center().x, y + hgt * 0.5, r.position.y if side == 0 else r.end.y) if horizontal \
			else Vector3(r.position.x if side == 2 else r.end.x, y + hgt * 0.5, r.get_center().y)
		_plate(ship, size, pos, RUST)


## The hold: stacked crates, drums, a sunk car, a container burst open,
## silt drifted in through the hole.
static func _hold(ship: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 12:
		var c := Props.crate(rng.randf_range(0.9, 1.3), Color(0.45, 0.38, 0.26))
		c.position = Vector3(rng.randf_range(0.5, 4.5), HOLD_Y + (i % 3) * 1.0, rng.randf_range(4.0, 13.0))
		c.rotation.y = rng.randf_range(-0.3, 0.3)
		age(c, 0.4)
		ship.add_child(c)
	for i in 8:
		var drum := Props.barrel([Color(0.2, 0.42, 0.55), Color(0.65, 0.2, 0.12), Color(0.7, 0.6, 0.15)][i % 3])
		drum.position = Vector3(rng.randf_range(-5.0, -2.5), HOLD_Y, rng.randf_range(-14.0, -6.0))
		if i % 3 == 0:
			drum.rotation = Vector3(PI / 2, rng.randf() * TAU, 0)
			drum.position.y += 0.35
		age(drum, 0.45)
		ship.add_child(drum)
	var car := Kit.make("city/car_sedan.gltf", 4.3)
	if car != null:
		car.position = Vector3(2.5, HOLD_Y, -9.0)
		car.rotation.y = 1.4
		age(car, 0.5)
		ship.add_child(car)
		ship.add_child(Build.static_collider(Vector3(1.9, 1.5, 4.3), Vector3(2.5, HOLD_Y + 0.75, -9.0)))
	var box := _container(Color(0.15, 0.35, 0.6))
	box.position = Vector3(-3.3, HOLD_Y, -3.2)
	box.rotation = Vector3(0, 0.05, 0)
	age(box, 0.3)
	ship.add_child(box)
	# silt washed in through the hole, sloping down into the hold
	var silt := Build.dome_mesh(2.6, 0.9, Seabed.SAND_DARK, 14)
	silt.scale = Vector3(0.55, 1.0, 1.1)
	silt.position = Vector3(4.2, HOLD_Y - 0.2, -2.5)
	ship.add_child(silt)
	for i in 5:
		var k := kelp(rng.randf_range(1.5, 2.8), rng)
		k.position = Vector3(rng.randf_range(3.5, 5.5), HOLD_Y + 0.2, rng.randf_range(-4.5, -0.5))
		ship.add_child(k)


## The tween deck: a row of cabins down the starboard side with bunks and
## lockers, a mess room aft on the port side with a table and benches.
static func _tween_deck(ship: Node3D, rng: RandomNumberGenerator) -> void:
	var y := TWEEN_Y
	var wall_h := DECK_Y - TWEEN_Y - 0.3
	var wall_col := Color(0.62, 0.62, 0.55)
	# the corridor wall along x = 1.5 from z 0 to 15, a door into each cabin
	var cabins := [0.0, 5.0, 10.0, 15.0]
	for i in cabins.size() - 1:
		var z0: float = cabins[i]
		var z1: float = cabins[i + 1]
		var door0 := z0 + 1.6
		var door1 := door0 + 1.1
		_plate(ship, Vector3(0.12, wall_h, door0 - z0), Vector3(1.5, y + wall_h * 0.5, (z0 + door0) * 0.5), wall_col)
		_plate(ship, Vector3(0.12, wall_h, z1 - door1), Vector3(1.5, y + wall_h * 0.5, (door1 + z1) * 0.5), wall_col)
		_plate(ship, Vector3(0.12, wall_h - 2.1, door1 - door0), Vector3(1.5, y + 2.1 + (wall_h - 2.1) * 0.5, (door0 + door1) * 0.5), wall_col)
		var door := Build.box_mesh(Vector3(0.06, 2.0, 1.0), wall_col.darkened(0.25))
		door.position = Vector3(1.9, y + 1.0, door1 + 0.1)
		door.rotation.y = 1.2
		ship.add_child(door)
		# the cabin's own wall at its forward end
		if i < cabins.size() - 2:
			_plate(ship, Vector3(SHIP_HALF_W - 1.5, wall_h, 0.12), Vector3((1.5 + SHIP_HALF_W) * 0.5, y + wall_h * 0.5, z1), wall_col)
		var bunk := Build.box_mesh(Vector3(0.9, 0.25, 2.0), Color(0.45, 0.4, 0.32))
		bunk.position = Vector3(SHIP_HALF_W - 0.8, y + 0.6, (z0 + z1) * 0.5 + 0.8)
		ship.add_child(bunk)
		var upper := bunk.duplicate() as MeshInstance3D
		upper.position.y += 1.2
		upper.rotation.z = 0.25 if i == 1 else 0.0
		ship.add_child(upper)
		var mattress := Build.box_mesh(Vector3(0.8, 0.12, 1.9), Color(0.5, 0.5, 0.42))
		mattress.position = bunk.position + Vector3(0, 0.18, 0)
		ship.add_child(mattress)
		var locker := Build.box_mesh(Vector3(0.6, 1.8, 0.6), Color(0.35, 0.42, 0.4))
		locker.position = Vector3(2.0, y + 0.9, z0 + 0.5)
		ship.add_child(locker)
		var port := Build.cylinder_mesh(0.22, 0.05, Color(0.2, 0.35, 0.4), 12)
		port.rotation.z = PI / 2
		port.position = Vector3(SHIP_HALF_W - 0.4, y + 1.7, (z0 + z1) * 0.5)
		ship.add_child(port)
	# the mess: aft on the port side
	var table := Build.box_mesh(Vector3(1.4, 0.1, 3.4), Color(0.5, 0.4, 0.3))
	table.position = Vector3(-3.8, y + 0.8, -12.0)
	ship.add_child(table)
	var leg := Build.cylinder_mesh(0.08, 0.8, STEEL, 6)
	leg.position = Vector3(-3.8, y + 0.4, -12.0)
	ship.add_child(leg)
	for sx in [-1, 1]:
		var bench := Build.box_mesh(Vector3(0.45, 0.45, 3.0), Color(0.42, 0.34, 0.26))
		bench.position = Vector3(-3.8 + sx * 1.1, y + 0.22, -12.0)
		ship.add_child(bench)
	for k in 4:
		var mug := Build.cylinder_mesh(0.05, 0.1, [Color(0.9, 0.9, 0.85), Color(0.6, 0.2, 0.15)][k % 2], 8)
		mug.position = Vector3(-3.8 + rng.randf_range(-0.5, 0.5), y + 0.9, -12.0 + rng.randf_range(-1.3, 1.3))
		if k == 3:
			mug.rotation.z = PI / 2
		ship.add_child(mug)
	_plate(ship, Vector3(SHIP_HALF_W - 2.2, wall_h, 0.12), Vector3(-(SHIP_HALF_W + 2.2) * 0.5, y + wall_h * 0.5, -9.0), wall_col)
	var sign_l := _label("MESS", 0.012, Color(0.2, 0.2, 0.18))
	sign_l.position = Vector3(-4.0, y + 2.6, -8.93)
	ship.add_child(sign_l)


## The bridge at the stern: a deckhouse with windows all round, a door
## forward, the wheel, the telegraph and the chart table inside, the funnel
## behind and the radar mast on top.
static func _bridge(ship: Node3D, rng: RandomNumberGenerator) -> void:
	var y := DECK_Y
	var z0 := -20.0
	var z1 := -13.5
	var hw := 4.5
	var hgt := 3.2
	var col := Color(0.82, 0.8, 0.72)
	var zc := (z0 + z1) * 0.5
	# walls: back, sides, and the front with a door in the middle
	_plate(ship, Vector3(hw * 2, hgt, 0.2), Vector3(0, y + hgt * 0.5, z0), col)
	for sx in [-1, 1]:
		_plate(ship, Vector3(0.2, hgt, z1 - z0), Vector3(sx * hw, y + hgt * 0.5, zc), col)
		_plate(ship, Vector3(hw - 0.7, hgt, 0.2), Vector3(sx * (hw + 0.7) * 0.5, y + hgt * 0.5, z1), col)
	_plate(ship, Vector3(1.4, hgt - 2.2, 0.2), Vector3(0, y + 2.2 + (hgt - 2.2) * 0.5, z1), col)
	_plate(ship, Vector3(hw * 2 + 0.6, 0.25, z1 - z0 + 0.6), Vector3(0, y + hgt + 0.12, zc), col.darkened(0.1))
	# dark windows round the top
	for k in 5:
		var win := Build.box_mesh(Vector3(1.2, 0.9, 0.05), Color(0.08, 0.14, 0.16))
		win.position = Vector3(-3.4 + k * 1.7, y + 2.2, z1 + 0.11)
		ship.add_child(win)
	for sx in [-1, 1]:
		for k in 3:
			var win := Build.box_mesh(Vector3(0.05, 0.9, 1.2), Color(0.08, 0.14, 0.16))
			win.position = Vector3(sx * (hw + 0.11), y + 2.2, z0 + 1.2 + k * 2.0)
			ship.add_child(win)
	# inside: console with the wheel, a telegraph, the chart table
	var console := Build.box_mesh(Vector3(4.0, 1.1, 0.8), Color(0.3, 0.32, 0.3))
	console.position = Vector3(0, y + 0.55, z1 - 1.0)
	ship.add_child(console)
	var wheel := Props.ships_wheel()
	if wheel != null:
		wheel.scale = Vector3.ONE * 0.6
		wheel.position = Vector3(0, y + 0.4, z1 - 1.7)
		age(wheel, 0.3)
		ship.add_child(wheel)
	var tele := Build.cylinder_mesh(0.2, 1.1, BRASS.darkened(0.2), 10)
	tele.position = Vector3(1.6, y + 0.55, z1 - 2.0)
	ship.add_child(tele)
	var dial := Build.cylinder_mesh(0.28, 0.12, BRASS.darkened(0.1), 14)
	dial.rotation.x = PI / 2
	dial.position = Vector3(1.6, y + 1.25, z1 - 2.0)
	ship.add_child(dial)
	var chart := Build.box_mesh(Vector3(1.4, 0.9, 1.0), Color(0.4, 0.3, 0.22))
	chart.position = Vector3(-3.2, y + 0.45, z0 + 1.0)
	ship.add_child(chart)
	# the funnel behind, the radar mast on the roof
	var funnel := Build.cylinder_mesh(1.1, 4.0, Color(0.75, 0.25, 0.15), 14, 1.0)
	funnel.position = Vector3(0, y + hgt + 2.0, z0 - 0.9)
	funnel.rotation.x = -0.12
	ship.add_child(funnel)
	var band := Build.cylinder_mesh(1.13, 0.6, HULL_BLACK, 14)
	band.position = funnel.position + Vector3(0, 1.6, -0.2)
	band.rotation.x = -0.12
	ship.add_child(band)
	var mast := Build.cylinder_mesh(0.12, 3.0, STEEL, 8)
	mast.position = Vector3(1.5, y + hgt + 1.6, zc)
	mast.rotation.z = 0.3
	ship.add_child(mast)
	var radar := Build.box_mesh(Vector3(2.0, 0.15, 0.3), STEEL.lightened(0.1))
	radar.position = Vector3(2.0, y + hgt + 3.0, zc)
	radar.rotation = Vector3(0, 0.6, 0.3)
	ship.add_child(radar)
	barnacles(ship, Vector3(0, y + hgt + 0.3, z1 + 0.15), Vector3(0, 0.3, 1), 14, 1.0, rng)


## Rails along the main deck (some bent or gone), bollards, kelp growing
## from the deck, a lifeboat davit with no boat.
static func _deck_dressing(ship: Node3D, rng: RandomNumberGenerator) -> void:
	var y := DECK_Y
	for sx in [-1, 1]:
		var z := -13.0
		while z < 15.0:
			var gap := rng.randf() < 0.18
			if not gap:
				var post := Build.cylinder_mesh(0.04, 1.0, STEEL, 5)
				post.position = Vector3(sx * (SHIP_HALF_W - 0.15), y + 0.5, z)
				post.rotation.z = rng.randf_range(-0.15, 0.15)
				ship.add_child(post)
				var rail := Build.cylinder_mesh(0.035, 1.0, STEEL, 5)
				Build.stretch_between(rail, Vector3(sx * (SHIP_HALF_W - 0.15), y + 1.0, z), Vector3(sx * (SHIP_HALF_W - 0.15), y + 1.0 + rng.randf_range(-0.2, 0.1), z + 2.0))
				ship.add_child(rail)
			z += 2.0
		for k in 3:
			var bollard := Build.cylinder_mesh(0.22, 0.6, STEEL.darkened(0.2), 10)
			bollard.position = Vector3(sx * (SHIP_HALF_W - 0.8), y + 0.3, -8.0 + k * 8.0)
			ship.add_child(bollard)
	var davit := Build.box_mesh(Vector3(0.2, 1.0, 0.2), STEEL)
	Build.stretch_between(davit, Vector3(-SHIP_HALF_W + 0.5, y, -11.0), Vector3(-SHIP_HALF_W - 0.8, y + 2.6, -11.0))
	ship.add_child(davit)
	for i in 14:
		var k := kelp(rng.randf_range(1.5, 4.0), rng)
		k.position = Vector3(rng.randf_range(-5, 5), y, rng.randf_range(-12, 14))
		if c_hole_has(k.position):
			continue
		ship.add_child(k)


static func c_hole_has(p: Vector3) -> bool:
	return Rect2(-2.5, -11.5, 5.0, 7.0).has_point(Vector2(p.x, p.z)) or Rect2(2.0, -10.5, 4.0, 7.5).has_point(Vector2(p.x, p.z))


## A shipping container, 6 m, corrugated, doors at one end.
static func _container(col: Color) -> Node3D:
	var n := Node3D.new()
	var body := Build.box_mesh(Vector3(2.4, 2.5, 6.0), col)
	body.position.y = 1.25
	n.add_child(body)
	for k in 14:
		var rib := Build.box_mesh(Vector3(2.46, 2.3, 0.08), col.darkened(0.15))
		rib.position = Vector3(0, 1.25, -2.8 + k * 0.43)
		n.add_child(rib)
	for sx in [-0.6, 0.6]:
		var bar := Build.cylinder_mesh(0.03, 2.3, STEEL, 5)
		bar.position = Vector3(sx, 1.25, 3.02)
		n.add_child(bar)
	n.add_child(Build.static_collider(Vector3(2.4, 2.5, 6.0), Vector3(0, 1.25, 0)))
	return n


# --- The trench ---------------------------------------------------------------------------

const TRENCH_LEN := 150.0
const TRENCH_DEPTH := 26.0

## Runs along z, about 150 m long and 20-30 m across at the top, its floor
## 26 m below the seabed. The walls are a ragged height field; spurs of rock
## jut out of them, and wreckage is jammed across the gap.
static func trench(seed_val: int = 8803) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var n := Node3D.new()
	n.name = "Trench"
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.04
	var detail := FastNoiseLite.new()
	detail.seed = rng.randi()
	detail.frequency = 0.25
	var tn: Array[FastNoiseLite] = [noise, detail]
	var cell := 2.0
	var xs := int(70.0 / cell)
	var zs := int((TRENCH_LEN + 30.0) / cell)
	var grid: Array = []
	for i in xs + 1:
		var row: Array[Vector3] = []
		for k in zs + 1:
			var x := -35.0 + i * cell
			var z := -(TRENCH_LEN + 30.0) * 0.5 + k * cell
			row.append(Vector3(x, _trench_height(tn, x, z), z))
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in xs:
		for k in zs:
			var a: Vector3 = grid[i][k]
			var b: Vector3 = grid[i + 1][k]
			var c: Vector3 = grid[i][k + 1]
			var d: Vector3 = grid[i + 1][k + 1]
			for v: Vector3 in face_up(a, b, c) + face_up(b, d, c):
				st.set_color(_trench_colour(v, detail))
				st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Walls"
	mi.mesh = mesh
	mi.material_override = _vertex_mat(0.95)
	n.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	n.add_child(body)
	# rock spurs jutting out over the drop, both sides, all the way down
	for i in 46:
		var z := rng.randf_range(-TRENCH_LEN * 0.42, TRENCH_LEN * 0.42)
		var side := -1.0 if i % 2 == 0 else 1.0
		var depth := rng.randf_range(-TRENCH_DEPTH + 3.0, -2.0)
		var hw: float = _trench_half_w(z, tn)
		var centre := sin(z * 0.03) * 6.0
		# find the wall at this depth by walking in from the rim
		var x := centre + side * hw
		while absf(x - centre) > 2.0 and _trench_height(tn, x, z) < depth:
			x -= side * 0.5
		var spur := rock(Vector3(rng.randf_range(4.0, 8.0), rng.randf_range(1.5, 3.0), rng.randf_range(2.5, 5.0)), ROCK.darkened(rng.randf() * 0.3), rng)
		spur.position = Vector3(x - side * 1.0, depth, z)
		spur.rotation = Vector3(0, rng.randf_range(-0.4, 0.4), side * rng.randf_range(-0.3, 0.1))
		n.add_child(spur)
	for i in 30:
		var z := rng.randf_range(-TRENCH_LEN * 0.45, TRENCH_LEN * 0.45)
		var centre := sin(z * 0.03) * 6.0
		var x := centre + rng.randf_range(-5.0, 5.0)
		var b := rock(Vector3.ONE * rng.randf_range(1.5, 4.0), ROCK_DARK, rng)
		b.position = Vector3(x, _trench_height(tn, x, z) - 0.4, z)
		n.add_child(b)
	_trench_wreckage(n, rng, tn)
	# kelp on the rims, a glow of small life on the floor
	for i in 60:
		var z := rng.randf_range(-TRENCH_LEN * 0.5, TRENCH_LEN * 0.5)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var x := sin(z * 0.03) * 6.0 + side * (_trench_half_w(z, tn) + rng.randf_range(0.5, 6.0))
		var k := kelp(rng.randf_range(2.0, 5.0), rng)
		k.position = Vector3(x, _trench_height(tn, x, z), z)
		n.add_child(k)
	var glow_mat := Build.emissive(Color(0.3, 0.9, 0.85), 2.2)
	for i in 70:
		var z := rng.randf_range(-TRENCH_LEN * 0.4, TRENCH_LEN * 0.4)
		var x := sin(z * 0.03) * 6.0 + rng.randf_range(-4.0, 4.0)
		var dot := Build.sphere_mesh(rng.randf_range(0.05, 0.12), Color.WHITE, 6)
		dot.material_override = glow_mat
		dot.position = Vector3(x, _trench_height(tn, x, z) + 0.1, z)
		n.add_child(dot)
	for k in 5:
		var z := -55.0 + k * 27.0
		var light := OmniLight3D.new()
		light.light_color = Color(0.3, 0.8, 0.8)
		light.light_energy = 0.7
		light.omni_range = 14.0
		light.position = Vector3(sin(z * 0.03) * 6.0, -TRENCH_DEPTH + 3.0, z)
		n.add_child(light)
	return n


static func _trench_half_w(z: float, tn: Array[FastNoiseLite]) -> float:
	return 10.0 + sin(z * 0.045) * 3.0 + tn[0].get_noise_1d(z * 2.0) * 3.0


## The height of the trench floor and walls at (x, z).
static func _trench_height(tn: Array[FastNoiseLite], x: float, z: float) -> float:
	var noise := tn[0]
	var hw := _trench_half_w(z, tn)
	var end := smoothstep(TRENCH_LEN * 0.42, TRENCH_LEN * 0.5, absf(z))
	var ax := absf(x - sin(z * 0.03) * 6.0)
	var floor_y := -TRENCH_DEPTH + noise.get_noise_2d(x * 2.0, z * 2.0) * 2.0
	# the walls step down in ragged ledges
	var t := clampf((ax - hw * 0.35) / (hw * 0.65), 0.0, 1.0)
	var stepped := floorf(t * 5.0) / 5.0 + smoothstep(0.0, 1.0, fmod(t * 5.0, 1.0)) / 5.0
	var wall := lerpf(floor_y, 0.0, pow(stepped, 0.8))
	var y := lerpf(wall, noise.get_noise_2d(x, z) * 0.8, end)
	if ax > hw:
		y = noise.get_noise_2d(x, z) * 0.8
	return y + tn[1].get_noise_2d(x, z) * (1.4 if ax < hw else 0.3)


static func _trench_colour(v: Vector3, detail: FastNoiseLite) -> Color:
	var speck := detail.get_noise_2d(v.x * 4.0, v.z * 4.0) * 0.06
	var col: Color
	if v.y > -1.2:
		col = SAND.darkened(0.15)
	elif v.y > -TRENCH_DEPTH + 3.0:
		# bands of strata, darker the deeper it goes
		var band := sin(v.y * 1.7 + detail.get_noise_2d(v.z, v.x) * 2.0) * 0.5 + 0.5
		var deep := clampf(-v.y / TRENCH_DEPTH, 0.0, 1.0)
		col = Color(0.36, 0.33, 0.3).lerp(Color(0.2, 0.2, 0.22), band * 0.7).darkened(deep * 0.45)
	else:
		col = SAND_DARK.darkened(0.35)
	return Color(col.r + speck, col.g + speck, col.b + speck)


## Wreckage across the trench: girders from wall to wall at different
## depths, a broken mast leaning in, a hull plate wedged, a chain hanging
## down from a rim, a boiler and an anchor at the bottom.
static func _trench_wreckage(n: Node3D, rng: RandomNumberGenerator, tn: Array[FastNoiseLite]) -> void:
	for i in 7:
		var z := -55.0 + i * 17.0 + rng.randf_range(-4.0, 4.0)
		var depth := rng.randf_range(-TRENCH_DEPTH + 5.0, -4.0)
		var centre := sin(z * 0.03) * 6.0
		var span := _trench_half_w(z, tn) * rng.randf_range(0.7, 1.0)
		var a := Vector3(centre - span, depth + rng.randf_range(-2.0, 2.0), z + rng.randf_range(-3.0, 3.0))
		var b := Vector3(centre + span, depth + rng.randf_range(-2.0, 2.0), z + rng.randf_range(-3.0, 3.0))
		var piece := Node3D.new()
		n.add_child(piece)
		match i % 3:
			0:
				# an I-beam: web and two flanges
				var web := Build.box_mesh(Vector3(0.08, 1.0, 0.6), RUST)
				Build.stretch_between(web, a, b)
				piece.add_child(web)
				for f in [-0.3, 0.3]:
					var flange := Build.box_mesh(Vector3(0.5, 1.0, 0.06), RUST_DARK)
					Build.stretch_between(flange, a + Vector3(0, f, 0), b + Vector3(0, f, 0))
					piece.add_child(flange)
			1:
				var mast := Build.cylinder_mesh(0.35, 1.0, OLD_WOOD, 10)
				Build.stretch_between(mast, a, b + Vector3(0, 6.0, 0))
				piece.add_child(mast)
				b = b + Vector3(0, 6.0, 0)
			_:
				var plate := Build.box_mesh(Vector3(3.5, 1.0, 0.12), RUST)
				Build.stretch_between(plate, a, b)
				piece.add_child(plate)
				for k in 8:
					var rivet := Build.sphere_mesh(0.06, RUST_DARK, 5)
					rivet.position = a.lerp(b, (k + 0.5) / 8.0) + Vector3(0, 1.2, 0.08)
					piece.add_child(rivet)
		var len := a.distance_to(b)
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.8, 0.8, len)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		body.position = (a + b) * 0.5
		body.basis = Basis.looking_at((b - a).normalized(), Vector3.UP)
		piece.add_child(body)
		barnacles(piece, (a + b) * 0.5 + Vector3(0, 0.4, 0), Vector3.UP, 10, 1.0, rng)
	# a chain hanging into the dark from the east rim
	var top := Vector3(sin(10.0 * 0.03) * 6.0 + _trench_half_w(10.0, tn) - 1.0, 0.5, 10.0)
	for k in 40:
		var link := Build.torus_mesh(0.1, 0.2, RUST_DARK, 8)
		link.position = top + Vector3(-k * 0.06, -k * 0.5, sin(k * 0.3) * 0.2)
		link.rotation = Vector3((PI / 2 if k % 2 == 0 else 0.0), 0, 0)
		n.add_child(link)
	# a ship's boiler and an anchor on the bottom
	var boiler := Build.cylinder_mesh(1.6, 4.5, RUST_DARK, 16)
	boiler.rotation = Vector3(PI / 2, 0.4, 0)
	var bz := 22.0
	boiler.position = Vector3(sin(bz * 0.03) * 6.0 + 1.5, _trench_height(tn, sin(bz * 0.03) * 6.0, bz) + 1.2, bz)
	n.add_child(boiler)
	var bshape := Build.static_collider(Vector3(3.2, 3.2, 4.5), boiler.position)
	bshape.rotation.y = 0.4
	n.add_child(bshape)
	for k in 3:
		var door := Build.cylinder_mesh(0.4, 0.1, RUST, 10)
		door.rotation = Vector3(0, 0.4, 0)
		door.position = boiler.position + Vector3(sin(0.4) * 2.3, -0.6 + k * 0.6, cos(0.4) * 2.3)
		n.add_child(door)
	var anchor := Props.anchor()
	anchor.scale = Vector3.ONE * 2.6
	var az := -30.0
	anchor.position = Vector3(sin(az * 0.03) * 6.0, _trench_height(tn, sin(az * 0.03) * 6.0, az) + 0.2, az)
	anchor.rotation = Vector3(0, 1.1, 1.35)
	age(anchor, 0.6)
	n.add_child(anchor)


# --- The coral reef -----------------------------------------------------------------------

const CORAL_COLOURS := [Color(0.95, 0.45, 0.45), Color(1.0, 0.6, 0.25), Color(0.7, 0.35, 0.8),
	Color(0.95, 0.85, 0.35), Color(0.3, 0.75, 0.7), Color(0.95, 0.55, 0.7), Color(0.55, 0.8, 0.35)]

## A coral garden about 60 m across: a sandy rise with coral heads in
## clusters, gullies of sand between, sea grass round the edge.
static func reef(seed_val: int = 9901, radius: float = 32.0) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var n := Node3D.new()
	n.name = "Reef"
	n.add_child(floor_patch(radius + 10.0, Color(0.86, 0.8, 0.62), rng, 0.8))
	var clusters := int(radius * 0.5)
	for c in clusters:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius * 0.85
		var centre := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var count := rng.randi_range(5, 10)
		for i in count:
			var p := centre + Vector3(rng.randf_range(-3.0, 3.0), -0.2, rng.randf_range(-3.0, 3.0))
			var col: Color = CORAL_COLOURS[rng.randi() % CORAL_COLOURS.size()]
			var piece: Node3D
			match rng.randi() % 7:
				0, 1: piece = brain_coral(rng.randf_range(0.6, 1.6), col, rng)
				2: piece = branch_coral(rng.randf_range(0.8, 1.6), col, rng)
				3: piece = staghorn(rng.randf_range(1.0, 2.0), col, rng)
				4: piece = sea_fan(rng.randf_range(1.0, 2.2), col, rng)
				5: piece = tube_sponge(rng.randf_range(0.6, 1.4), col, rng)
				_: piece = anemone(rng.randf_range(0.3, 0.6), col, rng)
			piece.position = p
			piece.rotation.y = rng.randf() * TAU
			n.add_child(piece)
		var boulder := rock(Vector3(rng.randf_range(2.0, 4.0), rng.randf_range(1.0, 2.0), rng.randf_range(2.0, 3.5)), Color(0.55, 0.52, 0.46), rng)
		boulder.position = centre - Vector3(0, 0.4, 0)
		n.add_child(boulder)
		for i in 3:
			var top := brain_coral(rng.randf_range(0.4, 0.8), CORAL_COLOURS[rng.randi() % CORAL_COLOURS.size()], rng)
			top.position = centre + Vector3(rng.randf_range(-1.0, 1.0), 0.8, rng.randf_range(-1.0, 1.0))
			n.add_child(top)
	for i in 40:
		var a := rng.randf() * TAU
		var r := rng.randf_range(radius * 0.8, radius * 1.1)
		var g := sea_grass(rng)
		g.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
		n.add_child(g)
	return n


## A rounded coral head with winding grooves.
static func brain_coral(size: float, col: Color, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var dome := Build.sphere_mesh(size * 0.5, col, 14)
	dome.scale = Vector3(1.0, 0.7, 1.0 + rng.randf_range(-0.1, 0.2))
	dome.position.y = size * 0.2
	n.add_child(dome)
	for k in 5:
		var groove := Build.torus_mesh(size * (0.1 + k * 0.07), size * (0.12 + k * 0.07), col.darkened(0.3), 14)
		groove.position.y = size * (0.52 - k * 0.06)
		groove.scale = Vector3(1.0, 1.0, 0.8 + rng.randf() * 0.4)
		groove.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, 0)
		n.add_child(groove)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = size * 0.45
	cs.shape = sphere
	cs.position.y = size * 0.15
	body.add_child(cs)
	n.add_child(body)
	return n


## A bush of forking branches with rounded tips.
static func branch_coral(size: float, col: Color, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	_branch(n, Vector3.ZERO, Vector3.UP, size * 0.45, 0.06 * size + 0.03, col, rng, 3)
	return n


static func _branch(n: Node3D, from: Vector3, dir: Vector3, length: float, radius: float, col: Color, rng: RandomNumberGenerator, depth: int) -> void:
	var to := from + dir * length
	var limb := Build.cylinder_mesh(radius, 1.0, col, 6, radius * 0.75)
	Build.stretch_between(limb, from, to)
	n.add_child(limb)
	if depth <= 0:
		var tip := Build.sphere_mesh(radius * 1.2, col.lightened(0.2), 6)
		tip.position = to
		n.add_child(tip)
		return
	for i in 2 + (1 if rng.randf() < 0.4 else 0):
		var d := (dir + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(0.1, 0.4), rng.randf_range(-0.7, 0.7))).normalized()
		_branch(n, to, d, length * 0.75, radius * 0.75, col, rng, depth - 1)


## Long antler-like prongs splaying out low.
static func staghorn(size: float, col: Color, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	for i in rng.randi_range(6, 10):
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), rng.randf_range(0.4, 1.0), sin(a)).normalized()
		_branch(n, Vector3.ZERO, d, size * 0.4, 0.07, col.lerp(Color(0.85, 0.75, 0.6), 0.4), rng, 2)
	return n


## A flat lacy fan on a short stalk.
static func sea_fan(size: float, col: Color, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var stalk := Build.cylinder_mesh(0.05, 0.3, col.darkened(0.3), 6)
	stalk.position.y = 0.15
	n.add_child(stalk)
	var fan := Build.cylinder_mesh(size * 0.5, 0.03, col, 18)
	fan.rotation.x = PI / 2
	fan.scale = Vector3(1.0, 1.0, 0.8)
	fan.position.y = 0.3 + size * 0.4
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = _lace()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	fan.material_override = m
	n.add_child(fan)
	return n


static func _lace() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var u := x / 63.0 - 0.5
			var v := y / 63.0 - 0.5
			var r := Vector2(u, v).length()
			var ang := atan2(v, u)
			var vein := absf(sin(ang * 14.0)) < 0.18 or absf(sin(r * 40.0)) < 0.25
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if vein and r < 0.5 else 0.0))
	return ImageTexture.create_from_image(img)


## A clump of open-ended tubes.
static func tube_sponge(size: float, col: Color, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	for i in rng.randi_range(3, 6):
		var h := size * rng.randf_range(0.6, 1.2)
		var tube := Build.cylinder_mesh(size * 0.12, h, col, 10, size * 0.15)
		tube.position = Vector3(rng.randf_range(-0.25, 0.25) * size, h * 0.5, rng.randf_range(-0.25, 0.25) * size)
		tube.rotation = Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		n.add_child(tube)
		var hole := Build.cylinder_mesh(size * 0.1, 0.02, col.darkened(0.6), 10)
		hole.position = tube.position + Vector3(0, h * 0.5, 0)
		hole.rotation = tube.rotation
		n.add_child(hole)
	return n


## A soft anemone: a short column with a crown of waving tentacles.
static func anemone(size: float, col: Color, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var column := Build.cylinder_mesh(size * 0.4, size * 0.5, col.darkened(0.2), 10)
	column.position.y = size * 0.25
	n.add_child(column)
	for i in 14:
		var a := TAU * i / 14.0
		var t := Build.capsule_mesh(size * 0.06, size * 0.8, col.lightened(0.2))
		t.position = Vector3(cos(a) * size * 0.3, size * 0.75, sin(a) * size * 0.3)
		t.rotation = Vector3(sin(a) * 0.6, 0, -cos(a) * 0.6)
		n.add_child(t)
	return n


## A tuft of sea grass.
static func sea_grass(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	for i in rng.randi_range(5, 9):
		var blade := Build.box_mesh(Vector3(0.06, rng.randf_range(0.5, 1.2), 0.01), Color(0.35, 0.55, 0.25).darkened(rng.randf() * 0.25))
		blade.position = Vector3(rng.randf_range(-0.2, 0.2), blade.mesh.get_aabb().size.y * 0.5, rng.randf_range(-0.2, 0.2))
		blade.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		n.add_child(blade)
	return n


# --- The old galleon ----------------------------------------------------------------------

## About 30 m of an old sailing ship broken in two and half sunk in the sand:
## the bow half upright with its ribs bare, the stern castle on its side with
## its windows and lantern, the mainmast snapped, cannons and round shot
## spilled, a figurehead in the sand.
static func galleon(seed_val: int = 1688) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var n := Node3D.new()
	n.name = "Galleon"
	n.add_child(floor_patch(30.0, Color(0.74, 0.68, 0.52), rng, 0.5))
	# the bow half: planked lower hull, ribs standing up above it
	var bow := Node3D.new()
	bow.position = Vector3(0, -0.8, 6)
	bow.rotation = Vector3(0.06, 0.2, -0.12)
	n.add_child(bow)
	for sx in [-1, 1]:
		for k in 6:
			var strake := Build.box_mesh(Vector3(0.12, 0.38, 12.0 - k * 0.6), OLD_WOOD.darkened(0.05 * (k % 2)))
			strake.position = Vector3(sx * (2.8 - k * 0.12 + k * k * 0.03), 0.3 + k * 0.4, -k * 0.1)
			strake.rotation.z = sx * -0.15
			bow.add_child(strake)
		bow.add_child(Build.static_collider(Vector3(0.3, 2.5, 12.0), Vector3(sx * 2.7, 1.25, 0)))
	var ribs := Props.wreck_ribs(12.0, rng)
	ribs.scale = Vector3(2.0, 2.2, 1.0)
	ribs.position.y = 1.0
	bow.add_child(ribs)
	var stem := Build.box_mesh(Vector3(0.4, 6.0, 0.5), OLD_WOOD)
	stem.position = Vector3(0, 3.0, 6.3)
	stem.rotation.x = 0.35
	bow.add_child(stem)
	var head := _figurehead()
	head.position = Vector3(3.0, 0.2, 14.0)
	head.rotation = Vector3(0, 0.8, 1.35)
	n.add_child(head)
	# the stern castle on its side
	var stern := Node3D.new()
	stern.position = Vector3(-2.0, 1.6, -9.0)
	stern.rotation = Vector3(0.0, -0.35, 1.25)
	n.add_child(stern)
	_plate(stern, Vector3(6.0, 5.0, 7.0), Vector3(0, 0, 0), OLD_WOOD)
	# planking strakes and wales round the castle, a rail along the top
	for k in 9:
		var y := -2.3 + k * 0.55
		for sx in [-1, 1]:
			var strake := Build.box_mesh(Vector3(0.06, 0.08, 7.0), OLD_WOOD.darkened(0.3 if k % 3 == 0 else 0.15))
			strake.position = Vector3(sx * 3.02, y, 0)
			stern.add_child(strake)
		var back := Build.box_mesh(Vector3(6.0, 0.08, 0.06), OLD_WOOD.darkened(0.25))
		back.position = Vector3(0, y, -3.52)
		stern.add_child(back)
	for sx in [-1, 1]:
		for k in 5:
			var baluster := Build.cylinder_mesh(0.06, 0.7, OLD_WOOD.lightened(0.05), 6)
			baluster.position = Vector3(sx * 2.8, 2.85, -3.0 + k * 1.5)
			stern.add_child(baluster)
		var rail := Build.box_mesh(Vector3(0.15, 0.12, 6.6), OLD_WOOD.lightened(0.05))
		rail.position = Vector3(sx * 2.8, 3.25, 0)
		stern.add_child(rail)
	var rudder := Build.box_mesh(Vector3(0.3, 4.2, 1.2), OLD_WOOD.darkened(0.2))
	rudder.position = Vector3(0, -0.6, -4.1)
	stern.add_child(rudder)
	for k in 3:
		var pintle := Build.box_mesh(Vector3(0.36, 0.12, 0.5), Color(0.25, 0.22, 0.2))
		pintle.position = Vector3(0, -2.0 + k * 1.3, -3.7)
		stern.add_child(pintle)
	for k in 3:
		var win := Build.box_mesh(Vector3(1.0, 1.1, 0.1), Color(0.1, 0.14, 0.12))
		win.position = Vector3(-1.8 + k * 1.8, 0.8, -3.52)
		stern.add_child(win)
		var frame := Build.box_mesh(Vector3(1.2, 1.3, 0.06), BRASS.darkened(0.5))
		frame.position = win.position + Vector3(0, 0, -0.02)
		stern.add_child(frame)
	var gallery := Build.box_mesh(Vector3(6.4, 0.2, 1.0), OLD_WOOD.lightened(0.05))
	gallery.position = Vector3(0, -0.2, -3.9)
	stern.add_child(gallery)
	var lantern := Build.cylinder_mesh(0.35, 0.9, BRASS.darkened(0.4), 8, 0.2)
	lantern.position = Vector3(0, 3.0, -3.0)
	stern.add_child(lantern)
	# the snapped mainmast and its yard lying across the sand
	var mast := Build.cylinder_mesh(0.45, 14.0, OLD_WOOD.lightened(0.05), 10, 0.35)
	mast.rotation = Vector3(PI / 2, 0.9, 0)
	mast.position = Vector3(6.0, 0.4, -3.0)
	n.add_child(mast)
	n.add_child(Build.static_collider(Vector3(0.9, 0.9, 14.0), Vector3(6.0, 0.4, -3.0)))
	var yard := Build.cylinder_mesh(0.2, 9.0, OLD_WOOD, 8)
	yard.rotation = Vector3(0, 0, PI / 2 - 0.05)
	yard.position = Vector3(9.0, 0.3, 1.0)
	n.add_child(yard)
	var stump := Build.cylinder_mesh(0.5, 2.2, OLD_WOOD, 10)
	stump.position = Vector3(0, 2.0, 2.0)
	bow.add_child(stump)
	# cannons and shot
	for i in 5:
		var gun := cannon()
		gun.position = Vector3(rng.randf_range(-9.0, 9.0), 0.25, rng.randf_range(-14.0, 14.0))
		gun.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		n.add_child(gun)
	for i in 14:
		var shot := Build.sphere_mesh(0.14, Color(0.18, 0.18, 0.18), 8)
		shot.position = Vector3(-5.0 + (i % 4) * 0.3, 0.12 + (i / 4) * 0.22, 3.0 + (i % 3) * 0.3)
		n.add_child(shot)
	for i in 6:
		var barrel := Props.barrel(Color(0.42, 0.32, 0.2))
		barrel.position = Vector3(rng.randf_range(-8.0, 8.0), 0.35, rng.randf_range(-12.0, 12.0))
		barrel.rotation = Vector3(PI / 2, rng.randf() * TAU, 0)
		n.add_child(barrel)
	var anchor := Props.anchor()
	anchor.scale = Vector3.ONE * 1.8
	anchor.position = Vector3(-6.0, 0.3, 16.0)
	anchor.rotation = Vector3(0, 0.3, 1.4)
	n.add_child(anchor)
	for i in 16:
		var k := kelp(rng.randf_range(1.0, 3.0), rng)
		k.position = Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-14, 14))
		n.add_child(k)
	age(n, 0.35)
	return n


## A ship's cannon: barrel with bands and a muzzle swell on a broken carriage.
static func cannon() -> Node3D:
	var n := Node3D.new()
	var barrel := Build.cylinder_mesh(0.2, 2.2, Color(0.2, 0.22, 0.2), 12, 0.15)
	barrel.rotation.x = PI / 2
	barrel.position.y = 0.15
	n.add_child(barrel)
	for z in [-0.9, -0.4, 0.9]:
		var band := Build.torus_mesh(0.17, 0.24, Color(0.18, 0.2, 0.18), 12)
		band.rotation.x = PI / 2
		band.position = Vector3(0, 0.15, z)
		n.add_child(band)
	var knob := Build.sphere_mesh(0.12, Color(0.2, 0.22, 0.2), 8)
	knob.position = Vector3(0, 0.15, -1.2)
	n.add_child(knob)
	var carriage := Build.box_mesh(Vector3(0.6, 0.3, 1.2), OLD_WOOD)
	carriage.position = Vector3(0, -0.05, -0.3)
	carriage.rotation.z = 0.2
	n.add_child(carriage)
	return n


## A carved figurehead: a woman's bust with her hair streaming back.
static func _figurehead() -> Node3D:
	var n := Node3D.new()
	var wood := Color(0.55, 0.45, 0.3)
	var body := Build.capsule_mesh(0.45, 2.0, wood)
	body.position.y = 1.0
	n.add_child(body)
	var head := Build.sphere_mesh(0.35, wood.lightened(0.05), 10)
	head.position = Vector3(0, 2.3, 0.1)
	n.add_child(head)
	var hair := Build.capsule_mesh(0.3, 1.6, Color(0.5, 0.35, 0.15))
	hair.rotation.x = 1.0
	hair.position = Vector3(0, 2.2, -0.6)
	n.add_child(hair)
	for sx in [-1, 1]:
		var arm := Build.capsule_mesh(0.12, 1.0, wood)
		arm.rotation = Vector3(0.4, 0, sx * 0.3)
		arm.position = Vector3(sx * 0.45, 1.5, 0.15)
		n.add_child(arm)
	var paint := Build.box_mesh(Vector3(0.95, 0.25, 0.7), Color(0.55, 0.15, 0.12))
	paint.position.y = 1.4
	n.add_child(paint)
	return n


# --- The newer wreck ----------------------------------------------------------------------

## A modern fishing boat (the same make the crew can buy) on her side on
## the bottom, nets spilling from her, a few years of growth on her.
static func trawler_wreck(seed_val: int = 2021) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var n := Node3D.new()
	n.name = "TrawlerWreck"
	n.add_child(floor_patch(20.0, Color(0.6, 0.56, 0.45), rng, 0.4))
	var boat := Vessels.fishing_boat()
	if boat != null:
		var holder := Node3D.new()
		# her deck sits DECK_Y up in her own frame; lay her down on her port side
		holder.rotation = Vector3(0.05, 0.6, 1.35)
		holder.position = Vector3(0, 1.2, 0)
		boat.position.y = -2.0  # the scenery's DECK_Y
		holder.add_child(boat)
		age(boat, 0.3)
		n.add_child(holder)
		n.add_child(Build.static_collider(Vector3(3.2, 3.0, 9.0), Vector3(0, 1.4, 0)))
	# the net spilled out across the sand, floats still on it
	for i in 26:
		var a := float(i) / 26.0
		var p := Vector3(3.0 + a * 7.0, 0.1 + sin(a * 9.0) * 0.08, -2.0 + sin(a * 4.0) * 3.0)
		var mesh := Build.box_mesh(Vector3(1.4, 0.03, 0.5), Color(0.25, 0.4, 0.3))
		mesh.position = p
		mesh.rotation.y = rng.randf_range(-0.6, 0.6)
		n.add_child(mesh)
		if i % 4 == 0:
			var float_b := Build.sphere_mesh(0.18, Color(0.95, 0.45, 0.1), 8)
			float_b.position = p + Vector3(0, 0.15, 0.2)
			n.add_child(float_b)
	for i in 10:
		var k := kelp(rng.randf_range(0.8, 2.0), rng)
		k.position = Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
		n.add_child(k)
	return n
