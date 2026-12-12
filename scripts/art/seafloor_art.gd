class_name SeafloorArt
## The seabed: coral gardens (branching, brain, table and fan corals, tube
## sponges, anemones, sea grass and kelp), Blackwater Trench with its rock
## spurs and the wreckage wedged down it, and Parrotfish Reef with the old
## galleon broken in two on its outer edge.

static var _meshes := {}
static var _mats := {}


static func coral_material() -> Material:
	if not _mats.has("coral"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.75
		m.metallic_specular = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.rim_enabled = true
		m.rim = 0.25
		m.rim_tint = 0.6
		_mats["coral"] = m
	return _mats["coral"]


static func _sway_material() -> Material:
	if not _mats.has("sway"):
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform float sway = 0.25;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float t = TIME * 0.8 + w.x * 0.13 + w.z * 0.17;
	VERTEX.x += sin(t + h * 0.6) * sway * h * 0.25;
	VERTEX.z += cos(t * 0.8 + h * 0.5) * sway * h * 0.2;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.7;
	BACKLIGHT = COLOR.rgb * 0.4;
}
"""
		var m := ShaderMaterial.new()
		m.shader = sh
		_mats["sway"] = m
	return _mats["sway"]


# --- Coral meshes ---------------------------------------------------------------------

static func _tube_into(st: SurfaceTool, pts: PackedVector3Array, radii: PackedFloat32Array, col: Color, sides: int) -> void:
	var n := pts.size()
	var rings: Array = []
	var up := Vector3.UP
	for i in n:
		var t: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if absf(t.dot(up)) > 0.95:
			up = Vector3.RIGHT
		var side := t.cross(up).normalized()
		var nrm := side.cross(t).normalized()
		up = nrm
		var ring: Array = []
		for k in sides + 1:
			var a := TAU * k / sides
			var d := side * cos(a) + nrm * sin(a)
			ring.append([pts[i] + d * radii[i], d])
		rings.append(ring)
	for i in n - 1:
		var shade := lerpf(0.75, 1.0, float(i + 1) / n)
		for k in sides:
			var q := [rings[i][k], rings[i][k + 1], rings[i + 1][k], rings[i + 1][k + 1]]
			for j in [0, 1, 2, 1, 3, 2]:
				var e: Array = q[j]
				st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
				st.set_normal(e[1])
				st.set_uv(Vector2(0, 0))
				st.add_vertex(e[0])
	# a pale growing tip
	var tip := pts[n - 1]
	var last: Array = rings[n - 1]
	var tdir := (pts[n - 1] - pts[n - 2]).normalized()
	for k in sides:
		for e in [[tip + tdir * radii[n - 1], tdir], last[k], last[k + 1]]:
			st.set_color(col.lightened(0.45))
			st.set_normal(e[1])
			st.set_uv(Vector2(0, 0))
			st.add_vertex(e[0])


## Staghorn-ish branching coral, about a metre across.
static func branching(seed_value: int, col: Color) -> ArrayMesh:
	var key := "branch%d" % seed_value
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stack: Array = [[Vector3.ZERO, Vector3.UP, 0.08, 0]]
	var guard := 0
	while not stack.is_empty() and guard < 60:
		guard += 1
		var b: Array = stack.pop_back()
		var p: Vector3 = b[0]
		var d: Vector3 = b[1]
		var r: float = b[2]
		var depth: int = b[3]
		var seg := rng.randf_range(0.2, 0.35)
		var pts := PackedVector3Array([p])
		var radii := PackedFloat32Array([r])
		for k in 3:
			d = (d + Vector3(rng.randf_range(-0.3, 0.3), 0.15, rng.randf_range(-0.3, 0.3))).normalized()
			p += d * seg
			pts.append(p)
			radii.append(r * (0.9 - k * 0.08))
		_tube_into(st, pts, radii, col, 5)
		if depth < 3:
			for k in rng.randi_range(2, 3):
				var nd := (d + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.1, 0.4), rng.randf_range(-0.9, 0.9))).normalized()
				stack.append([p, nd, r * 0.72, depth + 1])
	st.generate_normals()
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


## A brain coral boulder: a squashed dome furrowed all over.
static func brain(seed_value: int, col: Color) -> ArrayMesh:
	var key := "brain%d" % seed_value
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var cols := 28
	var f := 9.0 + seed_value % 5
	var grid: Array = []
	for i in rows + 1:
		var v := float(i) / rows * PI * 0.55
		var row: Array = []
		for j in cols + 1:
			var u := float(j) / cols * TAU
			var dir := Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
			var groove := absf(sin(u * f * 0.5 + sin(v * f) * 1.4 + v * 3.0))
			var r := 0.5 * (1.0 + 0.06 * groove)
			var shade := 0.72 + 0.28 * groove
			row.append([Vector3(dir.x * r, dir.y * r * 0.72 - 0.08, dir.z * r), Color(col.r * shade, col.g * shade, col.b * shade)])
		grid.append(row)
	for i in rows:
		for j in cols:
			var q := [grid[i][j], grid[i][j + 1], grid[i + 1][j], grid[i + 1][j + 1]]
			for k in [0, 2, 1, 1, 2, 3]:
				var e: Array = q[k]
				st.set_color(e[1])
				st.add_vertex(e[0])
	st.generate_normals()
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


## A table coral: a broad flat plate on a stubby trunk.
static func table(seed_value: int, col: Color) -> ArrayMesh:
	var key := "table%d" % seed_value
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube_into(st, PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0.05, 0.3, 0), Vector3(0.02, 0.55, 0.03)]), PackedFloat32Array([0.14, 0.1, 0.16]), col.darkened(0.3), 6)
	var segs := 24
	var rim: Array = []
	for k in segs + 1:
		var a := TAU * k / segs
		var r := 0.85 + 0.12 * sin(a * 3.0 + seed_value) + rng.randf_range(-0.05, 0.05)
		rim.append(Vector3(cos(a) * r, 0.62 + 0.08 * sin(a * 2.0 + seed_value), sin(a) * r))
	var c := Vector3(0, 0.6, 0)
	for k in segs:
		var a: Vector3 = rim[k]
		var b: Vector3 = rim[k + 1]
		for tri in [[c, a, b], [c + Vector3(0, -0.06, 0), b - Vector3(0, 0.07, 0), a - Vector3(0, 0.07, 0)]]:
			var top: bool = ((tri as Array)[0] as Vector3).y > 0.58
			for p: Vector3 in tri:
				var edge := p.distance_to(c) / 0.9
				st.set_color(col.lightened(edge * 0.35) if top else col.darkened(0.4))
				st.add_vertex(p)
		# the plate's edge
		var q := [a, b, a - Vector3(0, 0.07, 0), b - Vector3(0, 0.07, 0)]
		for j in [0, 1, 2, 1, 3, 2]:
			st.set_color(col.lightened(0.3))
			st.add_vertex(q[j])
	st.generate_normals()
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


## A sea fan: a flat lattice of fine branches, one face to the current.
static func fan(seed_value: int, col: Color) -> ArrayMesh:
	var key := "fan%d" % seed_value
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stack: Array = [[Vector2.ZERO, PI / 2, 0.035, 0]]
	var guard := 0
	while not stack.is_empty() and guard < 120:
		guard += 1
		var b: Array = stack.pop_back()
		var p: Vector2 = b[0]
		var a: float = b[1]
		var w: float = b[2]
		var depth: int = b[3]
		var len := rng.randf_range(0.18, 0.3) * (1.0 - depth * 0.08)
		var q := p + Vector2(cos(a), sin(a)) * len
		var side := Vector2(-sin(a), cos(a)) * w
		var quad := [Vector3(p.x - side.x, p.y - side.y, 0), Vector3(p.x + side.x, p.y + side.y, 0), Vector3(q.x - side.x * 0.8, q.y - side.y * 0.8, 0), Vector3(q.x + side.x * 0.8, q.y + side.y * 0.8, 0)]
		for j in [0, 1, 2, 1, 3, 2]:
			st.set_color(col.lightened(depth * 0.06))
			st.set_normal(Vector3.BACK)
			st.add_vertex(quad[j])
		if depth < 6:
			stack.append([q, a + rng.randf_range(-0.55, -0.15), w * 0.8, depth + 1])
			stack.append([q, a + rng.randf_range(0.15, 0.55), w * 0.8, depth + 1])
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


## A cluster of tube sponges, open at the top.
static func sponge(seed_value: int, col: Color) -> ArrayMesh:
	var key := "sponge%d" % seed_value
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in rng.randi_range(3, 5):
		var base := Vector3(rng.randf_range(-0.2, 0.2), -0.05, rng.randf_range(-0.2, 0.2))
		var h := rng.randf_range(0.5, 1.2)
		var r := rng.randf_range(0.07, 0.12)
		var lean := Vector3(rng.randf_range(-0.15, 0.15), 1.0, rng.randf_range(-0.15, 0.15)).normalized()
		var sides := 9
		for i in 4:
			var y0 := h * i / 4.0
			var y1 := h * (i + 1) / 4.0
			var r0 := r * (1.0 + 0.2 * i / 4.0)
			var r1 := r * (1.0 + 0.2 * (i + 1) / 4.0)
			for k in sides:
				var a0 := TAU * k / sides
				var a1 := TAU * (k + 1) / sides
				var p := [base + lean * y0 + Vector3(cos(a0) * r0, 0, sin(a0) * r0), base + lean * y0 + Vector3(cos(a1) * r0, 0, sin(a1) * r0),
					base + lean * y1 + Vector3(cos(a0) * r1, 0, sin(a0) * r1), base + lean * y1 + Vector3(cos(a1) * r1, 0, sin(a1) * r1)]
				var shade := 0.7 + 0.3 * (i + 1) / 4.0
				for j in [0, 1, 2, 1, 3, 2]:
					st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
					st.add_vertex(p[j])
				# the dark inside of the tube
				for j in [0, 2, 1, 1, 2, 3]:
					st.set_color(col.darkened(0.7))
					st.add_vertex((p[j] as Vector3) - (Vector3((p[j] as Vector3).x - (base + lean * (y0 if j < 2 else y1)).x, 0, (p[j] as Vector3).z - (base + lean * (y0 if j < 2 else y1)).z)) * 0.15)
	st.generate_normals()
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


## An anemone: a soft column with a crown of fat tentacles.
static func anemone(seed_value: int, col: Color) -> ArrayMesh:
	var key := "anem%d" % seed_value
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube_into(st, PackedVector3Array([Vector3(0, -0.05, 0), Vector3(0, 0.12, 0), Vector3(0, 0.15, 0)]), PackedFloat32Array([0.12, 0.13, 0.16]), col.darkened(0.25), 8)
	for k in 26:
		var a := TAU * k / 26.0 + rng.randf_range(-0.1, 0.1)
		var r := 0.06 + (k % 2) * 0.05
		var s := Vector3(cos(a) * r, 0.16, sin(a) * r)
		var d := Vector3(cos(a) * 0.5, 1.0, sin(a) * 0.5).normalized()
		var l := rng.randf_range(0.14, 0.22)
		_tube_into(st, PackedVector3Array([s, s + d * l * 0.5, s + d * l + Vector3(cos(a), 0, sin(a)) * 0.05]), PackedFloat32Array([0.02, 0.018, 0.012]), col, 4)
	st.generate_normals()
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


## A strand of kelp: a stipe with long blades up it, `h` tall.
static func kelp(seed_value: int, h: float) -> ArrayMesh:
	var key := "kelp%d_%d" % [seed_value, int(h * 10)]
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.42, 0.36, 0.12)
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in 8:
		pts.append(Vector3(sin(k * 0.7 + seed_value) * 0.15, h * k / 7.0, cos(k * 0.5) * 0.1))
		radii.append(0.025)
	_tube_into(st, pts, radii, col.darkened(0.2), 4)
	for k in 14:
		var y := h * (0.12 + 0.86 * k / 14.0)
		var a := rng.randf() * TAU
		var l := rng.randf_range(0.5, 0.9)
		var w := 0.09
		var o := Vector3(sin(y / h * 4.9 + seed_value) * 0.15, y, 0)
		var dir := Vector3(cos(a), 0.6, sin(a)).normalized()
		var side := dir.cross(Vector3.UP).normalized() * w
		var tip := o + dir * l
		var quad := [o - side * 0.3, o + side * 0.3, tip - side + Vector3(0, -0.1, 0), tip + side + Vector3(0, -0.1, 0)]
		for j in [0, 1, 2, 1, 3, 2]:
			st.set_color(col.lightened(0.1 + 0.1 * (k % 3)))
			st.add_vertex(quad[j])
	st.generate_normals()
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


# --- Gardens ---------------------------------------------------------------------------

## How many finished models there are of each coral kind (models/custom/coral_<kind>_<n>).
const CORAL_MODELS := {"branching": 3, "brain": 2, "table": 2, "fan": 3, "sponge": 2, "anemone": 2}


## The mesh of a finished coral model and its own material tinted `col`, as
## [mesh, material]; empty when the model isn't there.
static func coral_model(kind: String, variant: int, col: Color) -> Array:
	if not CORAL_MODELS.has(kind):
		return []
	var n: int = variant % int(CORAL_MODELS[kind]) + 1
	var key := "m_%s_%d_%s" % [kind, n, col.to_html()]
	if _mats.has(key):
		return _mats[key]
	var made := Props.custom_model("coral_%s_%d" % [kind, n])
	if made == null:
		return []
	var mi: MeshInstance3D = null
	for c in made.find_children("*", "MeshInstance3D", true, false):
		mi = c
		break
	if mi == null or mi.mesh == null:
		made.free()
		return []
	var mesh := mi.mesh
	var base := mi.get_active_material(0)
	made.free()
	var mat: StandardMaterial3D = (base.duplicate() as StandardMaterial3D) if base is StandardMaterial3D else StandardMaterial3D.new()
	mat.albedo_color = col
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.rim_enabled = true
	mat.rim = 0.25
	mat.rim_tint = 0.6
	_mats[key] = [mesh, mat]
	return _mats[key]


## The finished model `name` under `parent` at `xf` scaled `size`, tinted
## `col` when it's given; null when the model isn't there.
static func _piece(parent: Node3D, name: String, xf: Transform3D, size := Vector3.ONE, col := Color(0, 0, 0, 0)) -> Node3D:
	var made := Props.custom_model(name)
	if made == null:
		return null
	made.transform = xf
	made.scale = size
	if col.a > 0.0:
		ArtKit.tint(made, col)
	parent.add_child(made)
	return made


## Hides the meshes standing straight under `root` but for those in `keep`;
## colliders stay.
static func _hide_meshes(root: Node3D, keep: Array) -> void:
	for c in root.get_children():
		if c is GeometryInstance3D and not (c in keep):
			(c as GeometryInstance3D).visible = false


const CORAL_COLS := [Color(0.95, 0.45, 0.38), Color(0.98, 0.72, 0.3), Color(0.62, 0.38, 0.75), Color(0.35, 0.7, 0.62),
	Color(0.92, 0.85, 0.55), Color(0.85, 0.3, 0.5), Color(0.4, 0.55, 0.85)]


## Coral scattered over spot `id`'s seabed inside `rect`: `count` heads of
## mixed kinds, with sea grass and anemones between. `accept` gets (x, z,
## ground y). `sparse` gives the cold, rocky look: fewer bright corals, more
## weed and sponge.
static func coral_garden(root: Node3D, id: int, rect: Rect2, count: int, seed_value: int, accept: Callable, sparse := false) -> void:
	var garden := Node3D.new()
	garden.name = "Coral"
	root.add_child(garden)
	var mat := coral_material()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var kinds := [["branching", 0.3], ["brain", 0.22], ["table", 0.14], ["fan", 0.14], ["sponge", 0.12], ["anemone", 0.08]]
	if sparse:
		kinds = [["sponge", 0.35], ["fan", 0.25], ["brain", 0.2], ["anemone", 0.2]]
	for kind: Array in kinds:
		var n := int(count * float(kind[1]))
		# a few colour variants of each, split between them
		for v in 3:
			var col: Color = CORAL_COLS[rng.randi() % CORAL_COLS.size()]
			if sparse:
				col = col.lerp(Color(0.7, 0.62, 0.55), 0.5)
			var vs: int = seed_value + v * 7 + str(kind[0]).hash() % 1000
			var mesh: Mesh
			var size := Vector2(0.7, 1.5)
			match str(kind[0]):
				"branching": mesh = branching(vs % 6, col)
				"brain": mesh = brain(vs % 4, col)
				"table": mesh = table(vs % 4, col)
				"fan":
					mesh = fan(vs % 5, col)
					size = Vector2(1.0, 2.2)
				"sponge": mesh = sponge(vs % 5, col)
				"anemone":
					mesh = anemone(vs % 3, col)
					size = Vector2(1.0, 2.4)
			var use := mat
			var made := coral_model(str(kind[0]), vs, col)
			if not made.is_empty():
				mesh = made[0]
				use = made[1]
			AreaArt.scatter(garden, id, mesh, use, maxi(1, n / 3), rect, size, rng.randi(), accept, 0.05, 0.2)
	# sea grass in the sand between
	var grass := ArtKit.tuft_mesh(seed_value % 17, 0.6, Color(0.3, 0.45, 0.16) if not sparse else Color(0.35, 0.38, 0.2), 12)
	AreaArt.scatter(garden, id, grass, _sway_material(), count * 3, rect, Vector2(0.8, 1.6), rng.randi(), accept, 0.0, 0.1)
	# loose rubble and shells
	var rub := AreaArt.rock_mesh(seed_value % 37, 1)
	AreaArt.scatter(garden, id, rub, AreaArt.rock_material("stone", Color(0.8, 0.76, 0.66)), count, rect, Vector2(0.15, 0.5), rng.randi(), accept, 0.3, 0.5)


## Kelp standing up from the seabed where it's between `lo` and `hi` deep.
static func kelp_forest(root: Node3D, id: int, rect: Rect2, count: int, seed_value: int, lo: float, hi: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for v in 3:
		var h := rng.randf_range(4.0, 7.5)
		AreaArt.scatter(root, id, kelp(seed_value + v, h), _sway_material(), count / 3, rect, Vector2(0.8, 1.3), rng.randi(),
			func(_x: float, _z: float, y: float) -> bool: return y > lo and y < hi, 0.0, 0.05)


# --- Blackwater Trench ----------------------------------------------------------------

## The trench: a rim of rocky reef and kelp, walls stepped with ledges and
## spurs of rock jutting out into the drop, and wreckage that's come down it
## over the years jammed across it at every depth, so the way to the bottom
## is a climb down through it all.
static func trench(root: Node3D) -> void:
	var id := 11
	var dress := Node3D.new()
	dress.name = "Dressing"
	root.add_child(dress)
	var solid := AreaArt.solid_body(dress, "SolidTrench")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11011
	var rock := AreaArt.rock_material("cliff", Color(0.5, 0.52, 0.55))
	var dark := AreaArt.rock_material("stone", Color(0.32, 0.33, 0.36))
	# spurs: long fingers of rock out from both walls at every depth
	for k in 54:
		var x := rng.randf_range(-150.0, 150.0)
		var side := -1.0 if k % 2 == 0 else 1.0
		var target := rng.randf_range(-42.0, -14.0)
		var line := SeaAreas.trench_line(x)
		# walk out from the middle until the wall comes up to `target`
		var z := line
		var found := false
		for step in 60:
			z = line + side * step * 0.5
			if SeaAreas.height(id, x, z) >= target:
				found = true
				break
		if not found:
			continue
		var reach := rng.randf_range(5.0, 11.0)
		var thick := rng.randf_range(1.8, 3.4)
		var c := Vector3(x, target + thick * 0.2, z - side * reach * 0.35)
		var mi := MeshInstance3D.new()
		mi.mesh = AreaArt.rock_mesh(rng.randi() % 37, 2)
		mi.material_override = rock if k % 3 else dark
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.4, 0.4), side * rng.randf_range(-0.3, 0.1)))
		mi.basis = b.scaled(Vector3(thick * 1.3, thick, reach) * 0.5)
		mi.position = c
		dress.add_child(mi)
		var cs := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		hull.points = mi.mesh.get_faces()
		cs.shape = hull
		cs.transform = mi.transform
		solid.add_child(cs)
	# boulders tumbled down the walls and lying on the ledges
	for k in 140:
		var x := rng.randf_range(-170.0, 170.0)
		var z := SeaAreas.trench_line(x) + rng.randf_range(-24.0, 24.0)
		var y := SeaAreas.height(id, x, z)
		if SeaAreas.slope(id, x, z) > 1.4:
			continue
		var sz := rng.randf_range(1.0, 3.6)
		AreaArt.boulder(dress, Vector3(x, y - sz * 0.25, z), Vector3(sz * 1.3, sz * 0.8, sz), rng.randi(), dark if y < -30.0 else rock, solid if sz > 1.8 else null)
	# rocky outcrops round the rim
	for k in 50:
		var x := rng.randf_range(-200.0, 200.0)
		var z := rng.randf_range(-40.0, 140.0)
		if absf(z - SeaAreas.trench_line(x)) < 26.0 or Vector2(x, z).length() < 18.0:
			continue
		var sz := rng.randf_range(2.0, 5.5)
		AreaArt.boulder(dress, Vector3(x, SeaAreas.height(id, x, z) - sz * 0.3, z), Vector3(sz * 1.4, sz * 0.7, sz * 1.1), rng.randi(), rock, solid)
	# the wreckage
	_trench_debris(dress, id, solid, rng)
	# life on the rim: kelp and the cold-water garden; pale growths down the walls
	kelp_forest(dress, id, Rect2(-200, -45, 400, 190), 210, 11201, -12.5, -8.0)
	coral_garden(dress, id, Rect2(-200, -45, 400, 190), 120, 11301,
		func(x: float, z: float, y: float) -> bool: return y > -13.0 and Vector2(x, z).length() > 14.0, true)
	coral_garden(dress, id, Rect2(-160, 10, 320, 90), 70, 11401,
		func(x: float, z: float, y: float) -> bool: return y < -16.0 and y > -38.0 and SeaAreas.slope(id, x, z) < 0.9, true)
	# a ring of rope and a buoy marking the drop, left by somebody before you
	var buoy := Kit.make(Props.PH + "ocean_buoy/ocean_buoy.gltf", 1.6, Kit.HEIGHT)
	buoy.position = Vector3(12.0, SeaAreas.SEA_Y - 0.6, SeaAreas.trench_line(12.0) - 14.0)
	dress.add_child(buoy)
	var line_pts := PackedVector3Array()
	var lr := PackedFloat32Array()
	var bottom := Vector3(12.0, SeaAreas.height(id, 12.0, SeaAreas.trench_line(12.0) - 14.0), SeaAreas.trench_line(12.0) - 14.0)
	for k in 8:
		var t := k / 7.0
		line_pts.append(buoy.position.lerp(bottom, t) + Vector3(sin(t * PI) * 1.5, 0, 0))
		lr.append(0.02)
	dress.add_child(ArtKit.tube(line_pts, lr, Fort._mat("hessian"), 4))


## Bits of ships that have gone down the trench: an old iron steamer's bow
## section jammed wall to wall, masts and spars wedged across, a boiler on a
## ledge, ribs of a wooden hull on the floor, plates and chain everywhere,
## and a modern trawler lying on its side by the rim.
static func _trench_debris(dress: Node3D, id: int, solid: StaticBody3D, rng: RandomNumberGenerator) -> void:
	var rust := Fort._mat("rust")
	var wood := AreaArt.tex_mat("wood", Color(0.3, 0.26, 0.2), 0.8, 0.95)
	# spars and masts wedged across from wall to wall, at several depths
	for k in 9:
		var x := -110.0 + k * 26.0 + rng.randf_range(-6.0, 6.0)
		var y := lerpf(-17.0, -40.0, rng.randf())
		var line := SeaAreas.trench_line(x)
		var ends: Array[Vector3] = []
		for side in [-1.0, 1.0]:
			var z := line
			for step in 80:
				z = line + side * step * 0.4
				if SeaAreas.height(id, x, z) >= y:
					break
			ends.append(Vector3(x + rng.randf_range(-3.0, 3.0), y + rng.randf_range(-1.5, 1.5), z + side * 0.8))
		if ends[0].distance_to(ends[1]) > 40.0:
			continue
		var mat: Material = wood if k % 3 else rust
		var r := rng.randf_range(0.25, 0.45)
		var mid := (ends[0] + ends[1]) * 0.5
		var len := ends[0].distance_to(ends[1])
		if _piece(dress, "sb_spar_%d" % (2 if k % 3 == 0 else 1), Transform3D(Basis.looking_at(ends[1] - ends[0], Vector3.UP), mid + Vector3(0, -0.2, 0)), Vector3(r / 0.35, r / 0.35, len)) == null:
			var spar := ArtKit.tube(PackedVector3Array([ends[0], (ends[0] + ends[1]) * 0.5 + Vector3(0, -0.4, 0), ends[1]]), PackedFloat32Array([r, r * 1.05, r * 0.85]), mat, 8)
			dress.add_child(spar)
		AreaArt.add_box(solid, Vector3(r * 2.0, r * 2.0, len), Transform3D(Basis.looking_at(ends[1] - ends[0], Vector3.UP), mid))
		# rope and rigging trailing off it, weed hanging down
		for t in 3:
			var p := ends[0].lerp(ends[1], 0.25 + t * 0.25)
			var hang := rng.randf_range(2.0, 6.0)
			dress.add_child(ArtKit.tube(PackedVector3Array([p, p + Vector3(0.3, -hang * 0.5, 0.2), p + Vector3(0.1, -hang, 0.5)]), PackedFloat32Array([0.03, 0.03, 0.02]), Fort._mat("hessian"), 4))
	# the bow section of an iron steamer, broken off and wedged nose-down
	var bow_x := -38.0
	var bow := Node3D.new()
	bow.name = "WedgedBow"
	var line_b := SeaAreas.trench_line(bow_x)
	bow.position = Vector3(bow_x, -27.0, line_b)
	bow.rotation = Vector3(0.0, 0.25, 0.55)
	dress.add_child(bow)
	var bow_solid := StaticBody3D.new()
	bow_solid.name = "SolidBow"
	bow.add_child(bow_solid)
	var shell := _hull_shell(func(x: float) -> float: return 4.6 * clampf(1.0 - pow(maxf(x, 0.0) / 14.0, 2.0), 0.0, 1.0) + 0.05, -6.0, 14.0, 9.0, 1.4, -99.0, 99.0, Rect2())
	var smi := MeshInstance3D.new()
	smi.mesh = shell
	smi.material_override = AreaArt.tex_mat("hullpaint", Color(0.55, 0.42, 0.36), 0.3, 0.8, 0.3)
	bow.add_child(smi)
	var bcs := CollisionShape3D.new()
	var bshape := ConcavePolygonShape3D.new()
	bshape.backface_collision = true
	bshape.set_faces(shell.get_faces())
	bcs.shape = bshape
	bow_solid.add_child(bcs)
	# a torn edge where she broke, and her anchor still in the hawse
	for k in 10:
		var a := k / 9.0
		var y := a * 9.0
		var z := (1.0 if k % 2 else -1.0) * 4.6 * (0.6 + 0.4 * rng.randf())
		var tsz := Vector3(0.06, rng.randf_range(0.6, 1.4), rng.randf_range(0.8, 1.6))
		var txf := Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.6), Vector3(-6.2, y, z * 0.8))
		# the scrap panel lies flat along x; stand it up on its edge like the plate
		if _piece(bow, "scrap_panel", txf * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO), Vector3(tsz.y, 1.0, tsz.z / 0.6), Color(0.55, 0.36, 0.26)) == null:
			AreaArt.block(bow, tsz, txf, rust)
	var anchor := Kit.make("res://models/custom/anchor.glb", 2.2, Kit.HEIGHT)
	anchor.position = Vector3(9.0, 5.0, 2.8)
	anchor.rotation = Vector3(0, 0, -0.4)
	bow.add_child(anchor)
	Props.shell_swap(bow, bow, "shell_wedged_bow")
	# a boiler on a ledge, and plates and chain about it
	for k in 2:
		var bx := 30.0 + k * 52.0
		var bz := SeaAreas.trench_line(bx) + (1.0 if k == 0 else -1.0) * 13.0
		var by := SeaAreas.height(id, bx, bz)
		var boiler := ArtKit.lathe(PackedVector2Array([Vector2(1.5, 0.0), Vector2(1.6, 0.1), Vector2(1.6, 2.9), Vector2(1.5, 3.0), Vector2(0.0, 3.0)]), rust, 18)
		boiler.position = Vector3(bx, by + 1.4, bz)
		boiler.rotation = Vector3(PI / 2, rng.randf() * TAU, 0)
		var bb := Basis.from_euler(boiler.rotation)
		var bpos := boiler.position
		if _piece(dress, "sb_boiler", Transform3D(bb, bpos + bb * Vector3(0, 1.5, 0))) != null:
			boiler.free()
		else:
			dress.add_child(boiler)
		AreaArt.add_box(solid, Vector3(3.0, 3.0, 3.0), Transform3D(Basis(), bpos))
	for k in 46:
		var x := rng.randf_range(-140.0, 140.0)
		var z := SeaAreas.trench_line(x) + rng.randf_range(-20.0, 20.0)
		var y := SeaAreas.height(id, x, z)
		var psz := Vector3(rng.randf_range(1.0, 2.6), 0.05, rng.randf_range(0.8, 2.0))
		var pxf := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))), Vector3(x, y + 0.1, z))
		var made := _piece(dress, "scrap_panel", pxf, Vector3(psz.x, 1.0, psz.z / 0.6), Color(0.55, 0.36, 0.26) if k % 4 else Color(0.32, 0.27, 0.21))
		if made != null:
			continue
		var plate := AreaArt.block(dress, psz, pxf, rust if k % 4 else wood)
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# ribs of an old wooden hull on the floor of the deep
	var rx := 64.0
	var rz := SeaAreas.trench_line(rx)
	var ry := SeaAreas.height(id, rx, rz)
	var ribs := Node3D.new()
	ribs.position = Vector3(rx, ry - 0.4, rz)
	ribs.rotation = Vector3(0.0, 0.3, 0.2)
	dress.add_child(ribs)
	var rib_model := _piece(ribs, "sb_ribs", Transform3D()) != null
	if not rib_model:
		ribs.add_child(ArtKit.tube(PackedVector3Array([Vector3(-9, 0.2, 0), Vector3(0, 0, 0), Vector3(9, 0.4, 0)]), PackedFloat32Array([0.28, 0.3, 0.25]), wood, 8))
	for k in 12:
		var x := -8.0 + k * 1.45
		var w := 3.2 * sin(PI * (k + 1) / 13.0) + 0.5
		var h := 2.6 + rng.randf_range(-0.8, 0.6)
		for s in [-1.0, 1.0]:
			if rng.randf() < 0.2 or rib_model:
				continue
			ribs.add_child(ArtKit.tube(PackedVector3Array([Vector3(x, 0.1, 0), Vector3(x, 0.4, s * w * 0.8), Vector3(x, h * 0.6, s * w), Vector3(x, h, s * w * 0.9)]), PackedFloat32Array([0.14, 0.13, 0.12, 0.08]), wood, 6))
	AreaArt.add_box(solid, Vector3(18.0, 1.0, 2.0), Transform3D(Basis(Vector3.UP, 0.3), ribs.position + Vector3(0, 0.4, 0)))
	# the trawler, a modern wreck lying on her side by the rim
	var tr := trawler()
	var tx := -96.0
	var tz := SeaAreas.trench_line(tx) - 30.0
	tr.position = Vector3(tx, SeaAreas.height(id, tx, tz) + 1.2, tz)
	tr.rotation = Vector3(0.0, 0.6, 1.2)
	dress.add_child(tr)
	AreaArt.add_box(solid, Vector3(18.0, 4.6, 5.6), Transform3D(Basis.from_euler(tr.rotation), tr.position + Basis.from_euler(tr.rotation) * Vector3(0, 2.3, 0)))
	# hanging chain from the wedged bow down the wall
	var c0 := bow.position + Vector3(4.0, -2.0, 1.0)
	var chain := PackedVector3Array()
	var cr := PackedFloat32Array()
	for k in 10:
		chain.append(c0 + Vector3(sin(k * 0.6) * 0.5, -k * 1.2, k * 0.2))
		cr.append(0.07)
	dress.add_child(ArtKit.tube(chain, cr, rust, 5))


## A hull shell along x (from `x0` aft to `x1` forward), half beam `beam(x)`,
## `depth` deep with a `bilge` radius, open on deck. Plating is skipped
## inside `hole` (x, y in the rect, port side only), and between `cut0` and
## `cut1` on x the hull is left open (for broken ends). Both faces are built.
static func _hull_shell(beam: Callable, x0: float, x1: float, depth: float, bilge: float, cut0: float, cut1: float, hole: Rect2, stations: int = 40) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_n := 26
	var rings: Array = []
	for i in stations + 1:
		var x := lerpf(x0, x1, float(i) / stations)
		var b: float = beam.call(x)
		var keel := maxf(0.0, (x - (x1 - 6.0)) * 0.6)  # the forefoot rakes up
		var bl := minf(bilge, b * 0.9)
		var ring: Array = []
		for k in ring_n + 1:
			# from the port deck edge, down, round the bottom, up to starboard
			var u := float(k) / ring_n
			var p: Vector2
			var nrm: Vector2
			var side_h := depth - keel - bl
			var flat := maxf(b - bl, 0.0)
			var total := side_h * 2.0 + PI * bl + flat * 2.0
			var s := u * total
			if s < side_h:
				p = Vector2(b, depth - s)
				nrm = Vector2(1, 0)
			elif s < side_h + PI * bl * 0.5:
				var a := (s - side_h) / bl
				p = Vector2(flat + cos(a) * bl, keel + bl - sin(a) * bl)
				nrm = Vector2(cos(a), -sin(a))
			elif s < side_h + PI * bl * 0.5 + flat * 2.0:
				p = Vector2(flat - (s - side_h - PI * bl * 0.5), keel)
				nrm = Vector2(0, -1)
			elif s < side_h + PI * bl + flat * 2.0:
				var a := (s - side_h - PI * bl * 0.5 - flat * 2.0) / bl
				p = Vector2(-flat - sin(a) * bl, keel + bl - cos(a) * bl)
				nrm = Vector2(-sin(a), -cos(a))
			else:
				p = Vector2(-b, keel + bl + (s - side_h - PI * bl - flat * 2.0))
				nrm = Vector2(-1, 0)
			ring.append([Vector3(x, p.y, p.x), Vector3(0, nrm.y, nrm.x), Vector2(x, s)])
		rings.append(ring)
	for i in stations:
		var xa: float = (rings[i][0][0] as Vector3).x
		var xb: float = (rings[i + 1][0][0] as Vector3).x
		if xa >= cut0 and xb <= cut1 and cut0 > -98.0:
			continue
		for k in ring_n:
			var q := [rings[i][k], rings[i][k + 1], rings[i + 1][k], rings[i + 1][k + 1]]
			var c := ((q[0][0] as Vector3) + (q[3][0] as Vector3)) * 0.5
			if hole.size.x > 0.0 and c.z > 0.0 and hole.has_point(Vector2(c.x, c.y)):
				# ragged edge: keep some plates at the rim
				var e := minf(minf(c.x - hole.position.x, hole.end.x - c.x), minf(c.y - hole.position.y, hole.end.y - c.y))
				if e > 0.35 + 0.5 * absf(sin(c.x * 3.7 + c.y * 5.1)):
					continue
			for j in [0, 2, 1, 1, 2, 3]:
				var e2: Array = q[j]
				st.set_normal(e2[1])
				st.set_uv((e2[2] as Vector2) * 0.25)
				st.add_vertex(e2[0])
			for j in [0, 1, 2, 1, 3, 2]:
				var e2: Array = q[j]
				st.set_normal(-(e2[1] as Vector3))
				st.set_uv((e2[2] as Vector2) * 0.25)
				st.add_vertex(e2[0])
	st.generate_tangents()
	return st.commit()


## A modern steel trawler, about 18 m: hull, wheelhouse, gantry and gear.
static func trawler() -> Node3D:
	var root := Node3D.new()
	var hull := _hull_shell(func(x: float) -> float: return 2.8 * clampf(1.0 - pow(maxf(x - 2.0, 0.0) / 7.0, 2.0), 0.05, 1.0) * (1.0 - 0.15 * clampf(-x / 9.0, 0.0, 1.0)), -9.0, 9.0, 3.6, 1.2, -99.0, 99.0, Rect2(), 24)
	var mi := MeshInstance3D.new()
	mi.mesh = hull
	mi.material_override = AreaArt.tex_mat("hullpaint", Color(0.2, 0.38, 0.6), 0.4, 0.6, 0.2)
	root.add_child(mi)
	var white := AreaArt.tex_mat("hullpaint", Color(0.9, 0.9, 0.86), 0.4, 0.5, 0.1)
	AreaArt.block(root, Vector3(16.0, 0.1, 5.0), Transform3D(Basis(), Vector3(-0.8, 3.5, 0)), Fort._mat("steel"))
	AreaArt.block(root, Vector3(4.0, 2.4, 3.6), Transform3D(Basis(), Vector3(2.4, 4.7, 0)), white)
	AreaArt.block(root, Vector3(4.2, 0.12, 3.8), Transform3D(Basis(), Vector3(2.4, 5.95, 0)), white)
	AreaArt.block(root, Vector3(0.05, 0.9, 3.0), Transform3D(Basis(Vector3.BACK, 0.3), Vector3(4.45, 5.0, 0)), Fort._mat("glass"))
	# the stern gantry
	for s in [-1.0, 1.0]:
		root.add_child(ArtKit.tube(PackedVector3Array([Vector3(-8.0, 3.5, s * 2.3), Vector3(-8.2, 7.5, s * 2.0)]), PackedFloat32Array([0.12, 0.1]), Fort._mat("olive"), 6))
	root.add_child(ArtKit.tube(PackedVector3Array([Vector3(-8.2, 7.5, -2.0), Vector3(-8.2, 7.5, 2.0)]), PackedFloat32Array([0.12, 0.12]), Fort._mat("olive"), 6))
	# net drum and a mast with radar
	var drum := ArtKit.lathe(PackedVector2Array([Vector2(0.9, 0.0), Vector2(0.9, 0.1), Vector2(0.5, 0.15), Vector2(0.5, 2.6), Vector2(0.9, 2.65), Vector2(0.9, 2.75), Vector2(0.0, 2.75)]), Fort._mat("rust"), 14)
	drum.rotation.x = PI / 2
	drum.position = Vector3(-5.5, 4.6, 1.37)
	root.add_child(drum)
	root.add_child(ArtKit.tube(PackedVector3Array([Vector3(2.0, 6.0, 0), Vector3(2.0, 9.0, 0)]), PackedFloat32Array([0.08, 0.06]), white, 6))
	AreaArt.block(root, Vector3(1.6, 0.12, 0.2), Transform3D(Basis(), Vector3(2.0, 8.6, 0)), Fort._mat("steel"))
	# her name on the bow
	var name := Label3D.new()
	name.text = "MARY ELLEN  LT 214"
	name.font_size = 64
	name.pixel_size = 0.006
	name.modulate = Color(0.9, 0.9, 0.85)
	name.outline_size = 0
	name.position = Vector3(5.5, 2.9, 2.72)
	name.double_sided = false
	root.add_child(name)
	if _piece(root, "sb_trawler", Transform3D()) != null:
		_hide_meshes(root, [mi])
	Props.shell_swap(root, root, "shell_trawler")
	return root


# --- Parrotfish Reef ------------------------------------------------------------------

## The reef: a shallow lagoon of sand and sea grass behind a broad reef flat
## of coral heads cut by sand channels, then the drop-off, with the galleon
## broken in two on the slope below it.
static func reef(root: Node3D) -> void:
	var id := 12
	var dress := Node3D.new()
	dress.name = "Dressing"
	root.add_child(dress)
	var solid := AreaArt.solid_body(dress, "SolidReef")
	var rng := RandomNumberGenerator.new()
	rng.seed = 12012
	# bommies: big coral heads, rock cores crusted with coral
	var core := AreaArt.rock_material("stone", Color(0.82, 0.74, 0.6))
	for k in 34:
		var x := rng.randf_range(-150.0, 150.0)
		var z := rng.randf_range(20.0, 125.0)
		var y := SeaAreas.height(id, x, z)
		if y < -6.2 or Vector2(x, z).distance_to(Vector2(SeaAreas.GALLEON_POS.x, SeaAreas.GALLEON_POS.z)) < 22.0:
			continue
		var sz := rng.randf_range(2.5, 5.5)
		var top := y + sz * 0.55
		if top > SeaAreas.SEA_Y - 1.2:
			sz = (SeaAreas.SEA_Y - 1.2 - y) / 0.55
			if sz < 1.2:
				continue
		AreaArt.boulder(dress, Vector3(x, y, z), Vector3(sz * 1.3, sz, sz * 1.2), rng.randi(), core, solid)
		# crust it
		var crust := Node3D.new()
		crust.position = Vector3(x, y, z)
		dress.add_child(crust)
		for c in 8:
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.1, 0.55) * sz * 0.6
			var cy := sz * 0.5 * sqrt(maxf(1.0 - pow(r / (sz * 0.65), 2.0), 0.05))
			var col: Color = CORAL_COLS[rng.randi() % CORAL_COLS.size()]
			var cm := MeshInstance3D.new()
			match rng.randi() % 3:
				0: cm.mesh = brain(rng.randi() % 4, col)
				1: cm.mesh = branching(rng.randi() % 6, col)
				_: cm.mesh = table(rng.randi() % 4, col)
			cm.material_override = coral_material()
			cm.position = Vector3(cos(a) * r, cy, sin(a) * r)
			cm.rotation.y = rng.randf() * TAU
			cm.scale = Vector3.ONE * rng.randf_range(0.8, 1.6)
			crust.add_child(cm)
	# the reef flat: dense; the lagoon: sea grass and the odd head; the slope
	coral_garden(dress, id, Rect2(-170, 14, 340, 120), 520, 12101,
		func(x: float, z: float, y: float) -> bool: return y > -6.4 and y < -0.9)
	coral_garden(dress, id, Rect2(-170, -60, 340, 80), 60, 12201,
		func(_x: float, _z: float, y: float) -> bool: return y < -6.0)
	coral_garden(dress, id, Rect2(-170, 110, 340, 90), 130, 12301,
		func(_x: float, _z: float, y: float) -> bool: return y < -9.0 and y > -22.0, true)
	var grass := ArtKit.tuft_mesh(1201, 0.7, Color(0.35, 0.55, 0.2), 16)
	AreaArt.scatter(dress, id, grass, _sway_material(), 1400, Rect2(-170, -60, 340, 90), Vector2(0.8, 1.6), 12401,
		func(x: float, z: float, y: float) -> bool: return y < -6.5 and SeaAreas._n(1202, x, z, 0.04) > -0.1)
	galleon(dress, solid)


## The galleon: a three-decked wooden ship broken in two on the reef slope,
## her stern castle standing up with its windows, the bow half rolled on its
## side a few metres off, guns spilled out between.
static func galleon(dress: Node3D, solid: StaticBody3D) -> void:
	var root := Node3D.new()
	root.name = "Galleon"
	root.transform = SeaAreas.galleon_xf()
	dress.add_child(root)
	var body := StaticBody3D.new()
	body.name = "SolidGalleon"
	root.add_child(body)
	var wood := AreaArt.tex_mat("wood", Color(0.38, 0.3, 0.22), 0.7, 0.95)
	var dark := AreaArt.tex_mat("wood", Color(0.2, 0.16, 0.12), 0.7, 0.95)
	var beam := func(x: float) -> float:
		var t := clampf((x + 16.0) / 32.0, 0.0, 1.0)
		return 3.8 * (1.0 - pow(maxf(t - 0.55, 0.0) / 0.45, 2.0) * 0.92) * (1.0 - pow(maxf(0.25 - t, 0.0) / 0.25, 2.0) * 0.3) + 0.1
	# the stern half: x -16 to -1, broken at the waist
	var stern := _hull_shell(beam, -16.0, -1.0, 7.5, 2.2, -99.0, 99.0, Rect2(-8.0, 1.5, 4.0, 2.5), 22)
	_add_shell(root, body, stern, wood)
	# the bow half, lying off on its side
	var bow_node := Node3D.new()
	bow_node.position = Vector3(10.0, -0.6, 3.0)
	bow_node.rotation = Vector3(0.9, 0.35, 0.0)
	root.add_child(bow_node)
	var bow_body := StaticBody3D.new()
	bow_node.add_child(bow_body)
	var bow := _hull_shell(func(x: float) -> float: return beam.call(x + 10.0), -8.0, 6.0, 6.0, 2.2, -99.0, 99.0, Rect2(), 20)
	_add_shell(bow_node, bow_body, bow, wood)
	# planking strakes and a wale picked out
	for half in [[root, -16.0, -1.0, 0.0], [bow_node, -8.0, 6.0, 10.0]]:
		var parent: Node3D = half[0]
		for s in [-1.0, 1.0]:
			for y in [3.0, 5.6]:
				var pts := PackedVector3Array()
				var rr := PackedFloat32Array()
				for k in 9:
					var x := lerpf(float(half[1]), float(half[2]), k / 8.0)
					pts.append(Vector3(x, y, s * (float(beam.call(x + float(half[3]))) + 0.06)))
					rr.append(0.12)
				parent.add_child(ArtKit.tube(pts, rr, dark, 5))
	# decks in the stern half: orlop, gun deck, the castle
	for d in [[2.0, -15.0, -2.0], [4.6, -15.2, -2.5], [7.5, -16.0, -6.0]]:
		var y: float = d[0]
		var xa: float = d[1]
		var xb: float = d[2]
		var x := xa
		while x < xb:
			var w := 2.0 * float(beam.call(x + 0.5)) - 0.4
			if absf(sin(x * 12.9898 + y * 78.233)) > 0.15 or y < 3.0:
				AreaArt.block(root, Vector3(1.0, 0.12, w), Transform3D(Basis(), Vector3(x + 0.5, y, 0)), wood, body)
			x += 1.0
	# the stern castle: a raised box with a gallery of windows across the stern
	var cx0 := -16.0
	AreaArt.block(root, Vector3(0.3, 4.0, 6.0), Transform3D(Basis(Vector3.BACK, 0.12), Vector3(cx0 - 0.1, 9.4, 0)), wood, body)
	AreaArt.block(root, Vector3(10.0, 0.15, 6.2), Transform3D(Basis(), Vector3(-11.0, 11.4, 0)), wood, body)
	for s in [-1.0, 1.0]:
		AreaArt.block(root, Vector3(10.0, 3.9, 0.2), Transform3D(Basis(), Vector3(-11.0, 9.45, s * 3.05)), wood, body)
	for k in 5:
		var wz := -2.2 + k * 1.1
		AreaArt.block(root, Vector3(0.1, 1.0, 0.7), Transform3D(Basis(Vector3.BACK, 0.12), Vector3(cx0 - 0.3, 9.6, wz)), Fort._mat("glass"))
		AreaArt.block(root, Vector3(0.14, 1.2, 0.08), Transform3D(Basis(Vector3.BACK, 0.12), Vector3(cx0 - 0.3, 9.6, wz + 0.55)), dark)
	# carved trim and a lantern on the taffrail
	AreaArt.block(root, Vector3(0.4, 0.3, 6.6), Transform3D(Basis(), Vector3(cx0 - 0.2, 11.5, 0)), Fort._mat("rust"))
	var lantern := ArtKit.lathe(PackedVector2Array([Vector2(0.25, 0), Vector2(0.35, 0.5), Vector2(0.25, 0.9), Vector2(0.0, 1.1)]), Fort._mat("rust"), 8)
	lantern.position = Vector3(cx0, 11.6, 0)
	root.add_child(lantern)
	# masts: the mizzen snapped off, the main lying across the reef
	root.add_child(ArtKit.tube(PackedVector3Array([Vector3(-9.0, 2.0, 0), Vector3(-9.0, 14.0, 0)]), PackedFloat32Array([0.32, 0.25]), dark, 8))
	AreaArt.add_box(body, Vector3(0.6, 12.0, 0.6), Transform3D(Basis(), Vector3(-9.0, 8.0, 0)))
	var main_mast: MeshInstance3D = ArtKit.tube(PackedVector3Array([Vector3(-1.0, 1.0, 1.0), Vector3(6.0, 0.0, 10.0), Vector3(14.0, -1.5, 19.0)]), PackedFloat32Array([0.4, 0.36, 0.3]), dark, 8)
	root.add_child(main_mast)
	# guns spilled out of the gun deck, and a couple still at their ports
	for k in 6:
		var gun := Kit.make(Props.PH + "cannon_01/cannon_01.gltf", 2.4)
		var p := Vector3(-2.0 + k * 1.8, 0.2 + k * -0.1, 4.5 + (k % 2) * 2.5)
		if k < 2:
			p = Vector3(-6.0 - k * 4.0, 4.7, -2.2)
		gun.position = p
		gun.rotation = Vector3(0.0, (k * 1.3) if k >= 2 else PI / 2, 0.25 if k >= 2 else 0.0)
		root.add_child(gun)
	# the treasure chest, half buried in her bilge
	var chest := Kit.make(Props.PH + "treasure_chest/treasure_chest.gltf", 1.1)
	chest.position = Vector3(-12.0, 2.1, 0.8)
	chest.rotation = Vector3(0.1, 0.5, 0.2)
	root.add_child(chest)
	# barrels and ballast stones
	for k in 5:
		var barrel := Kit.make(Props.PH + "wooden_barrels_01/wooden_barrels_01.gltf", 0.9, Kit.HEIGHT)
		barrel.position = Vector3(-4.0 + k * 3.0, -0.4, -4.5 - (k % 2) * 2.0)
		barrel.rotation = Vector3(PI / 2 * (k % 2), k * 0.9, 0)
		root.add_child(barrel)
	var castle := _piece(root, "sb_galleon_castle", Transform3D())
	if castle != null:
		# keep the hull shell and the fallen main mast; the model is the rest
		var shells: Array = [main_mast]
		for c in root.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is ArrayMesh and (c as MeshInstance3D).mesh.get_surface_count() > 0 and shells.size() < 2 and c != main_mast:
				shells.append(c)
		_hide_meshes(root, shells)
	if _piece(bow_node, "sb_galleon_bow", Transform3D()) != null:
		for c in bow_node.get_children():
			if c is MeshInstance3D and c != bow_node.get_child(1):
				(c as MeshInstance3D).visible = false
	Props.shell_swap(root, root, "shell_galleon", bow_node)
	Props.shell_swap(bow_node, bow_node, "shell_galleon_bow")


static func _add_shell(parent: Node3D, body: StaticBody3D, mesh: ArrayMesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(mesh.get_faces())
	cs.shape = shape
	body.add_child(cs)
