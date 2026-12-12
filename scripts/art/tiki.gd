class_name Tiki
## The carvings and buildings of the Ember Isle village: totem posts, the gate
## lintel, thatched huts, drums, outrigger canoes, and the big stone head and
## carved stone posts up at the shrine. Everything faces +z and stands on its
## origin.

const OCHRE := Color(0.62, 0.2, 0.1)
const CHALK := Color(0.9, 0.86, 0.76)
const SOOT := Color(0.08, 0.07, 0.06)
const TEAL := Color(0.12, 0.42, 0.4)

static var _mats := {}


static func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"wood": m = AreaArt.tex_mat("wood", Color(0.55, 0.4, 0.28), 1.2, 0.85)
		"darkwood": m = AreaArt.tex_mat("wood", Color(0.32, 0.22, 0.15), 1.2, 0.85)
		"pole": m = AreaArt.tex_mat("palmbark", Color(0.72, 0.6, 0.45), 1.0, 0.9)
		"thatch": m = AreaArt.tex_mat("thatch", Color(0.95, 0.85, 0.66), 0.7, 0.95)
		"stone": m = AreaArt.rock_material("stone", Color(0.5, 0.48, 0.46))
		"redstone": m = AreaArt.rock_material("stone", Color(0.72, 0.38, 0.28))
		"hide": m = AreaArt.tex_mat("sand", Color(0.92, 0.82, 0.64), 1.0, 0.8)
		"rope": m = AreaArt.tex_mat("thatch", Color(0.8, 0.68, 0.48), 2.0, 0.95)
		_:
			var s := StandardMaterial3D.new()
			s.albedo_color = {"ochre": OCHRE, "chalk": CHALK, "soot": SOOT, "teal": TEAL}.get(key, Color.MAGENTA)
			s.roughness = 0.85
			m = s
	_mats[key] = m
	return m


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: String, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = _mat(mat)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _ball(parent: Node3D, r: float, pos: Vector3, mat: String, squash := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ArtKit.sphere(r, 8)
	mi.material_override = _mat(mat)
	mi.position = pos
	mi.scale = squash
	parent.add_child(mi)
	return mi


# --- Totems ---------------------------------------------------------------------------

## A carved post of `faces` stacked faces, each a different scowl, `scale`
## sizes it (a face is about 1.25 m tall at 1.0).
static func totem(seed_value: int, faces: int, scale: float = 1.0) -> Node3D:
	# the finished posts: one, two or three faces, crested with wings or feathers
	var made := Props.custom_model("tiki_totem_%d_%s" % [clampi(faces, 1, 3), "w" if posmod(seed_value, 2) == 0 else "f"])
	if made != null:
		var holder := Node3D.new()
		made.scale = Vector3.ONE * scale
		holder.add_child(made)
		return holder
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var root := Node3D.new()
	var body := Node3D.new()
	body.scale = Vector3.ONE * scale
	root.add_child(body)
	var fh := 1.25
	var r := 0.36
	# the post itself, swelling a little at each face
	var prof := PackedVector2Array([Vector2(r * 1.05, -0.3)])
	for k in faces:
		var y0 := k * fh
		prof.append(Vector2(r * 0.92, y0 + 0.02))
		prof.append(Vector2(r * 1.06, y0 + 0.3))
		prof.append(Vector2(r * 1.02, y0 + fh * 0.8))
		prof.append(Vector2(r * 0.88, y0 + fh - 0.04))
	var top := faces * fh
	prof.append(Vector2(r * 0.6, top + 0.12))
	prof.append(Vector2(0.0, top + 0.18))
	var post := ArtKit.lathe(prof, _mat("wood" if rng.randf() < 0.6 else "darkwood"), 10)
	body.add_child(post)
	for k in faces:
		_face(body, rng, k * fh, fh, r)
	# a crest on top: spread wings or a fan of feathers
	if rng.randf() < 0.5:
		for s in [-1.0, 1.0]:
			_box(body, Vector3(0.9, 0.22, 0.12), Vector3(s * 0.62, top - 0.1, 0.0), "darkwood", Vector3(0, 0, s * 0.35))
			_box(body, Vector3(0.6, 0.08, 0.13), Vector3(s * 0.7, top - 0.02, 0.0), "ochre", Vector3(0, 0, s * 0.35))
	else:
		for f in 5:
			var a := -0.7 + f * 0.35
			var feather := _box(body, Vector3(0.1, 0.7, 0.05), Vector3(sin(a) * 0.35, top + 0.35 + cos(a) * 0.1, -0.05), "chalk" if f % 2 == 0 else "ochre", Vector3(0, 0, -a))
			feather.position.y += 0.05
	return root


## One carved face on a post, `y0` up it.
static func _face(body: Node3D, rng: RandomNumberGenerator, y0: float, fh: float, r: float) -> void:
	var z := r * 0.92
	var paint: String = ["ochre", "chalk", "teal"][rng.randi() % 3]
	# brow: a heavy ridge, painted
	_box(body, Vector3(0.64, 0.12, 0.16), Vector3(0, y0 + fh * 0.74, z), "darkwood")
	_box(body, Vector3(0.6, 0.04, 0.04), Vector3(0, y0 + fh * 0.8, z + 0.08), paint)
	# eyes: big round staring rings, or slits
	var wide := rng.randf() < 0.6
	for s in [-1.0, 1.0]:
		if wide:
			var ring := ArtKit.lathe(PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.13, 0.05), Vector2(0.09, 0.07), Vector2(0.0, 0.06)]), _mat("chalk"), 10)
			ring.rotation.x = PI / 2
			ring.position = Vector3(s * 0.16, y0 + fh * 0.62, z - 0.02)
			body.add_child(ring)
			_ball(body, 0.05, Vector3(s * 0.16, y0 + fh * 0.62, z + 0.05), "soot")
		else:
			_box(body, Vector3(0.2, 0.05, 0.08), Vector3(s * 0.16, y0 + fh * 0.63, z + 0.02), "soot", Vector3(0, 0, s * 0.18))
	# nose: a long wedge
	var nose := _box(body, Vector3(0.14, 0.36, 0.14), Vector3(0, y0 + fh * 0.47, z + 0.04), "wood", Vector3(-0.25, 0, PI / 4))
	nose.scale = Vector3(1.0, 1.0, 0.6)
	# mouth: a wide grimace with teeth, or a tongue stuck out
	var my := y0 + fh * 0.24
	_box(body, Vector3(0.5, 0.2, 0.1), Vector3(0, my, z + 0.0), "soot")
	if rng.randf() < 0.5:
		for t in 6:
			_box(body, Vector3(0.055, 0.07, 0.04), Vector3(-0.2 + t * 0.08, my + 0.055, z + 0.05), "chalk")
			_box(body, Vector3(0.055, 0.07, 0.04), Vector3(-0.2 + t * 0.08, my - 0.055, z + 0.05), "chalk")
	else:
		_box(body, Vector3(0.18, 0.28, 0.06), Vector3(0, my - 0.14, z + 0.06), "ochre", Vector3(0.3, 0, 0))
	# cheeks: paint bars
	for s in [-1.0, 1.0]:
		_box(body, Vector3(0.05, 0.22, 0.03), Vector3(s * 0.27, y0 + fh * 0.42, z - 0.04), paint, Vector3(0, s * 0.6, 0))
	# ears jutting out the sides
	for s in [-1.0, 1.0]:
		_box(body, Vector3(0.14, 0.34, 0.12), Vector3(s * (r + 0.04), y0 + fh * 0.55, 0.05), "darkwood")


## The carved beam across the village gate, `width` wide.
static func lintel(width: float) -> Node3D:
	var root := Node3D.new()
	var made := Props.custom_model("tiki_lintel")
	if made != null:
		made.scale = Vector3(width / 5.6, 1.0, 1.0)
		root.add_child(made)
		return root
	_box(root, Vector3(width + 0.8, 0.5, 0.42), Vector3(0, 0.25, 0), "darkwood")
	_box(root, Vector3(width + 1.4, 0.18, 0.5), Vector3(0, 0.6, 0), "wood")
	# upturned ends like a canoe's prow
	for s in [-1.0, 1.0]:
		_box(root, Vector3(0.7, 0.16, 0.46), Vector3(s * (width * 0.5 + 0.9), 0.82, 0), "wood", Vector3(0, 0, -s * 0.55))
	# a painted zigzag along the face, and a row of skull-white shells
	var n := int(width / 0.35)
	for k in n:
		var x := -width * 0.5 + (k + 0.5) * width / n
		_box(root, Vector3(0.28, 0.05, 0.03), Vector3(x, 0.25, 0.22), "ochre" if k % 2 == 0 else "chalk", Vector3(0, 0, 0.7 if k % 2 == 0 else -0.7))
	for k in 7:
		var x := -width * 0.42 + k * width * 0.14
		_ball(root, 0.09, Vector3(x, -0.12, 0.12), "chalk", Vector3(1.0, 1.3, 0.7))
	# a mask in the middle
	var mask := Node3D.new()
	mask.position = Vector3(0, -0.6, 0.0)
	root.add_child(mask)
	_box(mask, Vector3(0.9, 1.1, 0.18), Vector3(0, 0.55, 0.12), "wood")
	for s in [-1.0, 1.0]:
		_ball(mask, 0.12, Vector3(s * 0.2, 0.75, 0.22), "chalk", Vector3(1, 1, 0.5))
		_ball(mask, 0.05, Vector3(s * 0.2, 0.75, 0.27), "soot")
	_box(mask, Vector3(0.5, 0.14, 0.06), Vector3(0, 0.3, 0.23), "soot")
	_box(mask, Vector3(0.12, 0.3, 0.1), Vector3(0, 0.52, 0.24), "ochre")
	return root


# --- Huts -----------------------------------------------------------------------------

## A round hut of poles and woven walls under a steep thatched cone; the
## door faces +z. `big` ones stand on a raised floor with a carved ridge
## post on top.
static func hut(seed_value: int, big := false) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var root := Node3D.new()
	var made := Props.custom_model("tiki_hut_big" if big else "tiki_hut_small")
	if made != null:
		root.add_child(made)
		return root
	var r := 2.0 if big else 1.7
	var floor_y := 0.55 if big else 0.15
	var wall_h := 1.9
	# platform: planks on short stilts
	var deck := ArtKit.lathe(PackedVector2Array([Vector2(r + 0.35, floor_y - 0.12), Vector2(r + 0.35, floor_y), Vector2(0.0, floor_y)]), _mat("wood"), 14)
	root.add_child(deck)
	if big:
		for k in 8:
			var a := k * TAU / 8.0
			var leg := ArtKit.tube(PackedVector3Array([Vector3(cos(a) * r, -0.3, sin(a) * r), Vector3(cos(a) * r, floor_y, sin(a) * r)]), PackedFloat32Array([0.1, 0.09]), _mat("pole"), 6)
			root.add_child(leg)
		# steps up to the door
		for s in 2:
			_box(root, Vector3(1.0, 0.1, 0.35), Vector3(0, floor_y - 0.22 - s * 0.18, r + 0.5 + s * 0.32), "wood")
	# the wall: a ring of poles with woven panels between, gap for the door
	var door_half := 0.42
	var poles := 14
	var pole_mm := MultiMesh.new()
	pole_mm.transform_format = MultiMesh.TRANSFORM_3D
	pole_mm.mesh = ArtKit.tube_mesh(PackedVector3Array([Vector3(0, 0, 0), Vector3(0, wall_h + 0.1, 0)]), PackedFloat32Array([0.06, 0.05]), 6)
	var pole_xf: Array[Transform3D] = []
	for k in poles:
		var a := PI / 2 + door_half / r + k * (TAU - 2.0 * door_half / r) / (poles - 1)
		pole_xf.append(Transform3D(Basis(), Vector3(cos(a) * r, floor_y, sin(a) * r)))
	pole_mm.instance_count = pole_xf.size()
	for i in pole_xf.size():
		pole_mm.set_instance_transform(i, pole_xf[i])
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = pole_mm
	pmi.material_override = _mat("pole")
	root.add_child(pmi)
	# woven panels: a lathed band with the doorway cut from it by building
	# it as wedge segments
	var weave := _mat("thatch")
	var segs := 20
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a0 := PI / 2 + door_half / r
	var a1 := PI / 2 + TAU - door_half / r
	for k in segs:
		var aa := lerpf(a0, a1, float(k) / segs)
		var ab := lerpf(a0, a1, float(k + 1) / segs)
		var rr := r - 0.03
		var p := [Vector3(cos(aa) * rr, floor_y, sin(aa) * rr), Vector3(cos(ab) * rr, floor_y, sin(ab) * rr),
			Vector3(cos(aa) * rr, floor_y + wall_h, sin(aa) * rr), Vector3(cos(ab) * rr, floor_y + wall_h, sin(ab) * rr)]
		var na := Vector3(cos(aa), 0, sin(aa))
		var nb := Vector3(cos(ab), 0, sin(ab))
		var uv := [Vector2(aa * r, 0), Vector2(ab * r, 0), Vector2(aa * r, wall_h), Vector2(ab * r, wall_h)]
		var nn := [na, nb, na, nb]
		for j in [0, 1, 2, 1, 3, 2]:
			st.set_normal(nn[j])
			st.set_uv(uv[j])
			st.add_vertex(p[j])
		# and the inside face
		for j in [0, 2, 1, 1, 2, 3]:
			st.set_normal(-(nn[j] as Vector3))
			st.set_uv(uv[j])
			st.add_vertex(p[j])
	st.generate_tangents()
	var wall := MeshInstance3D.new()
	wall.mesh = st.commit()
	wall.material_override = weave
	root.add_child(wall)
	# a dark doorway and a lintel over it
	_box(root, Vector3(door_half * 2.0 + 0.3, 0.16, 0.16), Vector3(0, floor_y + wall_h - 0.2, r), "darkwood")
	# the roof: a steep cone of thatch with a ragged hanging fringe
	var roof_h := 2.6 if big else 2.1
	var eave := r + 0.7
	var base_y := floor_y + wall_h - 0.15
	var roof := ArtKit.lathe(PackedVector2Array([Vector2(eave, base_y - 0.25), Vector2(eave - 0.05, base_y), Vector2(eave * 0.55, base_y + roof_h * 0.45), Vector2(0.18, base_y + roof_h), Vector2(0.0, base_y + roof_h + 0.05)]), _mat("thatch"), 18)
	root.add_child(roof)
	var under := ArtKit.lathe(PackedVector2Array([Vector2(0.0, base_y + roof_h - 0.2), Vector2(eave * 0.55, base_y + roof_h * 0.45 - 0.15), Vector2(eave - 0.08, base_y - 0.2)]), _mat("darkwood"), 18)
	root.add_child(under)
	# the fringe: tufts hanging off the eave
	var fringe := ArtKit.tuft_mesh(seed_value, 0.5, Color(0.7, 0.58, 0.36), 10)
	var fm := MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.mesh = fringe
	fm.instance_count = 22
	for k in 22:
		var a := k * TAU / 22.0 + rng.randf_range(-0.08, 0.08)
		var b := Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, rng.randf() * TAU)
		fm.set_instance_transform(k, Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), Vector3(cos(a) * eave * 0.97, base_y - 0.15, sin(a) * eave * 0.97)))
	var fmi := MultiMeshInstance3D.new()
	fmi.multimesh = fm
	fmi.material_override = ArtKit.leaf_material()
	root.add_child(fmi)
	# a binding round the peak and something on top
	var peak := base_y + roof_h
	root.add_child(_ring(0.22, peak - 0.35, 0.05))
	if big:
		var finial := totem(seed_value + 1, 1, 0.45)
		finial.position.y = peak - 0.3
		root.add_child(finial)
	else:
		_ball(root, 0.12, Vector3(0, peak + 0.05, 0), "chalk", Vector3(1, 1.4, 1))
	# a woven mat and a pot outside the door
	_box(root, Vector3(1.2, 0.02, 0.8), Vector3(rng.randf_range(-0.6, 0.6), 0.02, r + 1.4), "thatch", Vector3(0, rng.randf_range(-0.4, 0.4), 0))
	var pot := ArtKit.lathe(PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.26, 0.15), Vector2(0.28, 0.3), Vector2(0.16, 0.48), Vector2(0.19, 0.55), Vector2(0.15, 0.56), Vector2(0.0, 0.5)]), _mat("redstone"), 12)
	pot.position = Vector3(r * 0.7 + 0.2, 0.0, r + 0.6)
	root.add_child(pot)
	return root


static func _ring(r: float, y: float, thick: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	t.rings = 12
	t.ring_segments = 6
	mi.mesh = t
	mi.material_override = _mat("rope")
	mi.position.y = y
	return mi


## A hide drum on a carved wooden body, `r` across the head, `h` tall.
static func drum(r: float, h: float) -> Node3D:
	var root := Node3D.new()
	var made := Props.custom_model("tiki_drum")
	if made != null:
		made.scale = Vector3(r / 0.4, h / 0.85, r / 0.4)
		root.add_child(made)
		return root
	var body := ArtKit.lathe(PackedVector2Array([Vector2(r * 0.75, 0.0), Vector2(r * 0.6, h * 0.2), Vector2(r * 0.55, h * 0.35), Vector2(r * 0.95, h * 0.7), Vector2(r, h * 0.97), Vector2(0.0, h * 0.97)]), _mat("darkwood"), 14)
	root.add_child(body)
	var head := ArtKit.lathe(PackedVector2Array([Vector2(r * 1.04, h * 0.92), Vector2(r * 1.03, h), Vector2(0.0, h + 0.01)]), _mat("hide"), 16)
	root.add_child(head)
	# lacing from the head down to a band at the waist
	for k in 10:
		var a := k * TAU / 10.0
		var a2 := a + PI / 10.0
		var lace := ArtKit.tube(PackedVector3Array([Vector3(cos(a) * r * 1.03, h * 0.94, sin(a) * r * 1.03), Vector3(cos(a2) * r * 0.62, h * 0.4, sin(a2) * r * 0.62)]), PackedFloat32Array([0.012, 0.012]), _mat("rope"), 4)
		root.add_child(lace)
	var band := _ring(r * 0.6, h * 0.4, 0.025)
	root.add_child(band)
	var paint := _ring(r * 0.97, h * 0.75, 0.02)
	paint.material_override = _mat("ochre")
	root.add_child(paint)
	return root


## An outrigger canoe, bow +x, pulled up on the sand.
static func canoe(seed_value: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var root := Node3D.new()
	var length := rng.randf_range(5.0, 6.4)
	var made := Props.custom_model("tiki_canoe")
	if made != null:
		# the model's outrigger is on +z; mirror it for the other side
		made.scale = Vector3(length / 5.7, 1.0, 1.0 if rng.randf() < 0.5 else -1.0)
		root.add_child(made)
		return root
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	var n := 9
	for k in n:
		var t := float(k) / (n - 1)
		var x := (t - 0.5) * length
		# ends sweep up
		var y := 0.32 + pow(absf(t - 0.5) * 2.0, 3.0) * 0.35
		pts.append(Vector3(x, y, 0))
		radii.append(0.05 + 0.32 * sin(t * PI))
	var hull := ArtKit.tube(pts, radii, _mat("darkwood"), 10)
	hull.scale = Vector3(1.0, 0.85, 0.95)
	root.add_child(hull)
	# the hollow: a dark inside face just under the gunwale
	var inside := _box(root, Vector3(length * 0.78, 0.02, 0.42), Vector3(0, 0.56, 0), "soot")
	inside.scale = Vector3(1, 1, 1)
	# painted bands at each end
	for s in [-1.0, 1.0]:
		var band := ArtKit.tube(PackedVector3Array([Vector3(s * length * 0.36, 0.38, 0), Vector3(s * length * 0.39, 0.42, 0)]), PackedFloat32Array([0.18, 0.15]), _mat("ochre"), 10)
		band.scale = Vector3(1.0, 0.86, 0.97)
		root.add_child(band)
	# outrigger: two booms out to a slim float
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	for bx in [-0.9, 0.9]:
		var boom := ArtKit.tube(PackedVector3Array([Vector3(bx, 0.62, 0.0), Vector3(bx, 0.6, side * 1.4), Vector3(bx, 0.3, side * 1.9)]), PackedFloat32Array([0.045, 0.045, 0.04]), _mat("pole"), 6)
		root.add_child(boom)
	var float_pts := PackedVector3Array([Vector3(-2.0, 0.24, side * 1.95), Vector3(-1.0, 0.2, side * 1.95), Vector3(1.0, 0.2, side * 1.95), Vector3(2.0, 0.26, side * 1.95)])
	root.add_child(ArtKit.tube(float_pts, PackedFloat32Array([0.04, 0.12, 0.12, 0.04]), _mat("wood"), 8))
	# a paddle laid across
	var paddle := Node3D.new()
	paddle.position = Vector3(rng.randf_range(-1.0, 1.0), 0.62, 0)
	paddle.rotation.y = PI / 2 + rng.randf_range(-0.4, 0.4)
	root.add_child(paddle)
	paddle.add_child(ArtKit.tube(PackedVector3Array([Vector3(-0.9, 0, 0), Vector3(0.4, 0, 0)]), PackedFloat32Array([0.025, 0.025]), _mat("wood"), 5))
	var blade := _box(paddle, Vector3(0.5, 0.02, 0.2), Vector3(0.6, 0, 0), "wood")
	blade.scale = Vector3(1, 1, 1)
	return root


# --- Stone ----------------------------------------------------------------------------

## The great stone head at the shrine: a long-faced bust, about five metres,
## with a red stone topknot.
static func stone_head() -> Node3D:
	var root := Node3D.new()
	var made := Props.custom_model("tiki_stone_head")
	if made != null:
		root.add_child(made)
		return root
	var stone := _mat("stone")
	# torso: a tapering square block, half sunk in the ground
	var torso := ArtKit.lathe(PackedVector2Array([Vector2(1.45, -0.4), Vector2(1.5, 0.6), Vector2(1.25, 1.6), Vector2(0.95, 2.0), Vector2(0.0, 2.05)]), stone, 4)
	torso.rotation.y = PI / 4
	torso.scale = Vector3(1.0, 1.0, 0.7)
	root.add_child(torso)
	# neck and the long head
	var head := ArtKit.lathe(PackedVector2Array([Vector2(0.95, 1.9), Vector2(1.0, 2.6), Vector2(1.08, 3.6), Vector2(1.02, 4.4), Vector2(0.9, 4.75), Vector2(0.0, 4.85)]), stone, 4)
	head.rotation.y = PI / 4
	head.scale = Vector3(0.92, 1.0, 0.78)
	root.add_child(head)
	var face := Node3D.new()
	face.position.z = 0.56
	root.add_child(face)
	# deep brow, long nose, pursed lips, jutting chin
	var brow := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 0.32, 0.4)
	brow.mesh = bm
	brow.material_override = stone
	brow.position = Vector3(0, 3.95, 0.05)
	face.add_child(brow)
	for s in [-1.0, 1.0]:
		var socket := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.42, 0.22, 0.1)
		socket.mesh = sm
		socket.material_override = AreaArt.rock_material("stone", Color(0.22, 0.21, 0.2))
		socket.position = Vector3(s * 0.34, 3.7, 0.02)
		face.add_child(socket)
	var nose := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.5, 1.25, 0.45)
	nose.mesh = prism
	nose.material_override = stone
	nose.position = Vector3(0, 3.18, 0.2)
	nose.rotation.x = -0.12
	face.add_child(nose)
	for s in [-1.0, 1.0]:
		var nostril := MeshInstance3D.new()
		nostril.mesh = ArtKit.sphere(0.16, 8)
		nostril.material_override = stone
		nostril.position = Vector3(s * 0.2, 2.62, 0.24)
		face.add_child(nostril)
	for k in 2:
		var lip := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.78, 0.14, 0.3)
		lip.mesh = lm
		lip.material_override = stone
		lip.position = Vector3(0, 2.32 - k * 0.17, 0.12 - k * 0.04)
		face.add_child(lip)
	var chin := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.9, 0.35, 0.32)
	chin.mesh = cm
	chin.material_override = stone
	chin.position = Vector3(0, 1.95, 0.08)
	face.add_child(chin)
	# long ears down the sides
	for s in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.22, 1.5, 0.42)
		ear.mesh = em
		ear.material_override = stone
		ear.position = Vector3(s * 0.84, 3.4, -0.1)
		root.add_child(ear)
	# arms carved flat against the belly, long fingers meeting
	for s in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.24, 1.4, 0.16)
		arm.mesh = am
		arm.material_override = stone
		arm.position = Vector3(s * 0.95, 0.9, 0.82)
		arm.rotation = Vector3(0, 0, s * 0.12)
		root.add_child(arm)
		var hand := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.8, 0.14, 0.1)
		hand.mesh = hm
		hand.material_override = stone
		hand.position = Vector3(s * 0.55, 0.32, 0.92)
		root.add_child(hand)
	# the topknot of red scoria, and moss and lichen crusting it
	var knot := ArtKit.lathe(PackedVector2Array([Vector2(0.7, 4.75), Vector2(0.78, 5.0), Vector2(0.74, 5.35), Vector2(0.4, 5.48), Vector2(0.0, 5.5)]), _mat("redstone"), 12)
	knot.scale = Vector3(1.0, 1.0, 0.85)
	root.add_child(knot)
	# a necklace of flowers and offerings at the foot
	for k in 9:
		var a := -0.9 + k * 0.22
		var bloom := MeshInstance3D.new()
		bloom.mesh = ArtKit.sphere(0.11, 6)
		bloom.material_override = _mat("ochre" if k % 3 else "chalk")
		bloom.position = Vector3(sin(a) * 1.3, 1.75 - cos(a) * 0.25, 0.85 + cos(a) * 0.05)
		root.add_child(bloom)
	for s in [-1.0, 1.0]:
		var bowl := ArtKit.lathe(PackedVector2Array([Vector2(0.1, 0), Vector2(0.3, 0.12), Vector2(0.32, 0.18), Vector2(0.0, 0.14)]), _mat("redstone"), 10)
		bowl.position = Vector3(s * 0.7, 0.0, 1.6)
		root.add_child(bowl)
	return root


## A carved stone post round the shrine terrace, glyph bands up it.
static func stone_post(seed_value: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var root := Node3D.new()
	var h := rng.randf_range(2.1, 2.7)
	var made := Props.custom_model("tiki_stone_post")
	if made != null:
		made.scale = Vector3(1.0, h / 2.4, 1.0)
		root.add_child(made)
		if rng.randf() < 0.5:
			var fire := ArtKit.flame(0.35, false)
			fire.position.y = h + 0.2
			root.add_child(fire)
		return root
	var stone := _mat("stone")
	var post := ArtKit.lathe(PackedVector2Array([Vector2(0.42, -0.2), Vector2(0.4, h * 0.3), Vector2(0.36, h * 0.92), Vector2(0.28, h), Vector2(0.0, h + 0.05)]), stone, 6)
	root.add_child(post)
	# bands of glyphs: little blocks set proud of the surface
	for band in 3:
		var y := h * (0.25 + band * 0.25)
		for k in 6:
			var a := k * TAU / 6.0 + PI / 6.0
			var g := MeshInstance3D.new()
			var gm := BoxMesh.new()
			var kind := rng.randi() % 3
			gm.size = [Vector3(0.16, 0.16, 0.05), Vector3(0.08, 0.22, 0.05), Vector3(0.2, 0.06, 0.05)][kind]
			g.mesh = gm
			g.material_override = stone
			g.position = Vector3(cos(a) * 0.36, y, sin(a) * 0.36)
			g.rotation.y = -a + PI / 2
			root.add_child(g)
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.34
		t.outer_radius = 0.44
		t.rings = 6
		t.ring_segments = 4
		ring.mesh = t
		ring.material_override = stone
		ring.position.y = y + h * 0.11
		root.add_child(ring)
	# a cap stone, and sometimes a skull-white shell offering on it
	var cap := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.7, 0.18, 0.7)
	cap.mesh = cm
	cap.material_override = stone
	cap.position.y = h + 0.05
	cap.rotation.y = rng.randf() * PI
	root.add_child(cap)
	if rng.randf() < 0.5:
		var f := ArtKit.flame(0.35, false)
		f.position.y = h + 0.2
		root.add_child(f)
	return root
