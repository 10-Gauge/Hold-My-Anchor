class_name AreaArt
## Scenery for the islands and the dive spots: the ground and seabed built off
## SeaAreas' heights, then each place's own dressing (IslandArt, WreckArt,
## SeafloorArt). Shared bits live here: the terrain mesh and its collision,
## boulders, and scattering things over the ground.

## The patch of ground built at each spot: the box it covers and the cell size (m).
const TERRAIN := {
	7: [Rect2(-60.0, -110.0, 330.0, 310.0), 1.6],
	8: [Rect2(-50.0, -190.0, 480.0, 470.0), 2.0],
	9: [Rect2(-50.0, -120.0, 320.0, 300.0), 1.5],
	10: [Rect2(-120.0, -80.0, 250.0, 230.0), 1.4],
	11: [Rect2(-230.0, -50.0, 460.0, 210.0), 1.1],
	12: [Rect2(-170.0, -60.0, 340.0, 260.0), 1.25],
}
## how far out the skirt takes to reach its floor, and where that floor is
## (just under Scenery.OPEN_BED_Y, which the open seabed covers from there on)
const SKIRT_EASE := 300.0
const SKIRT_FLOOR := -6.3
## the one spot whose skirt drops away into the deep instead (Blackwater Trench)
const DEEP_SKIRT := 11
## collision is cut into squares this many cells across
const CHUNK := 32

## built once a session: [mesh, collision chunks]
static var _cache := {}


static func build(id: int, root: Node3D) -> void:
	var ground := Node3D.new()
	ground.name = "Ground"
	root.add_child(ground)
	_terrain(id, ground)
	dress(id, root)
	_quiet_lamps(root)


## Everything that stands on a spot's ground (not the ground itself).
static func dress(id: int, root: Node3D) -> void:
	match id:
		7: IslandArt.palm_key(root)
		8: IslandArt.ember_isle(root)
		9: IslandArt.fort_gannet(root)
		10: WreckArt.calloway(root)
		11: SeafloorArt.trench(root)
		12: SeafloorArt.reef(root)


## An island as seen from out at sea: its ground with nothing to stand on,
## and later (see far_dress) what grows and stands on it.
static func far_view(id: int) -> Node3D:
	var far := Node3D.new()
	if not _cache.has(id):
		_cache[id] = _make_terrain(id)
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = (_cache[id] as Array)[0]
	mi.material_override = ground_material(id)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.add_child(mi)
	return far


## Puts an island's trees, huts and walls on its far view, without anything
## solid or any lamps: it's only for looking at from the boat.
static func far_dress(id: int, far: Node3D) -> void:
	var dressing := Node3D.new()
	dressing.name = "Dressing"
	dress(id, dressing)
	for n in dressing.find_children("*", "CollisionObject3D", true, false):
		n.queue_free()
	for n in dressing.find_children("*", "Light3D", true, false):
		n.queue_free()
	for g in dressing.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# the little things drop out first
		if gi.get_aabb().size.length() < 3.0:
			gi.visibility_range_end = 260.0
	far.add_child(dressing)


static func _quiet_lamps(root: Node3D) -> void:
	# torches, braziers and lamps by the dozen: none of them casts shadows, and
	# they fade out at a distance
	for lamp in root.find_children("*", "Light3D", true, false):
		var l := lamp as Light3D
		l.set_meta("no_shadow", true)
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 70.0
		l.distance_fade_length = 20.0
		l.light_volumetric_fog_energy = 0.0


# --- The ground -----------------------------------------------------------------------

static func _terrain(id: int, parent: Node3D) -> void:
	if not _cache.has(id):
		_cache[id] = _make_terrain(id)
	var built: Array = _cache[id]
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = built[0]
	mi.material_override = ground_material(id)
	mi.extra_cull_margin = 4.0
	parent.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "SolidGround"
	for faces: PackedVector3Array in built[1]:
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		cs.shape = shape
		body.add_child(cs)
	parent.add_child(body)


static func _make_terrain(id: int) -> Array:
	var spec: Array = TERRAIN[id]
	var box: Rect2 = spec[0]
	var cell: float = spec[1]
	var nx := int(ceil(box.size.x / cell)) + 1
	var nz := int(ceil(box.size.y / cell)) + 1
	var hs := PackedFloat32Array()
	hs.resize(nx * nz)
	for j in nz:
		var z := box.position.y + j * cell
		for i in nx:
			hs[j * nx + i] = SeaAreas.height(id, box.position.x + i * cell, z)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var cols := PackedColorArray()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	cols.resize(nx * nz)
	tans.resize(nx * nz * 4)
	for j in nz:
		for i in nx:
			var k := j * nx + i
			var x := box.position.x + i * cell
			var z := box.position.y + j * cell
			verts[k] = Vector3(x, hs[k], z)
			var hl := hs[j * nx + maxi(i - 1, 0)]
			var hr := hs[j * nx + mini(i + 1, nx - 1)]
			var hd := hs[maxi(j - 1, 0) * nx + i]
			var hu := hs[mini(j + 1, nz - 1) * nx + i]
			var nrm := Vector3(hl - hr, 2.0 * cell, hd - hu).normalized()
			norms[k] = nrm
			var t := Vector3(1, 0, 0) - nrm * nrm.x
			t = t.normalized()
			tans[k * 4] = t.x
			tans[k * 4 + 1] = t.y
			tans[k * 4 + 2] = t.z
			tans[k * 4 + 3] = 1.0
			cols[k] = paint(id, x, z, hs[k])
	var idx := PackedInt32Array()
	idx.resize((nx - 1) * (nz - 1) * 6)
	var q := 0
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			# split each square along whichever diagonal follows the ground better
			if absf(hs[a] - hs[d]) < absf(hs[b] - hs[c]):
				idx[q] = a; idx[q + 1] = b; idx[q + 2] = d
				idx[q + 3] = a; idx[q + 4] = d; idx[q + 5] = c
			else:
				idx[q] = a; idx[q + 1] = b; idx[q + 2] = c
				idx[q + 3] = b; idx[q + 4] = d; idx[q + 5] = c
			q += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_add_skirt(mesh, box, cell, nx, nz, hs, id)
	# collision: a coarser copy (every other point), in chunks
	var chunks: Array = []
	var step := 2
	var cx := (nx - 1) / step
	var cz := (nz - 1) / step
	for cj in range(0, cz, CHUNK):
		for ci in range(0, cx, CHUNK):
			var faces := PackedVector3Array()
			for j in range(cj, mini(cj + CHUNK, cz)):
				for i in range(ci, mini(ci + CHUNK, cx)):
					var a := verts[(j * step) * nx + i * step]
					var b := verts[(j * step) * nx + (i + 1) * step]
					var c := verts[((j + 1) * step) * nx + i * step]
					var d := verts[((j + 1) * step) * nx + (i + 1) * step]
					faces.append_array([a, b, d, a, d, c])
			chunks.append(faces)
	return [mesh, chunks]


## The seabed past the edge of the built patch: a coarse apron that carries
## the floor on down into the deep, so the water doesn't show a hard edge
## where the ground stops.
static func _add_skirt(mesh: ArrayMesh, box: Rect2, cell: float, nx: int, nz: int, hs: PackedFloat32Array, id: int = -1) -> void:
	var border: Array = []  # [x, z, y] round the edge, same points as the patch
	for i in nx:
		border.append([box.position.x + i * cell, box.position.y, hs[i]])
	for j in range(1, nz):
		border.append([box.position.x + (nx - 1) * cell, box.position.y + j * cell, hs[j * nx + nx - 1]])
	for i in range(nx - 2, -1, -1):
		border.append([box.position.x + i * cell, box.position.y + (nz - 1) * cell, hs[(nz - 1) * nx + i]])
	for j in range(nz - 2, 0, -1):
		border.append([box.position.x, box.position.y + j * cell, hs[j * nx]])
	var c := box.get_center()
	var rows := 6
	var reach := [0.0, 20.0, 55.0, 120.0, 260.0, 600.0, 1400.0]
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var n := border.size()
	for r in rows + 1:
		for b: Array in border:
			var p := Vector2(float(b[0]), float(b[1]))
			var out := (p - c).normalized()
			var q := p + out * float(reach[r])
			# the trench carries on down into the deep; everywhere else the
			# floor eases out to meet the open seabed between the spots
			var floor_y := -60.0 if id == DEEP_SKIRT and float(b[2]) < -7.0 else SKIRT_FLOOR
			var y := lerpf(float(b[2]), floor_y, smoothstep(0.0, SKIRT_EASE, float(reach[r])))
			# past that the open seabed takes over: tuck the rest well under it
			# so the two never fight over the same depth
			if floor_y == SKIRT_FLOOR and float(reach[r]) > SKIRT_EASE:
				y = -40.0
			verts.append(Vector3(q.x, y, q.y))
			cols.append(Color(0, 0, 0, 1))
	var idx := PackedInt32Array()
	for r in rows:
		for i in n:
			var a := r * n + i
			var b := r * n + (i + 1) % n
			idx.append_array([a, b, a + n, b, b + n, a + n])
	# keep it facing up
	var e1 := verts[idx[1]] - verts[idx[0]]
	var e2 := verts[idx[2]] - verts[idx[0]]
	if e1.cross(e2).y > 0.0:
		for t in idx.size() / 3:
			var k := idx[t * 3 + 1]
			idx[t * 3 + 1] = idx[t * 3 + 2]
			idx[t * 3 + 2] = k
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	norms.fill(Vector3.UP)
	var tans := PackedFloat32Array()
	for v in verts.size():
		tans.append_array([1.0, 0.0, 0.0, 1.0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## Vertex paint for the ground: red = path or clearing, green = grass may grow.
static func paint(id: int, x: float, z: float, h: float) -> Color:
	var path := 0.0
	var grass := 1.0
	match id:
		7:
			# only round the spring does anything green grow
			var r := Vector2(x, z).distance_to(SeaAreas.OASIS)
			grass = smoothstep(34.0, 18.0, r + SeaAreas._n(76, x, z, 0.08) * 6.0)
		8:
			var v := Vector2(x, z).distance_to(SeaAreas.VILLAGE)
			path = smoothstep(19.0, 12.0, v + SeaAreas._n(88, x, z, 0.12) * 3.0) * 0.85
			var s := SeaAreas.stair_at(Vector2(x, z))
			path = maxf(path, smoothstep(3.6, 2.2, s.y) * 0.9)
			path = maxf(path, smoothstep(10.0, 6.0, Vector2(x, z).distance_to(SeaAreas.SHRINE)) * 0.9)
			# nothing grows up on the cone
			grass = smoothstep(34.0, 24.0, h)
		9:
			var g := Vector2(x, z).distance_to(SeaAreas.STORE_POS)
			path = smoothstep(13.0, 9.5, g)
			# the track up from the cove to the fort
			var road := _road_dist(Vector2(x, z))
			path = maxf(path, smoothstep(3.2, 2.2, road))
	return Color(path, grass, 0.0, 1.0)


## How far a point is from the fort's track (from the cove up to the bunker).
static func _road_dist(p: Vector2) -> float:
	var pts := [SeaAreas.STORE_POS + Vector2(4.0, 6.0), Vector2(74.0, 26.0), Vector2(96.0, 30.0), SeaAreas.BUNKER_POS - Vector2(10.0, 0.0)]
	var best := INF
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


static func ground_material(id: int) -> ShaderMaterial:
	var m := Build.shader_mat("res://shaders/terrain.gdshader")
	m.set_shader_parameter("sea_y", SeaAreas.SEA_Y)
	var sand := "beach"
	var bed := "sand"
	var rock := "cliff"
	var grass := "grass"
	var path := "mud"
	var sand_tint := Color(1.08, 1.02, 0.92)
	var bed_tint := Color(1.0, 1.0, 1.0)
	var rock_tint := Color(1.0, 0.97, 0.92)
	var grass_tint := Color(0.95, 1.05, 0.8)
	match id:
		7:
			bed = "coralsand"
			sand_tint = Color(1.2, 1.12, 0.96)
			bed_tint = Color(1.15, 1.1, 1.0)
			m.set_shader_parameter("beach_top", 3.0)
		8:
			sand = "stone"
			sand_tint = Color(0.62, 0.6, 0.6)
			rock = "stone"
			rock_tint = Color(0.75, 0.7, 0.68)
			grass_tint = Color(0.75, 1.0, 0.6)
			bed_tint = Color(0.55, 0.53, 0.52)
			m.set_shader_parameter("beach_top", 3.4)
			m.set_shader_parameter("ash_from", 40.0)
			m.set_shader_parameter("ash_tint", Color(0.22, 0.2, 0.19))
			m.set_shader_parameter("grass_flat", 0.74)
			m.set_shader_parameter("rock_flat", 0.55)
			m.set_shader_parameter("path_tint", Color(0.75, 0.62, 0.5))
		9:
			path = "concrete"
			m.set_shader_parameter("beach_top", 2.9)
			m.set_shader_parameter("grass_flat", 0.8)
			m.set_shader_parameter("rock_flat", 0.62)
			m.set_shader_parameter("path_tint", Color(0.85, 0.83, 0.8))
			m.set_shader_parameter("path_scale", 0.12)
		10:
			bed_tint = Color(0.95, 0.92, 0.85)
			m.set_shader_parameter("grass_amount", 0.0)
		11:
			rock = "cliff"
			rock_tint = Color(0.55, 0.57, 0.6)
			bed = "mud"
			bed_tint = Color(0.62, 0.6, 0.55)
			m.set_shader_parameter("grass_amount", 0.0)
			m.set_shader_parameter("rock_flat", 0.8)
			m.set_shader_parameter("caustic_depth", 22.0)
		12:
			bed = "coralsand"
			bed_tint = Color(1.2, 1.15, 1.05)
			rock = "stone"
			rock_tint = Color(1.0, 0.92, 0.85)
			m.set_shader_parameter("grass_amount", 0.0)
	m.set_shader_parameter("sand_tex", Build.texture(sand, "albedo"))
	m.set_shader_parameter("sand_nrm", Build.texture(sand, "normal"))
	m.set_shader_parameter("grass_tex", Build.texture(grass, "albedo"))
	m.set_shader_parameter("grass_nrm", Build.texture(grass, "normal"))
	m.set_shader_parameter("rock_tex", Build.texture(rock, "albedo"))
	m.set_shader_parameter("bed_tex", Build.texture(bed, "albedo"))
	m.set_shader_parameter("bed_nrm", Build.texture(bed, "normal"))
	m.set_shader_parameter("path_tex", Build.texture(path, "albedo"))
	m.set_shader_parameter("sand_tint", Vector3(sand_tint.r, sand_tint.g, sand_tint.b))
	m.set_shader_parameter("bed_tint", Vector3(bed_tint.r, bed_tint.g, bed_tint.b))
	m.set_shader_parameter("rock_tint", Vector3(rock_tint.r, rock_tint.g, rock_tint.b))
	m.set_shader_parameter("grass_tint", Vector3(grass_tint.r, grass_tint.g, grass_tint.b))
	return m


## Ground height under a point (in the spot's space) at spot `id`.
static func ground(id: int, x: float, z: float) -> float:
	return SeaAreas.height(id, x, z)


# --- Shared pieces --------------------------------------------------------------------

static var _rock_meshes := {}

## A lumpy boulder: an icosphere pushed about by noise, squashed to `shape`.
## Same seed, same rock (and the mesh is shared).
static func rock_mesh(seed_value: int, detail: int = 2) -> ArrayMesh:
	var key := seed_value * 10 + detail
	if _rock_meshes.has(key):
		return _rock_meshes[key]
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.4
	noise.fractal_octaves = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sphere := _icosphere(detail)
	var verts: Array = sphere[0]
	var tris: Array = sphere[1]
	var moved: Array[Vector3] = []
	for v: Vector3 in verts:
		var d := 1.0 + noise.get_noise_3dv(v) * 0.35
		# flatten facets a little so it reads as stone, not a potato
		d = lerpf(d, snappedf(d, 0.12), 0.45)
		moved.append(v * d)
	for t: Array in tris:
		var a: Vector3 = moved[int(t[0])]
		var b: Vector3 = moved[int(t[1])]
		var c: Vector3 = moved[int(t[2])]
		var n := (b - a).cross(c - a).normalized()
		for p in [a, c, b]:
			st.set_normal(n)
			st.set_uv(Vector2(p.x + p.z, p.y))
			st.add_vertex(p)
	st.generate_tangents()
	var mesh := st.commit()
	_rock_meshes[key] = mesh
	return mesh


static func _icosphere(subdiv: int) -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in verts.size():
		verts[i] = (verts[i] as Vector3).normalized()
	var tris: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for s in subdiv:
		var mids := {}
		var next: Array = []
		for tri: Array in tris:
			var m: Array = []
			for e in 3:
				var a := int(tri[e])
				var b := int(tri[(e + 1) % 3])
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mids.has(key):
					mids[key] = verts.size()
					verts.append(((verts[a] as Vector3) + (verts[b] as Vector3)).normalized())
				m.append(mids[key])
			next.append([tri[0], m[0], m[2]])
			next.append([tri[1], m[1], m[0]])
			next.append([tri[2], m[2], m[1]])
			next.append([m[0], m[1], m[2]])
		tris = next
	return [verts, tris]


static var _rock_mats := {}

## Stone for boulders: textured by world position so they tile like the cliffs.
static func rock_material(tex: String, tint: Color) -> Material:
	var key := "%s|%s" % [tex, tint.to_html()]
	if _rock_mats.has(key):
		return _rock_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = Build.texture(tex, "albedo")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = Build.texture(tex, "normal")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	m.roughness = 0.92
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_rock_mats[key] = m
	return m


## A boulder sat on the ground at `at` (sunk in a bit), sized `size`.
static func boulder(parent: Node3D, at: Vector3, size: Vector3, seed_value: int, mat: Material, solid: StaticBody3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = rock_mesh(seed_value % 37, 2)
	mi.material_override = mat
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	mi.basis = Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled(size * 0.5)
	mi.position = at
	parent.add_child(mi)
	if solid != null:
		var cs := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		hull.points = mi.mesh.get_faces()
		cs.shape = hull
		cs.transform = mi.transform
		solid.add_child(cs)
	return mi


## A static body for a group's collision shapes, named so the scenery switches
## it off while she's sailing past.
static func solid_body(parent: Node3D, body_name: String = "SolidProps") -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = body_name
	parent.add_child(b)
	return b


static func add_box(body: StaticBody3D, size: Vector3, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	body.add_child(cs)


## A box mesh with a material and a transform, added to `parent`. Also solid
## if a body's given (the box in the same place).
static func block(parent: Node3D, size: Vector3, xf: Transform3D, mat: Material, body: StaticBody3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.transform = xf
	parent.add_child(mi)
	if body != null:
		add_box(body, size, xf)  # the body sits in the same space as `parent`
	return mi


## A textured surface material (wood, concrete, rust...) tiled `scale` times a metre.
static func tex_mat(tex: String, tint: Color = Color.WHITE, scale: float = 0.5, roughness: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = Build.texture(tex, "albedo")
	m.albedo_color = tint
	var nrm := Build.texture(tex, "normal")
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = roughness
	m.metallic = metallic
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## Scatters copies of a mesh over the ground of spot `id` with a MultiMesh:
## `accept` gets (x, z, ground y) and says yes or no.
static func scatter(parent: Node3D, id: int, mesh: Mesh, mat: Material, count: int, area: Rect2, size: Vector2, seed_value: int, accept: Callable, sink: float = 0.0, tilt: float = 0.15) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var xfs: Array[Transform3D] = []
	var tries := 0
	while xfs.size() < count and tries < count * 12:
		tries += 1
		var x := rng.randf_range(area.position.x, area.end.x)
		var z := rng.randf_range(area.position.y, area.end.y)
		var y := SeaAreas.height(id, x, z)
		if not accept.call(x, z, y):
			continue
		var s := rng.randf_range(size.x, size.y)
		var b := Basis.from_euler(Vector3(rng.randf_range(-tilt, tilt), rng.randf() * TAU, rng.randf_range(-tilt, tilt))).scaled(Vector3.ONE * s)
		xfs.append(Transform3D(b, Vector3(x, y - sink * s, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi
