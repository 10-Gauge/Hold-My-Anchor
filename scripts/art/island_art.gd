class_name IslandArt
## The three islands out past the salvage grounds. Nothing lying about to pick
## up ashore yet and nothing living: just the places themselves.
##   Palm Key: a desert sandbar with an oasis in the middle and an old jetty.
##   Ember Isle: a smoking volcano; a carved village, a torch-lit stair and a
##     shrine where the islanders used to be.
##   Fort Gannet: an old coastal fort on a cliff-girt rock, with Gannet Arms
##     selling army surplus out of the guardhouse at the head of the jetty.

const DECK := 2.0  # jetties are built level with her deck (Scenery.DECK_Y)


## Puts the finished model `name` under `parent` at `xf`, scaled by `size`;
## false when the model isn't there, so the caller builds its own shape.
static func _piece(parent: Node3D, name: String, xf: Transform3D, size := Vector3.ONE) -> bool:
	var made := Props.custom_model(name)
	if made == null:
		return false
	made.transform = xf
	made.scale = size
	parent.add_child(made)
	return true


static func _h(id: int, x: float, z: float) -> float:
	return SeaAreas.height(id, x, z)


# --- Jetties --------------------------------------------------------------------------

## A plank jetty out from the island to where she ties up: level with her deck,
## on posts down into the sand, with a wider landing at the end for the
## gangplank. `style`: "old" (weathered, a few boards gone), "tribal" (lashed
## logs) or "concrete".
static func jetty(root: Node3D, id: int, style: String) -> void:
	var j := Node3D.new()
	j.name = "Jetty"
	root.add_child(j)
	var body := AreaArt.solid_body(j, "SolidJetty")
	var x0 := SeaAreas.PIER_EDGE
	var x1: float = SeaAreas.PIER_END[id]
	var half := 1.3 if style != "concrete" else 2.4
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 131
	# walkable tops: the landing and the run in
	AreaArt.add_box(body, Vector3(4.2, 0.3, 8.0), Transform3D(Basis(), Vector3(x0 + 2.1, DECK - 0.15, 0)))
	AreaArt.add_box(body, Vector3(x1 - x0, 0.3, half * 2.0), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, DECK - 0.15, 0)))
	match style:
		"concrete":
			var conc := AreaArt.tex_mat("concrete", Color(0.86, 0.85, 0.82), 0.25)
			AreaArt.block(j, Vector3(4.2, 0.6, 8.0), Transform3D(Basis(), Vector3(x0 + 2.1, DECK - 0.3, 0)), conc)
			AreaArt.block(j, Vector3(x1 - x0, 0.6, half * 2.0), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, DECK - 0.3, 0)), conc)
			# square piers down to the bottom, barnacled at the waterline
			var x := x0 + 1.2
			while x < x1 - 1.0:
				for sz in [-1.0, 1.0]:
					var z: float = sz * (half - 0.45) if x > x0 + 4.2 else sz * 3.4
					var bed := _h(id, x, z)
					var tall := DECK - 0.6 - bed + 0.5
					AreaArt.block(j, Vector3(0.7, tall, 0.7), Transform3D(Basis(), Vector3(x, bed - 0.5 + tall * 0.5, z)), conc)
					var weed := AreaArt.block(j, Vector3(0.74, 1.4, 0.74), Transform3D(Basis(), Vector3(x, SeaAreas.SEA_Y - 0.4, z)), Build.mat(Color(0.18, 0.24, 0.16), 0.95))
					weed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				x += 5.5
			# kerb, bollards and a rusty rail along the south side
			var rust := AreaArt.tex_mat("rust", Color(0.75, 0.55, 0.45), 0.8, 0.7, 0.3)
			for z in [-3.6, 3.6]:
				if _piece(j, "isl_bollard", Transform3D(Basis(Vector3.UP, PI if z > 0 else 0.0), Vector3(x0 + 1.0, DECK, z))):
					continue
				var bollard := ArtKit.lathe(PackedVector2Array([Vector2(0.2, 0), Vector2(0.2, 0.42), Vector2(0.27, 0.48), Vector2(0.27, 0.56), Vector2(0.0, 0.58)]), rust, 14)
				bollard.position = Vector3(x0 + 1.0, DECK, z)
				j.add_child(bollard)
			var x2 := x0 + 4.6
			while x2 < x1 - 1.0:
				var post := AreaArt.block(j, Vector3(0.06, 1.0, 0.06), Transform3D(Basis(), Vector3(x2, DECK + 0.5, -half + 0.1)), rust)
				post.name = "Rail"
				x2 += 2.0
			var rail := ArtKit.tube(PackedVector3Array([Vector3(x0 + 4.6, DECK + 1.0, -half + 0.1), Vector3(x1 - 1.4, DECK + 1.0, -half + 0.1)]), PackedFloat32Array([0.035, 0.035]), rust, 6)
			j.add_child(rail)
			AreaArt.add_box(body, Vector3(x1 - x0 - 5.0, 1.1, 0.1), Transform3D(Basis(), Vector3((x0 + 4.6 + x1) * 0.5, DECK + 0.55, -half + 0.1)))
			Props.shell_swap(j, j, "shell_jetty_%d" % id)
			return
		"tribal":
			var log_mat := AreaArt.tex_mat("wood", Color(0.62, 0.5, 0.38), 0.9)
			# logs laid across, lashed down to two long bearers
			var x := x0
			while x < x1:
				var r := rng.randf_range(0.13, 0.17)
				var wob := rng.randf_range(-0.05, 0.05)
				if _piece(j, "isl_log", Transform3D(Basis(Vector3.UP, wob / (half * 2.0 + 0.3)), Vector3(x + wob * 0.5, DECK - r, 0)), Vector3(r / 0.15, r / 0.15, half * 2.0 + 0.3)):
					x += r * 2.05
					continue
				var lg := ArtKit.tube(PackedVector3Array([Vector3(x, DECK - r, -half - 0.15), Vector3(x + rng.randf_range(-0.05, 0.05), DECK - r, half + 0.15)]), PackedFloat32Array([r, r * 0.92]), log_mat, 8)
				j.add_child(lg)
				x += r * 2.05
			for sz in [-1.0, 1.0]:
				if not _piece(j, "isl_log", Transform3D(Basis(Vector3.UP, PI / 2), Vector3((x0 + x1) * 0.5, DECK - 0.42, sz * (half - 0.3))), Vector3(0.16 / 0.15, 0.16 / 0.15, x1 - x0)):
					var bearer := ArtKit.tube(PackedVector3Array([Vector3(x0, DECK - 0.42, sz * (half - 0.3)), Vector3(x1, DECK - 0.42, sz * (half - 0.3))]), PackedFloat32Array([0.16, 0.16]), log_mat, 8)
					j.add_child(bearer)
			var landing_x := x0
			while landing_x < x0 + 4.0:
				if not _piece(j, "isl_log", Transform3D(Basis(), Vector3(landing_x, DECK - 0.15, 0.0)), Vector3(1, 1, 8.0)):
					var lg2 := ArtKit.tube(PackedVector3Array([Vector3(landing_x, DECK - 0.15, -4.0), Vector3(landing_x, DECK - 0.15, 4.0)]), PackedFloat32Array([0.15, 0.15]), log_mat, 8)
					j.add_child(lg2)
				landing_x += 0.31
			_posts(j, id, x0, x1, half, log_mat, 0.17, rng, true)
			return
	# a weathered plank jetty
	var plank := AreaArt.tex_mat("wood", Color(0.86, 0.8, 0.72), 0.7)
	var x := x0
	var missing_left := 0
	while x < x1:
		var w := 0.24
		var gone := x > x0 + 6.0 and x < x1 - 3.0 and missing_left <= 0 and rng.randf() < 0.05
		if gone:
			missing_left = 6
		else:
			missing_left -= 1
			var len := half * 2.0 if x > x0 + 4.2 else 8.0
			var bl := len + rng.randf_range(-0.15, 0.1)
			var bxf := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.025, 0.025)), Vector3(x + w * 0.5, DECK - 0.04 + rng.randf_range(-0.015, 0.01), rng.randf_range(-0.05, 0.05)))
			if not _piece(j, "isl_board", bxf.translated_local(Vector3(0, 0.035, 0)), Vector3(1, 1, bl)):
				var b := AreaArt.block(j, Vector3(w, 0.07, bl), bxf, plank)
				b.material_override = plank
		x += w + 0.035
	for sz in [-1.0, 1.0]:
		AreaArt.block(j, Vector3(x1 - x0, 0.22, 0.14), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, DECK - 0.2, sz * (half - 0.25))), plank)
	_posts(j, id, x0, x1, half, AreaArt.tex_mat("wood", Color(0.55, 0.47, 0.38), 0.7), 0.12, rng, false)
	# a sagging rope rail on bollard posts along one side
	var rope_mat := Build.mat(Color(0.72, 0.6, 0.42), 0.9)
	var last := Vector3.ZERO
	var px := x0 + 5.0
	while px < x1 - 2.0:
		var top := Vector3(px, DECK + 0.95, half - 0.1)
		if last != Vector3.ZERO:
			var mid := (last + top) * 0.5 - Vector3(0, 0.22, 0)
			j.add_child(ArtKit.tube(PackedVector3Array([last, last.lerp(mid, 0.5) - Vector3(0, 0.06, 0), mid, mid.lerp(top, 0.5) - Vector3(0, 0.06, 0), top]), PackedFloat32Array([0.025, 0.025, 0.025, 0.025, 0.025]), rope_mat, 5))
		last = top
		px += 4.0
	Props.shell_swap(j, j, "shell_jetty_%d" % id)


static func _posts(j: Node3D, id: int, x0: float, x1: float, half: float, mat: Material, r: float, rng: RandomNumberGenerator, carved: bool) -> void:
	var x := x0 + 0.6
	while x < x1:
		for sz in [-1.0, 1.0]:
			var z: float = sz * (half - 0.1) if x > x0 + 4.2 else sz * 3.85
			var bed := _h(id, x, z)
			if bed > DECK - 0.3:
				continue
			var top := DECK + (0.6 if carved else 0.15) + rng.randf_range(-0.05, 0.1)
			var lean := Vector2(rng.randf_range(-0.06, 0.06), rng.randf_range(-0.06, 0.06))
			var reach := top - bed + 0.4
			if _piece(j, "isl_post_carved" if carved else "isl_post", Transform3D(Basis(Vector3.UP, x * 1.7), Vector3(x + lean.x, top, z + lean.y)), Vector3(r / (0.17 if carved else 0.12), maxf(1.0, reach / 6.0), r / (0.17 if carved else 0.12))):
				continue
			var p := ArtKit.tube(PackedVector3Array([Vector3(x, bed - 0.4, z), Vector3(x + rng.randf_range(-0.06, 0.06), top, z + rng.randf_range(-0.06, 0.06))]), PackedFloat32Array([r * 1.1, r]), mat, 7)
			j.add_child(p)
			if carved:
				# a painted band round the top of each post
				var band := MeshInstance3D.new()
				band.mesh = ArtKit.lathe_mesh(PackedVector2Array([Vector2(r + 0.012, 0), Vector2(r + 0.012, 0.12)]), 10)
				band.material_override = Build.mat(Color(0.7, 0.16, 0.1), 0.8)
				band.position = Vector3(x, top - 0.25, z)
				j.add_child(band)
		x += 3.0


# --- Palm Key -------------------------------------------------------------------------

static func palm_key(root: Node3D) -> void:
	var id := 7
	jetty(root, id, "old")
	var dress := Node3D.new()
	dress.name = "Dressing"
	root.add_child(dress)
	var solid := AreaArt.solid_body(dress, "SolidTrees")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7007
	# palms: thick round the spring, a ragged line along the top of the beach
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < 46 and tries < 3000:
		tries += 1
		var p := SeaAreas.PALM_C + Vector2(rng.randf_range(-80, 80), rng.randf_range(-64, 64))
		var h := _h(id, p.x, p.y)
		var oasis := p.distance_to(SeaAreas.OASIS)
		var keep := false
		if oasis < 26.0 and h > SeaAreas.POND_Y + 0.25:
			keep = rng.randf() < 0.9
		elif h > 2.3 and h < 4.2:
			keep = rng.randf() < 0.22
		elif h >= 4.2:
			keep = rng.randf() < 0.03
		if not keep or (p.x < 64.0 and absf(p.y) < 5.0):
			continue
		if placed.any(func(o: Vector2) -> bool: return o.distance_to(p) < 3.2):
			continue
		placed.append(p)
		# beach palms lean out to sea, oasis ones in towards the water
		var out := (p - SeaAreas.PALM_C).normalized() if oasis > 26.0 else (SeaAreas.OASIS - p).normalized()
		var yaw := atan2(-out.y, out.x) + rng.randf_range(-0.5, 0.5)
		dress.add_child(ArtKit.palm(rng.randi(), Vector3(p.x, h - 0.15, p.y), yaw, rng.randf_range(0.85, 1.15), solid))
	_oasis(dress, id, rng)
	# dune grass, dry and sparse
	var dune_grass := ArtKit.tuft_mesh(71, 0.7, Color(0.66, 0.6, 0.36), 12)
	AreaArt.scatter(dress, id, dune_grass, ArtKit.leaf_material(), 420, Rect2(20, -30, 160, 140), Vector2(0.7, 1.3), 711,
		func(x: float, z: float, y: float) -> bool: return y > 3.0 and Vector2(x, z).distance_to(SeaAreas.OASIS) > 20.0 and not (x < 64.0 and absf(z) < 4.0))
	# a line of dried weed along the high-water mark
	var wrack := ArtKit.tuft_mesh(72, 0.18, Color(0.24, 0.22, 0.12), 9)
	AreaArt.scatter(dress, id, wrack, ArtKit.leaf_material(), 260, Rect2(20, -30, 160, 140), Vector2(0.8, 1.6), 712,
		func(_x: float, _z: float, y: float) -> bool: return y > 1.5 and y < 1.9, 0.0, 0.5)
	# driftwood bleached white, and a rowboat that never got relaunched
	var drift := AreaArt.tex_mat("wood", Color(0.95, 0.92, 0.86), 0.6)
	for k in 9:
		var a := rng.randf() * TAU
		var p := SeaAreas.PALM_C + Vector2(cos(a) * SeaAreas.PALM_R.x * 0.86, sin(a) * SeaAreas.PALM_R.y * 0.86)
		if p.x < 64.0 and absf(p.y) < 6.0:
			continue
		var h := _h(id, p.x, p.y)
		_driftwood(dress, Vector3(p.x, h, p.y), rng, drift)
	var boat := Props.rowboat(Color(0.35, 0.5, 0.55))
	var bp := Vector2(72.0, -12.0)
	boat.position = Vector3(bp.x, _h(id, bp.x, bp.y) - 0.25, bp.y)
	boat.rotation = Vector3(0.12, 0.9, 0.3)
	dress.add_child(boat)
	# a rocky point on the far side
	var stone := AreaArt.rock_material("cliff", Color(0.95, 0.88, 0.78))
	for k in 16:
		var a := lerpf(-0.6, 0.5, rng.randf())
		var d := rng.randf_range(0.82, 1.08)
		var p := SeaAreas.PALM_C + Vector2(cos(a) * SeaAreas.PALM_R.x * d, sin(a) * SeaAreas.PALM_R.y * d)
		var sz := rng.randf_range(1.2, 4.0)
		AreaArt.boulder(dress, Vector3(p.x, _h(id, p.x, p.y) - sz * 0.25, p.y), Vector3(sz * 1.3, sz * 0.8, sz), rng.randi(), stone, solid)
	# the sign at the head of the jetty
	var sign := ArtKit.sign_board("PALM KEY\npop. 0", 1.6, 0.8, Color(0.85, 0.75, 0.6), Color(0.2, 0.12, 0.08), 1.1, 72)
	sign.position = Vector3(56.5, _h(id, 56.5, 3.2), 3.2)
	sign.rotation = Vector3(0.0, -PI / 2 + 0.25, 0.06)
	dress.add_child(sign)
	SeafloorArt.coral_garden(root, id, Rect2(10, -60, 190, 200), 140, 7101,
		func(x: float, z: float, y: float) -> bool: return y < -1.4 and y > -9.0 and not (x < 60.0 and absf(z) < 8.0) and Vector2(x, z).distance_to(Vector2.ZERO) > 14.0)


static func _oasis(dress: Node3D, id: int, rng: RandomNumberGenerator) -> void:
	var o := SeaAreas.OASIS
	var pond := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 11.0
	disc.bottom_radius = 11.0
	disc.height = 0.02
	disc.radial_segments = 48
	pond.mesh = disc
	pond.material_override = Build.shader_mat("res://shaders/pond.gdshader")
	pond.position = Vector3(o.x, SeaAreas.POND_Y, o.y)
	pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dress.add_child(pond)
	# reeds round the water, ferns and leafy bushes behind them
	var reed := ArtKit.tuft_mesh(73, 1.3, Color(0.42, 0.55, 0.2), 18)
	AreaArt.scatter(dress, id, reed, ArtKit.leaf_material(), 120, Rect2(o.x - 16, o.y - 16, 32, 32), Vector2(0.8, 1.3), 731,
		func(_x: float, _z: float, y: float) -> bool: return y > SeaAreas.POND_Y - 0.15 and y < SeaAreas.POND_Y + 0.5)
	var grass := ArtKit.tuft_mesh(74, 0.45, Color(0.35, 0.5, 0.18), 16)
	AreaArt.scatter(dress, id, grass, ArtKit.leaf_material(), 380, Rect2(o.x - 30, o.y - 30, 60, 60), Vector2(0.8, 1.4), 741,
		func(x: float, z: float, y: float) -> bool: return y > SeaAreas.POND_Y + 0.1 and Vector2(x, z).distance_to(o) < 24.0 + SeaAreas._n(76, x, z, 0.08) * 6.0)
	var bush := ArtKit.bush_mesh(75, 1.3, Color(0.2, 0.4, 0.12))
	AreaArt.scatter(dress, id, bush, ArtKit.leaf_material(), 40, Rect2(o.x - 24, o.y - 24, 48, 48), Vector2(0.7, 1.5), 751,
		func(x: float, z: float, y: float) -> bool: return y > SeaAreas.POND_Y + 0.4 and Vector2(x, z).distance_to(o) > 9.0 and Vector2(x, z).distance_to(o) < 22.0)
	for k in 10:
		var a := TAU * k / 10.0 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(9.0, 13.0)
		var p := o + Vector2(cos(a), sin(a)) * r
		var fern := Kit.make(Props.PH + "fern_02/fern_02.gltf", rng.randf_range(1.0, 1.6), Kit.HEIGHT)
		fern.position = Vector3(p.x, _h(id, p.x, p.y) - 0.05, p.y)
		fern.rotation.y = rng.randf() * TAU
		dress.add_child(fern)
	var stone := AreaArt.rock_material("stone", Color(0.85, 0.8, 0.72))
	for k in 7:
		var a := rng.randf() * TAU
		var p := o + Vector2(cos(a), sin(a)) * rng.randf_range(8.5, 10.5)
		AreaArt.boulder(dress, Vector3(p.x, _h(id, p.x, p.y) - 0.2, p.y), Vector3(1.2, 0.7, 1.0) * rng.randf_range(0.8, 1.6), rng.randi(), stone)


static func _driftwood(parent: Node3D, at: Vector3, rng: RandomNumberGenerator, mat: Material) -> void:
	var len := rng.randf_range(2.5, 5.5)
	var yaw := rng.randf() * TAU
	if _piece(parent, "isl_driftwood_%d" % (int(yaw * 7.0) % 3 + 1), Transform3D(Basis(Vector3.UP, -yaw), at), Vector3.ONE * len / 4.0):
		# the same draws the branches would take, so what follows lands as before
		for b in rng.randi_range(1, 2):
			rng.randi_range(1, 3)
		return
	var d := Vector3(cos(yaw), 0, sin(yaw))
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	for i in 6:
		var t := i / 5.0
		pts.append(at + d * (t - 0.5) * len + Vector3(0, 0.12 + sin(t * 3.0) * 0.05, 0) + Vector3(-d.z, 0, d.x) * sin(t * 4.0 + yaw) * 0.25)
		rs.append(lerpf(0.2, 0.09, t) * len / 4.0)
	parent.add_child(ArtKit.tube(pts, rs, mat, 7))
	# a broken-off branch or two
	for b in rng.randi_range(1, 2):
		var from := pts[rng.randi_range(1, 3)]
		var dir := Vector3(-d.z, 0.4, d.x) * (1.0 if b == 0 else -1.0) + d * 0.3
		parent.add_child(ArtKit.tube(PackedVector3Array([from, from + dir * 0.9]), PackedFloat32Array([0.06, 0.03]), mat, 5))


# --- Ember Isle -----------------------------------------------------------------------

static func ember_isle(root: Node3D) -> void:
	var id := 8
	jetty(root, id, "tribal")
	var dress := Node3D.new()
	dress.name = "Dressing"
	root.add_child(dress)
	var solid := AreaArt.solid_body(dress, "SolidVillage")
	var rng := RandomNumberGenerator.new()
	rng.seed = 8008
	_volcano_top(dress)
	_village(dress, id, solid, rng)
	_stair(dress, id, solid, rng)
	_shrine(dress, id, solid, rng)
	# the gate at the head of the jetty: two big carved posts and a lintel
	var gx: float = SeaAreas.PIER_END[id] + 1.5
	for sz in [-1.0, 1.0]:
		var t := Tiki.totem(rng.randi(), 3, 1.25)
		t.position = Vector3(gx, _h(id, gx, sz * 2.4) - 0.2, sz * 2.4)
		t.rotation.y = -PI / 2
		dress.add_child(t)
		AreaArt.add_box(solid, Vector3(1.0, 5.0, 1.0), Transform3D(Basis(), t.position + Vector3(0, 2.5, 0)))
	var lintel := Tiki.lintel(5.6)
	lintel.position = Vector3(gx, _h(id, gx, 0.0) + 4.9, 0.0)
	lintel.rotation.y = -PI / 2
	dress.add_child(lintel)
	# jungle: palms and broad-leaved scrub up the lower slopes
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < 70 and tries < 4000:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(80.0, 146.0)
		var p := SeaAreas.EMBER_C + Vector2(cos(a), sin(a)) * r
		var h := _h(id, p.x, p.y)
		if h < 2.6 or h > 30.0 or SeaAreas.slope(id, p.x, p.y) > 0.8:
			continue
		if p.distance_to(SeaAreas.VILLAGE) < 17.0 or SeaAreas.stair_at(p).y < 4.0 or p.distance_to(SeaAreas.SHRINE) < 12.0:
			continue
		if p.x < SeaAreas.PIER_END[id] + 8.0 and absf(p.y) < 5.0:
			continue
		if placed.any(func(o: Vector2) -> bool: return o.distance_to(p) < 3.5):
			continue
		placed.append(p)
		var out := (p - SeaAreas.EMBER_C).normalized()
		dress.add_child(ArtKit.palm(rng.randi(), Vector3(p.x, h - 0.15, p.y), atan2(-out.y, out.x) + rng.randf_range(-0.7, 0.7), rng.randf_range(0.9, 1.25), solid))
	var leafy := ArtKit.bush_mesh(81, 1.6, Color(0.16, 0.36, 0.12))
	AreaArt.scatter(dress, id, leafy, ArtKit.leaf_material(), 700, Rect2(30, -120, 320, 320), Vector2(0.7, 1.8), 811,
		func(x: float, z: float, y: float) -> bool: return y > 3.0 and y < 42.0 and _jungle_ok(id, x, z))
	var fern_mesh := ArtKit.bush_mesh(82, 0.9, Color(0.22, 0.45, 0.16))
	AreaArt.scatter(dress, id, fern_mesh, ArtKit.leaf_material(), 600, Rect2(30, -120, 320, 320), Vector2(0.6, 1.2), 821,
		func(x: float, z: float, y: float) -> bool: return y > 2.8 and y < 30.0 and _jungle_ok(id, x, z))
	# black boulders along the shore, lumps of old lava up the slopes
	var basalt := AreaArt.rock_material("stone", Color(0.5, 0.47, 0.46))
	for k in 46:
		var a := rng.randf() * TAU
		var r := rng.randf_range(128.0, 156.0) if k < 30 else rng.randf_range(40.0, 110.0)
		var p := SeaAreas.EMBER_C + Vector2(cos(a), sin(a)) * r
		if p.distance_to(SeaAreas.VILLAGE) < 18.0 or (p.x < 60.0 and absf(p.y) < 6.0) or SeaAreas.stair_at(p).y < 4.0:
			continue
		var sz := rng.randf_range(1.0, 3.6)
		AreaArt.boulder(dress, Vector3(p.x, _h(id, p.x, p.y) - sz * 0.25, p.y), Vector3(sz * 1.2, sz * 0.8, sz), rng.randi(), basalt, solid if r > 120.0 else null)
	# old lava flows down the cone: ridges of black rock with clinker strewn
	# along them
	var flow := AreaArt.rock_material("stone", Color(0.22, 0.2, 0.2))
	for f in 7:
		var a := rng.randf() * TAU
		var r := 30.0
		while r < 120.0:
			var p := SeaAreas.EMBER_C + Vector2(cos(a), sin(a)) * r
			var y := _h(id, p.x, p.y)
			if y < 6.0 or p.distance_to(SeaAreas.VILLAGE) < 26.0 or SeaAreas.stair_at(p).y < 6.0:
				break
			var sz := rng.randf_range(2.2, 4.2) * (1.2 - r / 160.0)
			AreaArt.boulder(dress, Vector3(p.x, y - sz * 0.35, p.y), Vector3(sz * 1.4, sz * 0.6, sz * 2.2), rng.randi(), flow, solid if sz > 2.6 else null)
			a += rng.randf_range(-0.05, 0.05)
			r += sz * 1.1
	# outrigger canoes pulled up on the black sand
	for k in 3:
		var cp := Vector2(50.0 + k * 3.2, 9.0 + k * 2.2)
		var canoe := Tiki.canoe(rng.randi())
		canoe.position = Vector3(cp.x, _h(id, cp.x, cp.y) + 0.05, cp.y)
		canoe.rotation.y = 1.2 + k * 0.15
		dress.add_child(canoe)
	SeafloorArt.coral_garden(root, id, Rect2(-20, -150, 400, 380), 90, 8101,
		func(x: float, z: float, y: float) -> bool: return y < -1.6 and y > -10.0 and Vector2(x, z).length() > 16.0)


static func _jungle_ok(id: int, x: float, z: float) -> bool:
	var p := Vector2(x, z)
	if p.distance_to(SeaAreas.VILLAGE) < 16.0 or SeaAreas.stair_at(p).y < 3.2 or p.distance_to(SeaAreas.SHRINE) < 10.0:
		return false
	if x < SeaAreas.PIER_END[id] + 6.0 and absf(z) < 4.0:
		return false
	return SeaAreas.slope(id, x, z) < 0.9


## The crater: a lake of lava glowing up into a column of smoke, and steam
## from vents down the cone.
static func _volcano_top(dress: Node3D) -> void:
	var c := SeaAreas.EMBER_C
	var lava := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 21.0
	disc.bottom_radius = 21.0
	disc.height = 0.1
	disc.radial_segments = 40
	lava.mesh = disc
	lava.material_override = Build.shader_mat("res://shaders/lava.gdshader")
	lava.position = Vector3(c.x, SeaAreas.LAVA_Y, c.y)
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dress.add_child(lava)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.45, 0.15)
	glow.light_energy = 6.0
	glow.omni_range = 45.0
	glow.position = Vector3(c.x, SeaAreas.LAVA_Y + 6.0, c.y)
	dress.add_child(glow)
	dress.add_child(_plume(Vector3(c.x, SeaAreas.LAVA_Y + 4.0, c.y), 14.0, 80, 14.0))
	for k in 4:
		var a := 0.8 + k * 1.6
		var p := c + Vector2(cos(a), sin(a)) * (34.0 + k * 9.0)
		dress.add_child(_plume(Vector3(p.x, SeaAreas.height(8, p.x, p.y) + 0.5, p.y), 2.5, 16, 4.0, true))


## A column of smoke (or steam) `width` across, rising for `life` seconds.
static func _plume(at: Vector3, width: float, amount: int, life: float, steam := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = width * 0.4
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = 2.0 if not steam else 1.0
	p.initial_velocity_max = 4.5 if not steam else 2.0
	p.gravity = Vector3(1.2, 0.6, 0.3)
	p.damping_min = 0.1
	p.damping_max = 0.3
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.4
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(1.0, 1.6))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	if steam:
		g.colors = PackedColorArray([Color(0.95, 0.95, 0.95, 0.0), Color(0.95, 0.95, 0.95, 0.35), Color(1, 1, 1, 0.0)])
	else:
		g.colors = PackedColorArray([Color(0.35, 0.22, 0.16, 0.0), Color(0.4, 0.38, 0.37, 0.6), Color(0.7, 0.7, 0.72, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(width, width)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var tg := Gradient.new()
	tg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	tg.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	tex.gradient = tg
	m.albedo_texture = tex
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## The village in its clearing: thatched huts round a fire pit, carved posts,
## drums, torches.
static func _village(dress: Node3D, id: int, solid: StaticBody3D, rng: RandomNumberGenerator) -> void:
	var v := SeaAreas.VILLAGE
	var ground := _h(id, v.x, v.y)
	# the fire pit in the middle
	var pit := Kit.make(Props.PH + "stone_fire_pit/stone_fire_pit.gltf", 1.6, Kit.WIDTH)
	pit.position = Vector3(v.x, ground, v.y)
	dress.add_child(pit)
	var fire := ArtKit.flame(0.9, true)
	fire.position = Vector3(v.x, ground + 0.2, v.y)
	dress.add_child(fire)
	# huts in a ring, doors to the fire
	for k in 5:
		var a := -0.3 + k * TAU / 5.0
		var p := v + Vector2(cos(a), sin(a)) * 11.5
		var hut := Tiki.hut(rng.randi(), k % 2 == 0)
		hut.position = Vector3(p.x, _h(id, p.x, p.y) - 0.05, p.y)
		var to := v - p
		hut.rotation.y = atan2(to.x, to.y)
		dress.add_child(hut)
		AreaArt.add_box(solid, Vector3(3.6, 3.0, 3.6), Transform3D(Basis(Vector3.UP, hut.rotation.y), hut.position + Vector3(0, 1.8, 0)).translated_local(Vector3(0, 0, -0.6)))
	# carved posts between the huts, and drums by the fire
	for k in 5:
		var a := -0.3 + (k + 0.5) * TAU / 5.0
		var p := v + Vector2(cos(a), sin(a)) * 9.0
		var t := Tiki.totem(rng.randi(), rng.randi_range(2, 3), 0.8)
		t.position = Vector3(p.x, _h(id, p.x, p.y) - 0.1, p.y)
		var to := v - p
		t.rotation.y = atan2(to.x, to.y)
		dress.add_child(t)
		AreaArt.add_box(solid, Vector3(0.7, 3.0, 0.7), Transform3D(Basis(), t.position + Vector3(0, 1.5, 0)))
	for k in 3:
		var a := 2.0 + k * 0.5
		var p := v + Vector2(cos(a), sin(a)) * 3.4
		var drum := Tiki.drum(0.32 + k * 0.08, 0.6 + k * 0.25)
		drum.position = Vector3(p.x, _h(id, p.x, p.y), p.y)
		dress.add_child(drum)
	for k in 8:
		var a := k * TAU / 8.0 + 0.2
		var p := v + Vector2(cos(a), sin(a)) * 15.5
		dress.add_child(_torch(Vector3(p.x, _h(id, p.x, p.y), p.y), k % 3 == 0))


static func _torch(at: Vector3, light: bool) -> Node3D:
	var t := Node3D.new()
	t.position = at
	if _piece(t, "isl_torch", Transform3D()):
		var lit := ArtKit.flame(0.45, light)
		lit.position.y = 2.15
		t.add_child(lit)
		return t
	var pole := ArtKit.tube(PackedVector3Array([Vector3(0, -0.3, 0), Vector3(0, 1.9, 0)]), PackedFloat32Array([0.05, 0.045]), AreaArt.tex_mat("wood", Color(0.6, 0.5, 0.35), 1.2), 6)
	t.add_child(pole)
	var cup := ArtKit.lathe(PackedVector2Array([Vector2(0.06, 0), Vector2(0.14, 0.22), Vector2(0.16, 0.3), Vector2(0.0, 0.3)]), AreaArt.tex_mat("thatch", Color(0.8, 0.7, 0.5), 2.0), 8)
	cup.position.y = 1.85
	t.add_child(cup)
	var f := ArtKit.flame(0.45, light)
	f.position.y = 2.15
	t.add_child(f)
	return t


## Stone steps up from the village to the shrine, torches up both sides.
static func _stair(dress: Node3D, id: int, solid: StaticBody3D, rng: RandomNumberGenerator) -> void:
	var stone := AreaArt.rock_material("stone", Color(0.62, 0.58, 0.55))
	var path := SeaAreas.STAIR_PATH
	var run := 0.0
	var torch_at := 4.0
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var yaw := atan2(dir.x, dir.y)
		var steps := int(len / 0.62)
		for s in steps:
			var p := a + dir * (s + 0.5) * (len / steps)
			var h := SeaAreas.stair_at(p).x
			var turn := yaw + rng.randf_range(-0.02, 0.02)
			if _piece(dress, "isl_step", Transform3D(Basis(Vector3.UP, turn), Vector3(p.x, h - 0.12 + 0.12, p.y)), Vector3(1, 1, len / steps + 0.06)):
				continue
			var slab := AreaArt.block(dress, Vector3(2.8, 0.34, len / steps + 0.06), Transform3D(Basis(Vector3.UP, yaw).rotated(Vector3.UP, 0.0), Vector3(p.x, h - 0.12, p.y)), stone)
			slab.rotation.y = turn
		# a smooth ramp under the steps for the feet
		var ha := SeaAreas.stair_at(a).x
		var hb := SeaAreas.stair_at(b).x
		var mid := (a + b) * 0.5
		var pitch := atan2(hb - ha, len)
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
		AreaArt.add_box(solid, Vector3(2.8, 0.3, sqrt(len * len + (hb - ha) * (hb - ha)) + 0.4), Transform3D(basis, Vector3(mid.x, (ha + hb) * 0.5 - 0.05, mid.y)))
		while torch_at < run + len:
			var p := a + dir * (torch_at - run)
			var side := Vector2(-dir.y, dir.x) * (1.9 if int(torch_at / 6.0) % 2 == 0 else -1.9)
			var tp := p + side
			dress.add_child(_torch(Vector3(tp.x, _h(id, tp.x, tp.y), tp.y), false))
			torch_at += 6.0
		run += len


## The shrine terrace looking out to sea: a ring of carved stones, two braziers,
## and a great stone face.
static func _shrine(dress: Node3D, id: int, solid: StaticBody3D, rng: RandomNumberGenerator) -> void:
	var s := SeaAreas.SHRINE
	var y := SeaAreas.SHRINE_Y
	var flag := AreaArt.rock_material("stone", Color(0.7, 0.66, 0.62))
	for k in 26:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 6.5
		var p := s + Vector2(cos(a), sin(a)) * r
		var fs := Vector3(rng.randf_range(1.0, 1.6), 0.16, rng.randf_range(0.8, 1.4))
		var fxf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, y + 0.02, p.y))
		if _piece(dress, "isl_flagstone", fxf, Vector3(fs.x / 1.3, 1.0, fs.z / 1.1)):
			continue
		var slab := AreaArt.block(dress, fs, fxf, flag)
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var head := Tiki.stone_head()
	head.position = Vector3(s.x + 4.5, y - 0.2, s.y + 0.5)
	head.rotation.y = -PI / 2  # looking west, out over the jetty to sea
	dress.add_child(head)
	AreaArt.add_box(solid, Vector3(3.0, 5.0, 3.0), Transform3D(Basis(), head.position + Vector3(0, 2.5, 0)))
	for k in 6:
		var a := PI * 0.5 + k * PI / 5.0
		var p := s + Vector2(cos(a), sin(a)) * 6.8
		var pillar := Tiki.stone_post(rng.randi())
		pillar.position = Vector3(p.x, _h(id, p.x, p.y) - 0.2, p.y)
		pillar.rotation.y = rng.randf() * TAU
		dress.add_child(pillar)
		AreaArt.add_box(solid, Vector3(0.8, 2.6, 0.8), Transform3D(Basis(), pillar.position + Vector3(0, 1.3, 0)))
	for sz in [-1.0, 1.0]:
		var bp := Vector3(s.x + 2.0, y, s.y + sz * 3.4)
		if not _piece(dress, "isl_brazier", Transform3D(Basis(), bp)):
			var brazier := ArtKit.lathe(PackedVector2Array([Vector2(0.35, 0), Vector2(0.25, 0.6), Vector2(0.3, 0.9), Vector2(0.55, 1.1), Vector2(0.5, 1.2), Vector2(0.0, 1.05)]), flag, 12)
			brazier.position = bp
			dress.add_child(brazier)
		var f := ArtKit.flame(0.8, true)
		f.position = bp + Vector3(0, 1.15, 0)
		dress.add_child(f)


# --- Fort Gannet ----------------------------------------------------------------------

static func fort_gannet(root: Node3D) -> void:
	var id := 9
	jetty(root, id, "concrete")
	var dress := Node3D.new()
	dress.name = "Dressing"
	root.add_child(dress)
	var solid := AreaArt.solid_body(dress, "SolidFort")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9009
	Fort.gannet_arms(dress, solid)
	Fort.bunker(dress, id, solid)
	Fort.tower(dress, id, solid, Vector2(112.0, 58.0))
	Fort.radio_mast(dress, id, Vector2(150.0, 22.0))
	Fort.nissen_hut(dress, id, solid, Vector2(100.0, 14.0), 0.4)
	Fort.flagpole(dress, id, Vector2(82.0, 30.0))
	# sandbagged gun pits along the cliff top, wire along the edge
	for p in [Vector2(96.0, 60.0), Vector2(150.0, 62.0), Vector2(160.0, 10.0)]:
		Fort.gun_pit(dress, id, solid, p, rng)
	Fort.wire_line(dress, id, [Vector2(70.0, 42.0), Vector2(84.0, 64.0), Vector2(108.0, 84.0), Vector2(140.0, 90.0)])
	Fort.wire_line(dress, id, [Vector2(76.0, -8.0), Vector2(96.0, -30.0), Vector2(126.0, -40.0)])
	# tank traps strung across the cove beach
	for k in 9:
		var p := Vector2(44.0 + k * 1.6 + rng.randf_range(-0.4, 0.4), 16.0 + k * 2.6)
		var trap := Fort.hedgehog()
		trap.position = Vector3(p.x, _h(id, p.x, p.y) - 0.1, p.y)
		trap.rotation.y = rng.randf() * TAU
		dress.add_child(trap)
	# the cliffs: boulders at the foot, and a few stacks standing off
	var cliff := AreaArt.rock_material("cliff", Color(0.92, 0.88, 0.84))
	for k in 60:
		var a := rng.randf() * TAU
		var p := SeaAreas.GANNET_C + Vector2(cos(a), sin(a)) * SeaAreas.GANNET_R * rng.randf_range(0.92, 1.08)
		if absf(angle_difference(a, PI - 0.12)) < 0.45:
			continue  # leave the cove clear
		var sz := rng.randf_range(1.5, 4.5)
		AreaArt.boulder(dress, Vector3(p.x, _h(id, p.x, p.y) - sz * 0.3, p.y), Vector3(sz * 1.3, sz, sz * 1.1), rng.randi(), cliff, solid)
	for p in [Vector2(196.0, 10.0), Vector2(70.0, -54.0), Vector2(168.0, 108.0)]:
		var base := _h(id, p.x, p.y)
		var top := rng.randf_range(10.0, 17.0)
		var y := base
		while y < top:
			var sz := rng.randf_range(3.0, 5.0)
			AreaArt.boulder(dress, Vector3(p.x + rng.randf_range(-0.8, 0.8), y + sz * 0.35, p.y + rng.randf_range(-0.8, 0.8)), Vector3(sz * 1.2, sz, sz * 1.15), rng.randi(), cliff, solid)
			y += sz * 0.7
	# grass on the tops, scrub in the hollows
	var tuft := ArtKit.tuft_mesh(91, 0.55, Color(0.4, 0.5, 0.22), 14)
	AreaArt.scatter(dress, id, tuft, ArtKit.leaf_material(), 900, Rect2(40, -50, 160, 170), Vector2(0.7, 1.4), 911,
		func(x: float, z: float, y: float) -> bool: return y > 6.0 and SeaAreas.slope(id, x, z) < 0.45 and AreaArt._road_dist(Vector2(x, z)) > 3.0)
	var scrub := ArtKit.bush_mesh(92, 1.0, Color(0.26, 0.38, 0.16))
	AreaArt.scatter(dress, id, scrub, ArtKit.leaf_material(), 160, Rect2(40, -50, 160, 170), Vector2(0.6, 1.3), 921,
		func(x: float, z: float, y: float) -> bool: return y > 8.0 and SeaAreas.slope(id, x, z) < 0.6 and AreaArt._road_dist(Vector2(x, z)) > 4.0)
	var sign := ArtKit.sign_board("FORT GANNET\nMILITARY PROPERTY\nKEEP OUT", 2.0, 1.1, Color(0.85, 0.82, 0.75), Color(0.6, 0.08, 0.05), 1.0, 64)
	sign.position = Vector3(45.5, _h(id, 45.5, -4.0), -4.0)
	sign.rotation.y = -PI / 2 + 0.3
	dress.add_child(sign)
	SeafloorArt.coral_garden(root, id, Rect2(-20, -80, 260, 240), 50, 9101,
		func(x: float, z: float, y: float) -> bool: return y < -3.0 and y > -12.0 and Vector2(x, z).length() > 16.0, true)
