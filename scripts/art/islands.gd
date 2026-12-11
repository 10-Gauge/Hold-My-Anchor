class_name Islands
## The islands out past the salvage spots, each a Node3D at its own centre
## with the waterline at y = 0 and north (sea -z) towards -z. Built in the
## same chunky style as the rest: terrain lofted from rings with vertex
## colours (wet sand, dry sand, grass, rock), then everything on it. No
## items or wildlife yet. Each comes with colliders for walking on it.
##
## desert(): a low sandy island with a palm oasis round a freshwater pool.
## volcano(): a steep cone with a smoking crater and a glow of lava, a
##   tribal village of huts, carved totems, a stone stair and torches.
## military(): a flat rocky island with a concrete bunker, sandbags, a
##   watchtower, a radio mast and the weapons storefront at the jetty.

const SAND_WET := Color(0.62, 0.55, 0.42)
const SAND := Color(0.9, 0.8, 0.58)
const GRASS := Color(0.4, 0.58, 0.26)
const ROCK := Color(0.45, 0.42, 0.4)
const DARK_ROCK := Color(0.2, 0.18, 0.18)
const ASH := Color(0.32, 0.3, 0.3)
const CONCRETE := Color(0.62, 0.62, 0.58)
const OLIVE := Color(0.36, 0.4, 0.24)
const WOOD := Color(0.5, 0.35, 0.22)
const WOOD_DARK := Color(0.32, 0.22, 0.14)
const THATCH := Color(0.72, 0.6, 0.34)
const PALM_TRUNK := Color(0.55, 0.42, 0.28)
const PALM_LEAF := Color(0.3, 0.55, 0.22)
const WATER := Color(0.2, 0.55, 0.6, 0.85)
const LAVA := Color(1.0, 0.38, 0.08)
const RED := Color(0.72, 0.18, 0.12)
const TEAL := Color(0.15, 0.55, 0.55)
const BONE := Color(0.92, 0.88, 0.78)


# --- Terrain ---------------------------------------------------------------------------

## A round island from a height profile: `profile` is pairs of [radius, height]
## from the middle out to the seabed (the last height below zero), each ring
## wobbled by `wobble` so the coast isn't a circle. Coloured by height:
## rock or grass up top, sand near the water, wet sand and seabed below.
## Returns [mesh instance, collider].
static func terrain(profile: Array, rng: RandomNumberGenerator, wobble: float, top_col: Color, grassy: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "Terrain"
	const AROUND := 48
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.9
	var rings: Array = []
	for k in profile.size():
		var p: Vector2 = profile[k]
		var ring: Array[Vector3] = []
		for i in AROUND:
			var a := TAU * i / AROUND
			var w := 1.0 + noise.get_noise_2d(cos(a) * 3.0, sin(a) * 3.0) * wobble
			var h := p.y + (noise.get_noise_2d(cos(a) * 5.0 + k, sin(a) * 5.0) * 0.6 if p.y > 1.0 and p.x > 0.0 else 0.0)
			ring.append(Vector3(cos(a) * p.x * w, h, sin(a) * p.x * w))
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: Vector3 = Vector3(0, (profile[0] as Vector2).y, 0)
	for i in AROUND:
		var a: Vector3 = rings[0][i]
		var b: Vector3 = rings[0][(i + 1) % AROUND]
		_tri(st, top, b, a, top_col, grassy)
	for k in rings.size() - 1:
		for i in AROUND:
			var a: Vector3 = rings[k][i]
			var b: Vector3 = rings[k][(i + 1) % AROUND]
			var c: Vector3 = rings[k + 1][i]
			var d: Vector3 = rings[k + 1][(i + 1) % AROUND]
			_tri(st, a, b, c, top_col, grassy)
			_tri(st, b, d, c, top_col, grassy)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	mi.material_override = mat
	n.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "GroundCollider"
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	n.add_child(body)
	return n


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, top_col: Color, grassy: bool) -> void:
	for v in Seabed.face_up(a, b, c):
		st.set_color(_ground_colour(v, top_col, grassy))
		st.add_vertex(v)


static func _ground_colour(v: Vector3, top_col: Color, grassy: bool) -> Color:
	var y := v.y
	var speck := fposmod(v.x * 12.9898 + v.z * 78.233, 1.0) * 0.06 - 0.03
	var col: Color
	if y < -0.4:
		col = SAND_WET.darkened(clampf(-y * 0.04, 0.0, 0.45))
	elif y < 0.5:
		col = SAND_WET.lerp(SAND, (y + 0.4) / 0.9)
	elif not grassy:
		col = SAND.lerp(top_col, clampf((y - 0.8) / 4.0, 0.0, 1.0))
	elif y < 2.2:
		col = SAND.lerp(GRASS, clampf((y - 0.5) / 1.7, 0.0, 1.0))
	else:
		# grass on the low ground, giving way to the island's own top higher up
		col = GRASS.lerp(top_col, smoothstep(8.0, 20.0, y))
	return Color(col.r + speck, col.g + speck, col.b + speck)


## A rough boulder, a few of them make a headland or a reef.
static func boulder(size: float, rng: RandomNumberGenerator, col: Color = ROCK) -> Node3D:
	return Seabed.rock(Vector3(size, size * rng.randf_range(0.5, 0.9), size * rng.randf_range(0.7, 1.1)), col, rng)


## A label in the island's own lettering, for signs.
static func sign_text(text: String, px: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIKit.heading_font()
	l.font_size = 64
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 0
	l.double_sided = false
	return l


# --- Palms -----------------------------------------------------------------------------

## A palm: a curving segmented trunk `height` tall leaning along +x, a crown
## of drooping fronds and a few coconuts.
static func palm(height: float, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	n.name = "Palm"
	var segs := 9
	var lean := rng.randf_range(0.15, 0.45)
	var prev := Vector3.ZERO
	var tip := Vector3.ZERO
	for i in segs:
		var t := float(i + 1) / segs
		var p := Vector3(lean * height * t * t, height * t, 0)
		var seg := Build.cylinder_mesh(0.16 - t * 0.05, 1.0, PALM_TRUNK.darkened((i % 2) * 0.12), 8, 0.2 - t * 0.05)
		Build.stretch_between(seg, prev, p)
		n.add_child(seg)
		prev = p
		tip = p
	var crown := Node3D.new()
	crown.position = tip
	n.add_child(crown)
	var fronds := rng.randi_range(7, 9)
	for i in fronds:
		var f := _frond(rng.randf_range(2.0, 2.8), rng)
		f.rotation = Vector3(0, TAU * i / fronds + rng.randf_range(-0.2, 0.2), 0)
		crown.add_child(f)
	for i in 3:
		var nut := Build.sphere_mesh(0.12, Color(0.35, 0.25, 0.12), 8)
		nut.position = Vector3(cos(i * 2.1) * 0.18, -0.15, sin(i * 2.1) * 0.18)
		crown.add_child(nut)
	return n


## One palm frond: a drooping arc of leaflets along a stem, out along +x.
static func _frond(length: float, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 8
	var droop := rng.randf_range(0.5, 0.9)
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var p0 := Vector3(length * t0, 0.35 * t0 - droop * t0 * t0 * 1.6, 0)
		var p1 := Vector3(length * t1, 0.35 * t1 - droop * t1 * t1 * 1.6, 0)
		var w0 := 0.55 * sin(PI * minf(t0 * 1.15, 1.0)) + 0.05
		var w1 := 0.55 * sin(PI * minf(t1 * 1.15, 1.0)) + 0.05
		for side in [-1.0, 1.0]:
			var a := p0 + Vector3(0, -0.12 * w0, side * w0)
			var b := p1 + Vector3(0, -0.12 * w1, side * w1)
			st.set_color(PALM_LEAF.darkened(0.1 * t0))
			st.add_vertex(p0)
			st.add_vertex(a if side > 0 else p1)
			st.add_vertex(p1 if side > 0 else a)
			st.add_vertex(p1)
			st.add_vertex(a if side > 0 else b)
			st.add_vertex(b if side > 0 else a)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.8
	mi.material_override = mat
	mi.rotation.z = 0.15
	n.add_child(mi)
	return n


## A low fan of spiky leaves, for the oasis and the island scrub.
static func bush(size: float, col: Color, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var count := rng.randi_range(6, 9)
	for i in count:
		var blade := Build.box_mesh(Vector3(0.12, size, 0.03), col.darkened(rng.randf() * 0.2))
		blade.position.y = size * 0.45
		var holder := Node3D.new()
		holder.rotation = Vector3(rng.randf_range(0.3, 0.7), TAU * i / count, 0)
		holder.add_child(blade)
		n.add_child(holder)
	return n


# --- The desert island -----------------------------------------------------------------

## About 70 m across: dunes rising to a low middle, a ring of palms round a
## little freshwater pool with reeds and rocks, a scatter of palms and scrub
## along the beach, driftwood, and rocks running out into the shallows.
static func desert(seed_val: int = 4101) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var n := Node3D.new()
	n.name = "DesertIsland"
	var profile := [Vector2(0, 2.6), Vector2(8, 2.8), Vector2(14, 3.4), Vector2(22, 2.6), Vector2(30, 1.4),
		Vector2(36, 0.4), Vector2(40, -0.6), Vector2(48, -2.5), Vector2(62, -6.0), Vector2(80, -10.0)]
	n.add_child(terrain(profile, rng, 0.18, GRASS.lerp(SAND, 0.55), false))
	# the oasis pool in the middle, sunk a little, with a sandy rim
	var pool := Node3D.new()
	pool.name = "Oasis"
	pool.position = Vector3(4, 2.62, -3)
	n.add_child(pool)
	var water := Build.cylinder_mesh(5.2, 0.05, Color(WATER, 1.0), 28)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = WATER
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.05
	wm.metallic = 0.3
	water.material_override = wm
	water.scale = Vector3(1.0, 1.0, 0.75)
	pool.add_child(water)
	var bed := Build.cylinder_mesh(5.5, 0.4, Color(0.42, 0.4, 0.3), 28)
	bed.scale = Vector3(1.0, 1.0, 0.75)
	bed.position.y = -0.22
	pool.add_child(bed)
	for i in 14:
		var a := TAU * i / 14.0 + rng.randf_range(-0.15, 0.15)
		var r := Build.box_mesh(Vector3(0.05, rng.randf_range(0.7, 1.3), 0.05), Color(0.45, 0.55, 0.25))
		r.position = Vector3(cos(a) * 5.0, 0.4, sin(a) * 3.8)
		r.rotation.z = rng.randf_range(-0.2, 0.2)
		pool.add_child(r)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var b := boulder(rng.randf_range(0.6, 1.2), rng, Color(0.7, 0.62, 0.48))
		b.position = Vector3(cos(a) * 6.0, -0.1, sin(a) * 4.7)
		pool.add_child(b)
	# palms: a ring round the pool, then a few out along the beach
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.2, 0.2)
		var p := palm(rng.randf_range(5.5, 8.0), rng)
		p.position = pool.position + Vector3(cos(a) * rng.randf_range(7.0, 9.5), -0.1, sin(a) * rng.randf_range(6.0, 8.0))
		p.rotation.y = -a + rng.randf_range(-0.6, 0.6)
		n.add_child(p)
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
		var rr := rng.randf_range(24.0, 32.0)
		var p := palm(rng.randf_range(4.5, 7.0), rng)
		p.position = Vector3(cos(a) * rr, _profile_height(profile, rr), sin(a) * rr)
		p.rotation.y = -a + PI + rng.randf_range(-0.4, 0.4)
		n.add_child(p)
	for i in 18:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(10.0, 30.0)
		var b := bush(rng.randf_range(0.5, 1.0), Color(0.5, 0.58, 0.28), rng)
		b.position = Vector3(cos(a) * rr, _profile_height(profile, rr) - 0.05, sin(a) * rr)
		n.add_child(b)
	# driftwood on the beach and a rocky spit running out to the south-east
	for i in 6:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(33.0, 37.0)
		var drift := Build.cylinder_mesh(rng.randf_range(0.12, 0.2), rng.randf_range(1.5, 3.2), Color(0.66, 0.6, 0.52), 7)
		drift.rotation = Vector3(PI / 2, rng.randf() * TAU, 0)
		drift.position = Vector3(cos(a) * rr, _profile_height(profile, rr) + 0.12, sin(a) * rr)
		n.add_child(drift)
	for i in 9:
		var rr := 34.0 + i * 2.4
		var b := boulder(rng.randf_range(1.2, 2.6), rng)
		b.position = Vector3(rr * 0.75 + rng.randf_range(-1, 1), _profile_height(profile, rr) - 0.6, rr * 0.66 + rng.randf_range(-1, 1))
		n.add_child(b)
	return n


## The height of a profile at a distance out from the middle, for standing
## things on the ground (ignores the coast's wobble, so keep them back a bit).
static func _profile_height(profile: Array, r: float) -> float:
	for k in profile.size() - 1:
		var a: Vector2 = profile[k]
		var b: Vector2 = profile[k + 1]
		if r <= b.x:
			return lerpf(a.y, b.y, (r - a.x) / maxf(b.x - a.x, 0.01))
	return (profile[profile.size() - 1] as Vector2).y


# --- The volcano island ------------------------------------------------------------------

## About 150 m across: a steep ashy cone 55 m high with a crater that
## smokes and glows, black lava rock running down to the shore, a stone
## stair up the slope lined with torches, and a village on the green
## shelf by the beach: thatched huts on stilts, carved totems, a ring of
## standing stones round a fire pit, masks on posts, a war canoe pulled up.
static func volcano(seed_val: int = 5203) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var n := Node3D.new()
	n.name = "VolcanoIsland"
	var profile := [Vector2(0, 48.0), Vector2(9, 50.0), Vector2(13, 55.0), Vector2(22, 40.0), Vector2(34, 22.0),
		Vector2(46, 9.0), Vector2(56, 3.6), Vector2(66, 2.4), Vector2(74, 0.8), Vector2(79, -0.6), Vector2(88, -3.0),
		Vector2(104, -8.0), Vector2(124, -12.0)]
	var ground := terrain(profile, rng, 0.1, ASH, true)
	n.add_child(ground)
	# lava inside the crater, glowing, with smoke going up
	var lava := Build.cylinder_mesh(8.6, 0.3, LAVA, 24)
	lava.material_override = Build.emissive(LAVA, 3.0)
	lava.position.y = 48.3
	n.add_child(lava)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.45, 0.15)
	glow.light_energy = 6.0
	glow.omni_range = 40.0
	glow.position = Vector3(0, 52, 0)
	n.add_child(glow)
	n.add_child(_volcano_smoke(Vector3(0, 52, 0)))
	# black lava flows down the flanks: ridges of dark rock
	for f in 3:
		var a := 0.6 + f * 2.1
		for k in 10:
			var rr := 14.0 + k * 5.2
			var b := boulder(rng.randf_range(2.0, 4.5), rng, DARK_ROCK)
			b.position = Vector3(cos(a + k * 0.04) * rr, _profile_height(profile, rr) - 0.5, sin(a + k * 0.04) * rr)
			n.add_child(b)
	# the village sits on the shelf to the south (+z), 56-72 m out
	var village := Node3D.new()
	village.name = "Village"
	n.add_child(village)
	var vc := Vector3(0, 0, 62)
	for i in 5:
		var a := -0.9 + i * 0.45
		var rr := rng.randf_range(58.0, 68.0)
		var hut := tiki_hut(rng.randf_range(3.2, 4.2), rng)
		hut.position = Vector3(sin(a) * rr, _profile_height(profile, rr), cos(a) * rr)
		hut.rotation.y = a + PI
		village.add_child(hut)
	var pit := fire_pit(rng)
	pit.position = vc + Vector3(0, _profile_height(profile, 62.0), 0)
	village.add_child(pit)
	for i in 8:
		var a := TAU * i / 8.0
		var stone := Build.box_mesh(Vector3(0.7, rng.randf_range(1.8, 2.6), 0.5), Color(0.5, 0.48, 0.44))
		stone.position = pit.position + Vector3(cos(a) * 5.5, 1.0, sin(a) * 5.5)
		stone.rotation.y = -a
		village.add_child(stone)
	for i in 4:
		var a := -0.75 + i * 0.5
		var rr := 70.0
		var t := totem(rng.randf_range(4.0, 5.5), rng)
		t.position = Vector3(sin(a) * rr, _profile_height(profile, rr), cos(a) * rr)
		t.rotation.y = a
		village.add_child(t)
	for i in 6:
		var a := -1.1 + i * 0.44
		var rr := 55.0
		var m := mask_post(rng)
		m.position = Vector3(sin(a) * rr, _profile_height(profile, rr), cos(a) * rr)
		m.rotation.y = a
		village.add_child(m)
	var canoe := war_canoe(rng)
	canoe.position = Vector3(10, 0.5, 77)
	canoe.rotation.y = 0.4
	village.add_child(canoe)
	# a stone stair from the village up the slope, torches either side
	for k in 26:
		var rr := 54.0 - k * 1.6
		var y := _profile_height(profile, rr)
		var step := Build.box_mesh(Vector3(2.4, 0.5, 1.7), Color(0.42, 0.4, 0.38))
		step.position = Vector3(0, y - 0.1, rr)
		n.add_child(step)
		if k % 4 == 0:
			for sx in [-1.6, 1.6]:
				var torch := tiki_torch()
				torch.position = Vector3(sx, y, rr)
				n.add_child(torch)
	# palms and ferns round the shelf, rocks on the beach
	for i in 16:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(58.0, 74.0)
		if absf(sin(a)) < 0.25 and cos(a) > 0.0:
			continue  # keep the stair clear
		var p := palm(rng.randf_range(5.0, 7.5), rng)
		p.position = Vector3(cos(a) * rr, _profile_height(profile, rr), sin(a) * rr)
		p.rotation.y = rng.randf() * TAU
		n.add_child(p)
	for i in 26:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(50.0, 72.0)
		var b := bush(rng.randf_range(0.8, 1.6), Color(0.28, 0.5, 0.2), rng)
		b.position = Vector3(cos(a) * rr, _profile_height(profile, rr), sin(a) * rr)
		n.add_child(b)
	for i in 14:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(76.0, 84.0)
		var b := boulder(rng.randf_range(1.5, 3.5), rng, DARK_ROCK)
		b.position = Vector3(cos(a) * rr, _profile_height(profile, rr) - 0.5, sin(a) * rr)
		n.add_child(b)
	return n


static func _volcano_smoke(at: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.position = at
	p.amount = 40
	p.lifetime = 9.0
	var quad := QuadMesh.new()
	quad.size = Vector2(9, 9)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = _soft_dot()
	quad.material = mat
	p.mesh = quad
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(1.5, 1.2, 0.4)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(1, 2.5))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(0.35, 0.32, 0.3, 0.55))
	grad.set_color(1, Color(0.6, 0.58, 0.56, 0.0))
	p.color_ramp = grad
	return p


static func _soft_dot() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.6))
	return ImageTexture.create_from_image(img)


## A thatched hut up on short stilts, a ladder to the door, front to +z.
static func tiki_hut(size: float, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	n.name = "Hut"
	var lift := 0.8
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := Build.cylinder_mesh(0.12, lift + 0.2, WOOD_DARK, 6)
			leg.position = Vector3(sx * size * 0.42, (lift + 0.2) * 0.5, sz * size * 0.42)
			n.add_child(leg)
	var floor_box := Build.box_mesh(Vector3(size, 0.15, size), WOOD)
	floor_box.position.y = lift
	n.add_child(floor_box)
	var walls := Build.box_mesh(Vector3(size * 0.9, size * 0.55, size * 0.9), Color(0.68, 0.55, 0.36))
	walls.position.y = lift + size * 0.28
	n.add_child(walls)
	# reed stripes on the walls
	for i in 6:
		var stripe := Build.box_mesh(Vector3(size * 0.92, 0.05, size * 0.92), WOOD_DARK)
		stripe.position.y = lift + 0.15 + i * size * 0.09
		n.add_child(stripe)
	var door := Build.box_mesh(Vector3(size * 0.25, size * 0.4, 0.05), Color(0.12, 0.08, 0.05))
	door.position = Vector3(0, lift + size * 0.2, size * 0.455)
	n.add_child(door)
	var roof := Build.cylinder_mesh(0.05, size * 0.75, THATCH, 10, size * 0.78)
	roof.position.y = lift + size * 0.55 + size * 0.37
	n.add_child(roof)
	var fringe := Build.cylinder_mesh(size * 0.8, 0.2, THATCH.darkened(0.15), 10, size * 0.78)
	fringe.position.y = lift + size * 0.58
	n.add_child(fringe)
	var finial := Build.cylinder_mesh(0.06, 0.6, WOOD_DARK, 6)
	finial.position.y = lift + size * 1.32
	n.add_child(finial)
	var ladder := Node3D.new()
	ladder.position = Vector3(0, 0, size * 0.62)
	ladder.rotation.x = -0.35
	n.add_child(ladder)
	for sx in [-0.25, 0.25]:
		var rail := Build.box_mesh(Vector3(0.06, lift + 0.3, 0.06), WOOD_DARK)
		rail.position = Vector3(sx, (lift + 0.3) * 0.5, 0)
		ladder.add_child(rail)
	for k in 3:
		var rung := Build.box_mesh(Vector3(0.5, 0.05, 0.05), WOOD)
		rung.position = Vector3(0, 0.25 + k * 0.3, 0)
		ladder.add_child(rung)
	n.add_child(Build.static_collider(Vector3(size * 0.9, size * 0.55 + lift, size * 0.9), Vector3(0, (size * 0.55 + lift) * 0.5, 0)))
	return n


## A carved pole: stacked faces in bright paint, wings at the top.
static func totem(height: float, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	n.name = "Totem"
	var blocks := 4
	var bh := height / blocks
	var paints := [RED, TEAL, Color(0.95, 0.75, 0.2), BONE, Color(0.15, 0.15, 0.15)]
	for i in blocks:
		var base_col: Color = WOOD.lerp(paints[(i + rng.randi()) % paints.size()], 0.35)
		var block := Build.box_mesh(Vector3(0.75, bh * 0.96, 0.75), base_col)
		block.position.y = bh * (i + 0.5)
		n.add_child(block)
		_face(n, Vector3(0, bh * (i + 0.5), 0.38), bh, paints[(i + 2) % paints.size()], rng)
	var wings := Build.box_mesh(Vector3(2.4, 0.3, 0.2), RED)
	wings.position = Vector3(0, height - bh * 0.3, 0.1)
	n.add_child(wings)
	for sx in [-1, 1]:
		var tip := Build.box_mesh(Vector3(0.5, 0.25, 0.22), TEAL)
		tip.position = Vector3(sx * 1.3, height - bh * 0.15, 0.1)
		tip.rotation.z = sx * 0.4
		n.add_child(tip)
	n.add_child(Build.static_collider(Vector3(0.75, height, 0.75), Vector3(0, height * 0.5, 0)))
	return n


## A carved face on the front of a totem block: brow, eyes, nose and a
## mouth full of teeth, all standing proud of the wood.
static func _face(parent: Node3D, at: Vector3, h: float, col: Color, rng: RandomNumberGenerator) -> void:
	var brow := Build.box_mesh(Vector3(0.7, 0.1, 0.1), col)
	brow.position = at + Vector3(0, h * 0.25, 0.02)
	parent.add_child(brow)
	for sx in [-1, 1]:
		var eye := Build.box_mesh(Vector3(0.18, 0.14, 0.08), BONE)
		eye.position = at + Vector3(sx * 0.17, h * 0.13, 0.02)
		parent.add_child(eye)
		var pupil := Build.box_mesh(Vector3(0.07, 0.08, 0.05), Color(0.08, 0.08, 0.08))
		pupil.position = at + Vector3(sx * 0.17, h * 0.13, 0.06)
		parent.add_child(pupil)
	var nose := Build.box_mesh(Vector3(0.12, 0.22, 0.14), col.darkened(0.2))
	nose.position = at + Vector3(0, 0.0, 0.05)
	parent.add_child(nose)
	var mouth := Build.box_mesh(Vector3(0.46, 0.14, 0.06), Color(0.1, 0.05, 0.04))
	mouth.position = at + Vector3(0, -h * 0.2, 0.02)
	parent.add_child(mouth)
	for k in 4:
		var tooth := Build.box_mesh(Vector3(0.06, 0.07, 0.04), BONE)
		tooth.position = at + Vector3(-0.15 + k * 0.1, -h * 0.17, 0.05)
		parent.add_child(tooth)


## A mask on a post: an oval painted face with a feather crest.
static func mask_post(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var post := Build.cylinder_mesh(0.07, 2.2, WOOD_DARK, 6)
	post.position.y = 1.1
	n.add_child(post)
	var face := Build.sphere_mesh(0.38, [RED, TEAL, BONE][rng.randi() % 3], 10)
	face.scale = Vector3(1.0, 1.35, 0.35)
	face.position = Vector3(0, 2.3, 0.05)
	n.add_child(face)
	_face(n, Vector3(0, 2.3, 0.12), 0.8, Color(0.1, 0.1, 0.1), rng)
	for i in 5:
		var feather := Build.box_mesh(Vector3(0.08, 0.55, 0.03), [RED, Color(0.95, 0.75, 0.2), TEAL][i % 3])
		feather.position = Vector3(-0.3 + i * 0.15, 2.85, 0)
		feather.rotation.z = (i - 2) * 0.25
		n.add_child(feather)
	return n


## A fire pit ringed with stones, logs criss-crossed in it and a flicker.
static func fire_pit(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	n.name = "FirePit"
	for i in 10:
		var a := TAU * i / 10.0
		var s := boulder(0.5, rng, Color(0.4, 0.38, 0.36))
		s.position = Vector3(cos(a) * 1.1, 0, sin(a) * 1.1)
		n.add_child(s)
	for i in 3:
		var l := Build.cylinder_mesh(0.1, 1.6, WOOD_DARK, 6)
		l.rotation = Vector3(PI / 2 - 0.3, i * PI / 3.0, 0)
		l.position.y = 0.3
		n.add_child(l)
	var ember := Build.sphere_mesh(0.45, LAVA, 8)
	ember.material_override = Build.emissive(Color(1.0, 0.5, 0.15), 2.5)
	ember.scale = Vector3(1, 0.4, 1)
	ember.position.y = 0.15
	n.add_child(ember)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 2.0
	light.omni_range = 9.0
	light.position.y = 1.0
	n.add_child(light)
	return n


## A bamboo torch with a flame on top.
static func tiki_torch() -> Node3D:
	var n := Node3D.new()
	var pole := Build.cylinder_mesh(0.05, 1.8, Color(0.75, 0.65, 0.4), 6)
	pole.position.y = 0.9
	n.add_child(pole)
	for k in 3:
		var ring := Build.cylinder_mesh(0.06, 0.05, WOOD_DARK, 6)
		ring.position.y = 0.4 + k * 0.5
		n.add_child(ring)
	var cup := Build.cylinder_mesh(0.12, 0.22, WOOD_DARK, 8, 0.08)
	cup.position.y = 1.9
	n.add_child(cup)
	var flame := Build.sphere_mesh(0.12, Color(1.0, 0.6, 0.15), 6)
	flame.material_override = Build.emissive(Color(1.0, 0.55, 0.15), 4.0)
	flame.scale = Vector3(1, 1.7, 1)
	flame.position.y = 2.12
	n.add_child(flame)
	return n


## A long dugout canoe with an outrigger, paddles across it.
static func war_canoe(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var hull := Build.capsule_mesh(0.45, 7.0, WOOD)
	hull.rotation.x = PI / 2
	hull.scale = Vector3(1.0, 1.0, 0.6)
	n.add_child(hull)
	var inside := Build.capsule_mesh(0.36, 6.4, WOOD_DARK)
	inside.rotation.x = PI / 2
	inside.scale = Vector3(1.0, 1.0, 0.5)
	inside.position.y = 0.12
	n.add_child(inside)
	var stripe := Build.box_mesh(Vector3(0.92, 0.08, 5.0), RED)
	stripe.position.y = 0.12
	n.add_child(stripe)
	for z in [-1.4, 1.4]:
		var arm := Build.cylinder_mesh(0.04, 2.2, WOOD_DARK, 6)
		arm.rotation.z = PI / 2
		arm.position = Vector3(1.1, 0.25, z)
		n.add_child(arm)
	var outrigger := Build.capsule_mesh(0.14, 3.6, WOOD)
	outrigger.rotation.x = PI / 2
	outrigger.position = Vector3(2.1, 0.0, 0)
	n.add_child(outrigger)
	for k in 3:
		var paddle := Build.box_mesh(Vector3(0.18, 0.03, 1.5), WOOD.lightened(0.1))
		paddle.rotation.y = 1.2 + k * 0.2
		paddle.position = Vector3(0, 0.3, -1.6 + k * 1.6)
		n.add_child(paddle)
	return n


# --- The military island -----------------------------------------------------------------

## About 110 m across: a flat island of rock and scrub. A concrete bunker set
## into a grassy mound, gun slits and a steel door; sandbag walls and tank
## traps along the beach; a watchtower; a radio mast with dishes; a jetty
## on the south shore with the weapons store at its head: a prefab hut with
## an awning, a counter, racks behind it, a painted sign.
static func military(seed_val: int = 6307) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var n := Node3D.new()
	n.name = "MilitaryIsland"
	var profile := [Vector2(0, 3.2), Vector2(18, 3.4), Vector2(30, 3.0), Vector2(40, 2.4), Vector2(48, 1.2),
		Vector2(53, 0.3), Vector2(57, -0.8), Vector2(66, -3.0), Vector2(84, -7.0), Vector2(100, -10.0)]
	n.add_child(terrain(profile, rng, 0.14, Color(0.42, 0.5, 0.3), true))
	var bunker := _bunker()
	bunker.position = Vector3(-8, 3.2, -10)
	n.add_child(bunker)
	var tower := _watchtower()
	tower.position = Vector3(26, _profile_height(profile, 30.0), -14)
	n.add_child(tower)
	var mast := _radio_mast()
	mast.position = Vector3(-22, 3.3, 14)
	n.add_child(mast)
	# the jetty runs out from the south beach, the store at its head
	var jetty := Node3D.new()
	jetty.name = "Jetty"
	jetty.position = Vector3(6, 0, 44)
	n.add_child(jetty)
	for k in 10:
		var plank := Build.box_mesh(Vector3(3.0, 0.15, 2.0), WOOD)
		plank.position = Vector3(0, 1.4, k * 2.0)
		jetty.add_child(plank)
		for sx in [-1.4, 1.4]:
			var pile := Build.cylinder_mesh(0.16, 6.0, WOOD_DARK, 6)
			pile.position = Vector3(sx, -1.6, k * 2.0)
			jetty.add_child(pile)
	jetty.add_child(Build.static_collider(Vector3(3.0, 0.3, 20.0), Vector3(0, 1.35, 9.0), "JettyFloor"))
	var store := weapons_store()
	store.position = Vector3(6, _profile_height(profile, 40.0), 37)
	store.rotation.y = 0.0
	n.add_child(store)
	# sandbag walls and tank traps along the beach
	for k in 7:
		var a := -2.3 + k * 0.35
		var rr := 47.0
		var bags := sandbag_wall(4.0, rng)
		bags.position = Vector3(sin(a) * rr, _profile_height(profile, rr), cos(a) * rr)
		bags.rotation.y = a
		n.add_child(bags)
	for k in 12:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(51.0, 56.0)
		var trap := tank_trap()
		trap.position = Vector3(cos(a) * rr, _profile_height(profile, rr), sin(a) * rr)
		trap.rotation.y = rng.randf() * TAU
		n.add_child(trap)
	# barbed wire on posts in front of the bunker
	for k in 8:
		var a := -1.5 + k * 0.2
		var post := Build.cylinder_mesh(0.04, 1.2, WOOD_DARK, 5)
		post.position = Vector3(-8 + sin(a) * 14.0, 3.8, -10 + cos(a) * 14.0)
		n.add_child(post)
		if k > 0:
			var pa := -1.5 + (k - 1) * 0.2
			for h in [3.6, 3.95, 4.3]:
				var wire := Build.cylinder_mesh(0.012, 1.0, Color(0.4, 0.4, 0.4), 4)
				Build.stretch_between(wire, Vector3(-8 + sin(pa) * 14.0, h, -10 + cos(pa) * 14.0), Vector3(-8 + sin(a) * 14.0, h, -10 + cos(a) * 14.0))
				n.add_child(wire)
	for i in 30:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(8.0, 44.0)
		var b := bush(rng.randf_range(0.4, 0.9), OLIVE, rng)
		b.position = Vector3(cos(a) * rr, _profile_height(profile, rr), sin(a) * rr)
		n.add_child(b)
	for i in 16:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(54.0, 62.0)
		var b := boulder(rng.randf_range(1.2, 3.0), rng)
		b.position = Vector3(cos(a) * rr, _profile_height(profile, rr) - 0.4, sin(a) * rr)
		n.add_child(b)
	return n


## The bunker: a long concrete box half buried in a turf mound, a sloped
## roof slab, gun slits along the front (+z), a steel door down a short
## ramp, and a camouflage net over the top.
static func _bunker() -> Node3D:
	var n := Node3D.new()
	n.name = "Bunker"
	var mound := Build.dome_mesh(13.0, 4.5, Color(0.4, 0.5, 0.3), 18)
	mound.scale = Vector3(1.0, 1.0, 0.65)
	mound.position = Vector3(0, -0.6, -2.0)
	n.add_child(mound)
	var body := Build.box_mesh(Vector3(14.0, 3.6, 7.0), CONCRETE)
	body.position = Vector3(0, 1.4, 0)
	n.add_child(body)
	var slab := Build.box_mesh(Vector3(15.0, 0.6, 8.0), CONCRETE.darkened(0.08))
	slab.position = Vector3(0, 3.45, 0)
	slab.rotation.x = 0.06
	n.add_child(slab)
	for k in 4:
		var slit := Build.box_mesh(Vector3(1.8, 0.35, 0.2), Color(0.08, 0.08, 0.08))
		slit.position = Vector3(-5.0 + k * 3.3, 2.2, 3.52)
		n.add_child(slit)
		var lip := Build.box_mesh(Vector3(2.2, 0.15, 0.6), CONCRETE.darkened(0.15))
		lip.position = Vector3(-5.0 + k * 3.3, 2.5, 3.7)
		n.add_child(lip)
	var door := Build.box_mesh(Vector3(1.5, 2.3, 0.12), Color(0.35, 0.38, 0.32))
	door.position = Vector3(5.4, 1.0, 3.53)
	n.add_child(door)
	for k in 3:
		var bolt := Build.cylinder_mesh(0.05, 0.08, Color(0.25, 0.25, 0.25), 6)
		bolt.rotation.x = PI / 2
		bolt.position = Vector3(5.0, 0.4 + k * 0.7, 3.6)
		n.add_child(bolt)
	var wheel := Build.torus_mesh(0.16, 0.2, Color(0.6, 0.15, 0.1), 12)
	wheel.position = Vector3(5.8, 1.1, 3.62)
	n.add_child(wheel)
	var number := sign_text("B-7", 0.02, Color(0.95, 0.95, 0.9))
	number.position = Vector3(5.4, 2.6, 3.56)
	n.add_child(number)
	var net := Build.box_mesh(Vector3(12.0, 0.05, 6.0), Color(0.32, 0.38, 0.22))
	net.position = Vector3(-1.0, 3.9, 0)
	net.rotation = Vector3(0.08, 0, 0.04)
	n.add_child(net)
	n.add_child(Build.static_collider(Vector3(14.0, 4.0, 7.0), Vector3(0, 1.6, 0), "BunkerCollider"))
	return n


## A timber watchtower on four legs with a ladder, a railed platform and a
## searchlight under a tin roof.
static func _watchtower() -> Node3D:
	var n := Node3D.new()
	n.name = "Watchtower"
	var h := 7.0
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := Build.box_mesh(Vector3(0.22, 1.0, 0.22), WOOD_DARK)
			Build.stretch_between(leg, Vector3(sx * 1.6, 0, sz * 1.6), Vector3(sx * 1.1, h, sz * 1.1))
			n.add_child(leg)
	for k in 3:
		var y := 1.6 + k * 1.8
		for sx in [-1, 1]:
			var brace := Build.box_mesh(Vector3(0.1, 1.0, 0.1), WOOD)
			Build.stretch_between(brace, Vector3(sx * 1.5, y, -1.5), Vector3(sx * 1.4, y + 1.6, 1.4))
			n.add_child(brace)
	var deck := Build.box_mesh(Vector3(3.0, 0.2, 3.0), WOOD)
	deck.position.y = h
	n.add_child(deck)
	for side in 4:
		var rail := Build.box_mesh(Vector3(3.0, 0.9, 0.08), WOOD.darkened(0.1))
		rail.position = Vector3(0, h + 0.55, 1.46)
		var holder := Node3D.new()
		holder.rotation.y = side * PI / 2
		holder.add_child(rail)
		n.add_child(holder)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var post := Build.box_mesh(Vector3(0.12, 2.2, 0.12), WOOD_DARK)
			post.position = Vector3(sx * 1.4, h + 1.1, sz * 1.4)
			n.add_child(post)
	var roof := Build.box_mesh(Vector3(3.6, 0.1, 3.6), Color(0.5, 0.52, 0.5))
	roof.position.y = h + 2.25
	roof.rotation.x = 0.08
	n.add_child(roof)
	var lamp := Build.cylinder_mesh(0.25, 0.4, Color(0.3, 0.32, 0.3), 10)
	lamp.rotation.x = PI / 2
	lamp.position = Vector3(0.8, h + 1.2, 1.2)
	n.add_child(lamp)
	var ladder := Node3D.new()
	ladder.position = Vector3(0, 0, 1.9)
	ladder.rotation.x = -0.12
	n.add_child(ladder)
	for sx in [-0.3, 0.3]:
		var rail := Build.box_mesh(Vector3(0.07, h, 0.07), WOOD_DARK)
		rail.position = Vector3(sx, h * 0.5, 0)
		ladder.add_child(rail)
	for k in 18:
		var rung := Build.box_mesh(Vector3(0.6, 0.05, 0.05), WOOD)
		rung.position = Vector3(0, 0.35 + k * 0.37, 0)
		ladder.add_child(rung)
	return n


## A lattice radio mast with dishes and a red light on top, guy wires down.
static func _radio_mast() -> Node3D:
	var n := Node3D.new()
	n.name = "RadioMast"
	var h := 18.0
	for k in 3:
		var a := TAU * k / 3.0
		var leg := Build.cylinder_mesh(0.05, h, Color(0.75, 0.75, 0.72), 5)
		leg.position = Vector3(cos(a) * 0.35, h * 0.5, sin(a) * 0.35)
		n.add_child(leg)
	for k in 12:
		var y := 0.8 + k * 1.45
		var band := Build.torus_mesh(0.33, 0.37, Color(0.85, 0.25, 0.15) if k % 2 == 0 else Color(0.9, 0.9, 0.88), 8)
		band.position.y = y
		n.add_child(band)
	for k in 2:
		var dish := Build.dome_mesh(0.7, 0.25, Color(0.88, 0.88, 0.86), 12)
		dish.rotation = Vector3(PI / 2, k * 2.2, 0)
		dish.position = Vector3(cos(k * 2.2) * 0.6, 11.0 + k * 3.0, sin(k * 2.2) * 0.6)
		n.add_child(dish)
	var light := Build.sphere_mesh(0.18, Color(1.0, 0.1, 0.1), 8)
	light.material_override = Build.emissive(Color(1.0, 0.12, 0.08), 3.0)
	light.position.y = h + 0.2
	n.add_child(light)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var guy := Build.cylinder_mesh(0.012, 1.0, Color(0.3, 0.3, 0.3), 4)
		Build.stretch_between(guy, Vector3(0, h * 0.8, 0), Vector3(cos(a) * 9.0, 0.2, sin(a) * 9.0))
		n.add_child(guy)
		var peg := Build.box_mesh(Vector3(0.4, 0.3, 0.4), CONCRETE)
		peg.position = Vector3(cos(a) * 9.0, 0.1, sin(a) * 9.0)
		n.add_child(peg)
	return n


## A short wall of stacked sandbags, `length` long along x.
static func sandbag_wall(length: float, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var per := int(length / 0.62)
	for row in 3:
		for i in per - (row % 2):
			var bag := Build.capsule_mesh(0.2, 0.62, Color(0.66, 0.6, 0.45).darkened(rng.randf() * 0.12))
			bag.rotation.z = PI / 2
			bag.scale = Vector3(1.0, 1.0, 0.75)
			bag.position = Vector3(-length * 0.5 + 0.31 + i * 0.62 + (row % 2) * 0.31, 0.18 + row * 0.28, 0)
			n.add_child(bag)
	n.add_child(Build.static_collider(Vector3(length, 0.9, 0.5), Vector3(0, 0.45, 0)))
	return n


## A steel hedgehog: three crossed girders.
static func tank_trap() -> Node3D:
	var n := Node3D.new()
	for k in 3:
		var beam := Build.box_mesh(Vector3(0.14, 1.9, 0.14), Color(0.35, 0.3, 0.27))
		beam.position.y = 0.6
		beam.rotation = [Vector3(0.95, 0, 0), Vector3(0, 0, 0.95), Vector3(0.6, 0.8, -0.7)][k]
		n.add_child(beam)
	return n


## The weapons store at the head of the jetty, front to +z: a corrugated
## prefab hut painted olive, an awning over a serving hatch with a counter,
## gun racks and ammo boxes inside, crates stacked by the door, a painted
## sign on the roof and a flag. The counter is where the store will be run
## from; "Counter" marks it.
static func weapons_store() -> Node3D:
	var n := Node3D.new()
	n.name = "WeaponsStore"
	var w := 7.0
	var d := 5.0
	var h := 3.2
	var floor_box := Build.box_mesh(Vector3(w + 0.6, 0.3, d + 0.6), CONCRETE)
	floor_box.position.y = 0.15
	n.add_child(floor_box)
	# the walls with ribs like corrugated tin, the front open above the counter
	var wall_col := Color(0.4, 0.45, 0.3)
	var back := Build.box_mesh(Vector3(w, h, 0.12), wall_col)
	back.position = Vector3(0, 0.3 + h * 0.5, -d * 0.5)
	n.add_child(back)
	for sx in [-1, 1]:
		var side := Build.box_mesh(Vector3(0.12, h, d), wall_col)
		side.position = Vector3(sx * w * 0.5, 0.3 + h * 0.5, 0)
		n.add_child(side)
	var front_low := Build.box_mesh(Vector3(w, 1.1, 0.12), wall_col)
	front_low.position = Vector3(0, 0.3 + 0.55, d * 0.5)
	n.add_child(front_low)
	var front_high := Build.box_mesh(Vector3(w, 0.7, 0.12), wall_col)
	front_high.position = Vector3(0, 0.3 + h - 0.35, d * 0.5)
	n.add_child(front_high)
	for k in 15:
		var rib := Build.box_mesh(Vector3(0.05, h, 0.16), wall_col.darkened(0.15))
		rib.position = Vector3(-w * 0.5 + 0.25 + k * 0.47, 0.3 + h * 0.5, -d * 0.5)
		n.add_child(rib)
	var roof := Build.box_mesh(Vector3(w + 0.5, 0.12, d + 0.5), Color(0.5, 0.5, 0.48))
	roof.position.y = 0.3 + h + 0.06
	n.add_child(roof)
	# the awning: striped canvas sloping out over the hatch
	for k in 6:
		var strip := Build.box_mesh(Vector3(w / 6.0, 0.04, 1.6), Color(0.75, 0.2, 0.15) if k % 2 == 0 else Color(0.92, 0.88, 0.8))
		strip.position = Vector3(-w * 0.5 + w / 12.0 + k * w / 6.0, 0.3 + h - 0.55, d * 0.5 + 0.75)
		strip.rotation.x = 0.28
		n.add_child(strip)
	for sx in [-1, 1]:
		var pole := Build.cylinder_mesh(0.04, 2.4, Color(0.3, 0.3, 0.3), 6)
		pole.position = Vector3(sx * (w * 0.5 - 0.2), 0.3 + 1.2, d * 0.5 + 1.5)
		n.add_child(pole)
	var counter := Build.box_mesh(Vector3(w - 0.6, 0.1, 0.7), WOOD)
	counter.name = "Counter"
	counter.position = Vector3(0, 0.3 + 1.12, d * 0.5 + 0.05)
	n.add_child(counter)
	# inside: racks of guns on the back wall, ammo boxes, a work bench
	for k in 3:
		var rack := Build.box_mesh(Vector3(1.6, 1.4, 0.12), WOOD_DARK)
		rack.position = Vector3(-2.2 + k * 2.2, 0.3 + 1.6, -d * 0.5 + 0.12)
		n.add_child(rack)
		for g in 3:
			var gun := Props.shotgun()
			if gun != null:
				gun.rotation = Vector3(0, PI / 2, PI / 2 - 0.15)
				gun.position = Vector3(-2.6 + k * 2.2 + g * 0.4, 0.3 + 1.6, -d * 0.5 + 0.25)
				n.add_child(gun)
	for k in 4:
		var box := Build.box_mesh(Vector3(0.6, 0.35, 0.35), OLIVE.darkened(0.1))
		box.position = Vector3(-2.5 + k * 0.7, 0.3 + 0.18 + (k % 2) * 0.35, -0.4)
		n.add_child(box)
		var stencil := Build.box_mesh(Vector3(0.3, 0.08, 0.01), Color(0.95, 0.85, 0.3))
		stencil.position = box.position + Vector3(0, 0.05, 0.18)
		n.add_child(stencil)
	var bench := Build.box_mesh(Vector3(2.0, 0.1, 0.8), WOOD)
	bench.position = Vector3(2.2, 0.3 + 0.95, -0.6)
	n.add_child(bench)
	for k in 5:
		var crate := Props.crate(0.8, Color(0.45, 0.5, 0.3))
		crate.position = Vector3(w * 0.5 + 0.8 + (k % 2) * 0.85, 0.3 + floori(k / 2.0) * 0.8, 1.2 - (k % 3) * 0.9)
		crate.rotation.y = 0.1 * k
		n.add_child(crate)
	# the sign on the roof and a flag on a pole
	var board := Build.box_mesh(Vector3(5.6, 1.0, 0.12), Color(0.18, 0.2, 0.16))
	board.position = Vector3(0, 0.3 + h + 0.7, d * 0.5 - 0.3)
	n.add_child(board)
	var words := sign_text("ARMOURY", 0.028, Color(0.95, 0.8, 0.25))
	words.position = Vector3(0, 0.3 + h + 0.74, d * 0.5 - 0.23)
	n.add_child(words)
	var sub := sign_text("guns  ·  shells  ·  upgrades", 0.011, Color(0.9, 0.9, 0.85))
	sub.position = Vector3(0, 0.3 + h + 0.36, d * 0.5 - 0.23)
	n.add_child(sub)
	var flag_pole := Build.cylinder_mesh(0.05, 5.5, Color(0.8, 0.8, 0.78), 6)
	flag_pole.position = Vector3(-w * 0.5 - 1.2, 2.75, -d * 0.5)
	n.add_child(flag_pole)
	var flag := Build.box_mesh(Vector3(1.4, 0.9, 0.02), Color(0.3, 0.38, 0.2))
	flag.position = Vector3(-w * 0.5 - 1.95, 4.75, -d * 0.5)
	n.add_child(flag)
	var badge := Build.cylinder_mesh(0.22, 0.03, Color(0.95, 0.8, 0.25), 10)
	badge.rotation.x = PI / 2
	badge.position = flag.position + Vector3(0, 0, 0.02)
	n.add_child(badge)
	# walls you can't walk through; the counter you can lean on
	n.add_child(Build.static_collider(Vector3(w, h, 0.2), Vector3(0, 0.3 + h * 0.5, -d * 0.5)))
	for sx in [-1, 1]:
		n.add_child(Build.static_collider(Vector3(0.2, h, d), Vector3(sx * w * 0.5, 0.3 + h * 0.5, 0)))
	n.add_child(Build.static_collider(Vector3(w, 1.2, 0.3), Vector3(0, 0.3 + 0.6, d * 0.5)))
	return n
