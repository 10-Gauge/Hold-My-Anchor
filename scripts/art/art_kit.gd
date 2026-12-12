class_name ArtKit
## Mesh builders for the islands and the seafloor: swept tubes, lathed
## shapes, palms, leafy bushes, flames, signs. Meshes that get used over and
## over are built once and shared.

static var _cache := {}


## A tube swept along `points`, `radii` thick at each (one radius per point),
## `sides` round. UVs run round (u) and along in metres (v), for bark and rust.
static func tube_mesh(points: PackedVector3Array, radii: PackedFloat32Array, sides: int = 8, cap := true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := points.size()
	var frames: Array = []
	var up := Vector3.UP
	for i in n:
		var t: Vector3
		if i == 0:
			t = points[1] - points[0]
		elif i == n - 1:
			t = points[n - 1] - points[n - 2]
		else:
			t = points[i + 1] - points[i - 1]
		t = t.normalized()
		if absf(t.dot(up)) > 0.95:
			up = Vector3.RIGHT
		var side := t.cross(up).normalized()
		var nrm := side.cross(t).normalized()
		up = nrm
		frames.append([side, nrm])
	var along := 0.0
	var rings: Array = []
	for i in n:
		if i > 0:
			along += points[i].distance_to(points[i - 1])
		var ring: Array = []
		var f: Array = frames[i]
		for k in sides + 1:
			var a := TAU * k / sides
			var dir: Vector3 = (f[0] as Vector3) * cos(a) + (f[1] as Vector3) * sin(a)
			ring.append([points[i] + dir * radii[i], dir, Vector2(float(k) / sides, along)])
		rings.append(ring)
	for i in n - 1:
		for k in sides:
			var a: Array = rings[i][k]
			var b: Array = rings[i][k + 1]
			var c: Array = rings[i + 1][k]
			var d: Array = rings[i + 1][k + 1]
			for v in [a, b, c, b, d, c]:
				st.set_normal(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])
	if cap:
		for end in [0, n - 1]:
			var f: Array = frames[end]
			var c := points[end]
			var t := ((f[0] as Vector3).cross(f[1] as Vector3)).normalized() * (-1.0 if end == 0 else 1.0)
			for k in sides:
				var a: Array = rings[end][k]
				var b: Array = rings[end][k + 1]
				var tri := [c, b[0], a[0]] if end == 0 else [c, a[0], b[0]]
				for p in tri:
					st.set_normal(t)
					st.set_uv(Vector2(0.5, 0.5))
					st.add_vertex(p)
	st.generate_tangents()
	return st.commit()


static func tube(points: PackedVector3Array, radii: PackedFloat32Array, mat: Material, sides: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = tube_mesh(points, radii, sides)
	mi.material_override = mat
	return mi


## A lathed solid: `profile` is [radius, height] pairs from the bottom up.
static func lathe_mesh(profile: PackedVector2Array, sides: int = 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var p0 := profile[i]
		var p1 := profile[i + 1]
		var slope := Vector2(p1.y - p0.y, -(p1.x - p0.x)).normalized()
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var v := [
				[Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x), a0, p0, float(k) / sides],
				[Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x), a1, p0, float(k + 1) / sides],
				[Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x), a0, p1, float(k) / sides],
				[Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x), a1, p1, float(k + 1) / sides],
			]
			for j in [0, 1, 2, 1, 3, 2]:
				var e: Array = v[j]
				var ang := float(e[1])
				st.set_normal(Vector3(cos(ang) * slope.x, slope.y, sin(ang) * slope.x))
				st.set_uv(Vector2(float(e[3]), (e[2] as Vector2).y))
				st.add_vertex(e[0])
	st.generate_tangents()
	return st.commit()


static func lathe(profile: PackedVector2Array, mat: Material, sides: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = lathe_mesh(profile, sides)
	mi.material_override = mat
	return mi


# --- Palms ----------------------------------------------------------------------------

static func palm_bark() -> Material:
	if not _cache.has("palm_bark"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Build.texture("palmbark", "albedo")
		m.normal_enabled = true
		m.normal_texture = Build.texture("palmbark", "normal")
		m.uv1_scale = Vector3(1.0, 0.9, 1.0)
		m.roughness = 0.95
		m.albedo_color = Color(1.0, 0.95, 0.88)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_cache["palm_bark"] = m
	return _cache["palm_bark"]


static func leaf_material() -> Material:
	if not _cache.has("leaf"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.7
		m.metallic_specular = 0.3
		m.backlight_enabled = true
		m.backlight = Color(0.35, 0.45, 0.12)
		_cache["leaf"] = m
	return _cache["leaf"]


## A coconut palm `height` m tall, leaning, its crown of fronds drooping.
## Variants by seed; the meshes are shared. Returns [trunk mesh, crown mesh].
static func palm_meshes(seed_value: int) -> Array:
	var key := "palm%d" % seed_value
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var height := rng.randf_range(6.5, 10.5)
	var lean := rng.randf_range(0.6, 2.6)
	var bend := rng.randf_range(0.25, 0.7)
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	var segs := 22
	for i in segs + 1:
		var t := float(i) / segs
		# curves over and then up again a little, like they do off a beach
		var x := lean * pow(t, 1.6) - bend * pow(t, 3.0) * lean * 0.4
		pts.append(Vector3(x, t * height, sin(t * 2.0) * 0.15))
		# a fat foot, rings of old leaf scars, and a thinner neck
		var r := lerpf(0.24, 0.15, pow(t, 0.6)) + (0.06 if t < 0.04 else 0.0)
		r += 0.012 * sin(t * height * 6.0)
		rs.append(r)
	var trunk := tube_mesh(pts, rs, 10, true)
	# the crown
	var top := pts[segs]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fronds := rng.randi_range(10, 13)
	for f in fronds:
		var yaw := TAU * f / fronds + rng.randf_range(-0.2, 0.2)
		var rise := rng.randf_range(-0.15, 0.75)  # some up, most arching over
		var length := rng.randf_range(3.2, 4.6)
		_frond(st, top, yaw, rise, length, rng)
	# a few dead ones hanging down the trunk
	for f in rng.randi_range(1, 3):
		_frond(st, top - Vector3(0, 0.25, 0), rng.randf() * TAU, -1.1, rng.randf_range(2.0, 2.8), rng, true)
	st.generate_normals()
	var crown := st.commit()
	var nuts: Array[Vector3] = []
	for k in rng.randi_range(2, 5):
		var a := rng.randf() * TAU
		nuts.append(top + Vector3(cos(a) * 0.22, -0.28 - rng.randf() * 0.12, sin(a) * 0.22))
	var out := [trunk, crown, nuts, top]
	_cache[key] = out
	return out


static func _frond(st: SurfaceTool, base: Vector3, yaw: float, rise: float, length: float, rng: RandomNumberGenerator, dead := false) -> void:
	var dir := Vector3(cos(yaw), 0.0, sin(yaw))
	var side := Vector3(-dir.z, 0.0, dir.x)
	var steps := 16
	var rib: Array[Vector3] = []
	for i in steps + 1:
		var t := float(i) / steps
		# up and out, then drooping under its own weight
		var y := rise * t * 1.4 - pow(t, 2.0) * (1.7 + (1.5 if dead else 0.0))
		rib.append(base + dir * (t * length) + Vector3(0, y, 0))
	var green := Color(0.28, 0.5, 0.14) if not dead else Color(0.5, 0.38, 0.2)
	var tip := Color(0.55, 0.62, 0.22) if not dead else Color(0.42, 0.3, 0.16)
	for i in steps:
		var t := float(i) / steps
		var a := rib[i]
		var b := rib[i + 1]
		var w := sin(clampf(t * 1.15, 0.0, 1.0) * PI) * 0.75 * length / 4.0
		var droop := Vector3(0, -0.28 - t * 0.2, 0)
		var col := green.lerp(tip, t).darkened(rng.randf_range(0.0, 0.12))
		for s in [-1.0, 1.0]:
			# each leaflet a long thin blade off the rib, splayed down
			var out: Vector3 = side * s * w + droop * w
			var tip_pt: Vector3 = a.lerp(b, 0.5) + out * 1.05
			st.set_color(col.darkened(0.25))
			st.add_vertex(a)
			st.set_color(col)
			st.add_vertex(tip_pt)
			st.set_color(col.darkened(0.15))
			st.add_vertex(b)
			# and a second blade between, so it reads as a comb, not a paddle
			var mid := a.lerp(b, 0.5)
			var tip2: Vector3 = b.lerp(rib[mini(i + 2, steps)], 0.5) + out * 0.95
			st.set_color(col.darkened(0.2))
			st.add_vertex(mid)
			st.set_color(col.lightened(0.05))
			st.add_vertex(tip2)
			st.set_color(col.darkened(0.1))
			st.add_vertex(b)


## A whole palm as a node: trunk, crown, coconuts. `solid`, if given, gets a
## post for the trunk so you can't walk through it.
static func palm(seed_value: int, at: Vector3, yaw: float, scale: float = 1.0, solid: StaticBody3D = null) -> Node3D:
	var m := palm_meshes(seed_value % 8)
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	root.scale = Vector3.ONE * scale
	var trunk := MeshInstance3D.new()
	trunk.mesh = m[0]
	trunk.material_override = palm_bark()
	root.add_child(trunk)
	var crown := MeshInstance3D.new()
	crown.mesh = m[1]
	crown.material_override = leaf_material()
	root.add_child(crown)
	var nut_mat := Build.mat(Color(0.32, 0.22, 0.12), 0.8)
	for p: Vector3 in m[2]:
		var nut := MeshInstance3D.new()
		nut.mesh = sphere(0.13)
		nut.material_override = nut_mat
		nut.position = p
		root.add_child(nut)
	if solid != null:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.25 * scale
		cyl.height = 3.0 * scale
		cs.shape = cyl
		cs.position = solid.to_local(root.to_global(Vector3(0, 1.5, 0))) if solid.is_inside_tree() and root.is_inside_tree() else at + Vector3(0, 1.5 * scale, 0)
		solid.add_child(cs)
	return root


static func sphere(r: float, segs: int = 10) -> SphereMesh:
	var key := "sph%.3f_%d" % [r, segs]
	if not _cache.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = segs
		s.rings = segs / 2
		_cache[key] = s
	return _cache[key]


## A clump of broad leaves on short stalks (jungle undergrowth, oasis bush).
static func bush_mesh(seed_value: int, size: float = 1.0, col := Color(0.2, 0.42, 0.14)) -> ArrayMesh:
	var key := "bush%d_%.2f_%s" % [seed_value, size, col.to_html()]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := rng.randi_range(12, 18)
	for i in leaves:
		var yaw := rng.randf() * TAU
		var tilt := rng.randf_range(0.2, 1.1)
		var len := rng.randf_range(0.5, 1.0) * size
		var dir := Vector3(cos(yaw) * sin(tilt), cos(tilt), sin(yaw) * sin(tilt))
		var side := Vector3(-sin(yaw), 0, cos(yaw))
		var base := Vector3(rng.randf_range(-0.1, 0.1), 0.0, rng.randf_range(-0.1, 0.1)) * size
		var tip := base + dir * len + Vector3(0, -len * 0.25, 0)
		var mid := base.lerp(tip, 0.55) + Vector3(0, len * 0.12, 0)
		var w := len * rng.randf_range(0.22, 0.32)
		var c := col.lightened(rng.randf_range(-0.1, 0.2))
		for tri in [[base, mid + side * w, tip], [base, tip, mid - side * w]]:
			st.set_color(c.darkened(0.3))
			st.add_vertex(tri[0])
			st.set_color(c)
			st.add_vertex(tri[1])
			st.set_color(c.lightened(0.1))
			st.add_vertex(tri[2])
	st.generate_normals()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## A tuft of grass blades (dune grass, reeds round the pond).
static func tuft_mesh(seed_value: int, height: float, col: Color, blades: int = 14) -> ArrayMesh:
	var key := "tuft%d_%.2f_%s_%d" % [seed_value, height, col.to_html(), blades]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var yaw := rng.randf() * TAU
		var lean := rng.randf_range(0.1, 0.6)
		var h := height * rng.randf_range(0.6, 1.1)
		var base := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		var dir := Vector3(cos(yaw) * lean, 1.0, sin(yaw) * lean).normalized()
		var side := Vector3(-sin(yaw), 0, cos(yaw)) * 0.025
		var tip := base + dir * h + Vector3(cos(yaw), 0, sin(yaw)) * h * lean * 0.4
		st.set_color(col.darkened(0.4))
		st.add_vertex(base - side)
		st.set_color(col.lightened(0.15))
		st.add_vertex(tip)
		st.set_color(col.darkened(0.35))
		st.add_vertex(base + side)
	st.generate_normals()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


# --- Fire -----------------------------------------------------------------------------

static func _flame_mat() -> Material:
	if not _cache.has("flame"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		var tex := GradientTexture2D.new()
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		tex.gradient = g
		m.albedo_texture = tex
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_cache["flame"] = m
	return _cache["flame"]


## A flickering flame `size` m across, with smoke curling off it. `light` adds
## a warm lamp that flickers with it.
static func flame(size: float, light := false) -> Node3D:
	var root := Node3D.new()
	var p := CPUParticles3D.new()
	p.amount = int(10 + size * 14)
	p.lifetime = 0.55
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.22
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.6 * size + 0.3
	p.initial_velocity_max = 1.3 * size + 0.6
	p.gravity = Vector3(0, 1.2, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.95, 0.6, 1.0), Color(1.0, 0.55, 0.12, 0.9), Color(0.8, 0.18, 0.04, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(size * 0.7, size * 0.9)
	q.material = _flame_mat()
	p.mesh = q
	root.add_child(p)
	var smoke := CPUParticles3D.new()
	smoke.amount = 8
	smoke.lifetime = 2.6
	smoke.local_coords = false
	smoke.position.y = size * 0.6
	smoke.direction = Vector3.UP
	smoke.spread = 10.0
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 1.1
	smoke.gravity = Vector3(0.25, 0.3, 0)
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.6
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.3))
	sc.add_point(Vector2(1.0, 1.0))
	smoke.scale_amount_curve = sc
	var sg := Gradient.new()
	sg.colors = PackedColorArray([Color(0.2, 0.18, 0.16, 0.35), Color(0.3, 0.3, 0.3, 0.0)])
	smoke.color_ramp = sg
	var sq := QuadMesh.new()
	sq.size = Vector2(size * 0.8, size * 0.8)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = (_flame_mat() as StandardMaterial3D).albedo_texture
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sq.material = sm
	smoke.mesh = sq
	root.add_child(smoke)
	if light:
		var l := _Flicker.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.light_energy = 1.6
		l.omni_range = 7.0 + size * 3.0
		l.position.y = size * 0.5
		root.add_child(l)
	return root


class _Flicker:
	extends OmniLight3D
	var _t := randf() * 10.0
	var _base := -1.0

	func _process(delta: float) -> void:
		if _base < 0.0:
			_base = light_energy
		_t += delta
		light_energy = _base * (0.85 + 0.1 * sin(_t * 13.0) + 0.08 * sin(_t * 31.0 + 1.3))


# --- Signs ----------------------------------------------------------------------------

## Paints every surface of a finished model `col`, over its own wear and grain.
static func _tint(node: Node, col: Color) -> void:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as StandardMaterial3D
			if m == null:
				continue
			m = m.duplicate() as StandardMaterial3D
			m.albedo_color = col.lightened(0.1)
			mi.set_surface_override_material(i, m)


## A painted board on two posts with `text` on it (both faces).
static func sign_board(text: String, width: float, height: float, board_col: Color, ink: Color, post_h: float = 1.2, font_size: int = 64) -> Node3D:
	var root := Node3D.new()
	var wood := AreaArt.tex_mat("wood", board_col, 0.8)
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, height, 0.06)
	board.mesh = bm
	board.material_override = wood
	board.position.y = post_h + height * 0.5
	root.add_child(board)
	# the finished board, framed and nailed, painted the colour asked for
	var made := Props.custom_model("sign_board")
	if made != null:
		board.visible = false
		made.scale = Vector3(width, height, 1.0)
		made.position.y = board.position.y
		_tint(made, board_col)
		root.add_child(made)
	if post_h > 0.0:
		for sx in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.1, post_h + height, 0.1)
			post.mesh = pm
			post.material_override = AreaArt.tex_mat("wood", Color(0.55, 0.45, 0.35), 0.8)
			post.position = Vector3(sx * (width * 0.5 - 0.12), (post_h + height) * 0.5, -0.06)
			root.add_child(post)
			var made_post := Props.custom_model("sign_post")
			if made_post != null:
				post.visible = false
				made_post.scale = Vector3(1.0, post_h + height, 1.0)
				made_post.position = Vector3(post.position.x, 0.0, -0.075)
				root.add_child(made_post)
	for face in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = text
		l.font_size = font_size
		l.outline_size = 0
		l.modulate = ink
		# as big as fits: every line across the board, all the lines down it
		var lines := text.split("\n")
		var longest := 1
		for ln in lines:
			longest = maxi(longest, ln.length())
		var by_height := height * 0.82 / (float(font_size) * 1.2 * lines.size())
		var by_width := width * 0.9 / (float(font_size) * 0.62 * longest)
		l.pixel_size = minf(by_height, by_width)
		l.position = Vector3(0, post_h + height * 0.5, 0.035 * face)
		l.rotation.y = 0.0 if face > 0.0 else PI
		l.double_sided = false
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		root.add_child(l)
	return root
