class_name Build
## Helpers for building low-poly art in code: materials, primitive meshes,
## and polygon extrusion for hulls, roofs, car bodies and so on.

static var _mat_cache: Dictionary = {}
static var _surface_shader: Shader
static var _toon_shader: Shader
static var _outline_mat: ShaderMaterial
static var _cel_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

## Photo-scanned texture sets (textures/<name>_albedo|normal|rough.jpg, CC0
## from Poly Haven) and how many times each repeats per metre.
const TEXTURE_SETS := {
	Pattern.WOOD: ["wood", 0.45, 1.0, 1.0],
	Pattern.RUST: ["rust", 0.5, 1.0, 0.9],
	Pattern.STONE: ["stone", 0.6, 1.0, 0.8],
}


## One map from textures/, loaded once.
static func texture(set_name: String, map: String) -> Texture2D:
	var path := "res://textures/%s_%s.jpg" % [set_name, map]
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


static var _mean_cache := {}

## A texture's average colour. Not read off its smallest mip: compressed, that's
## a single block and comes out tinted.
static func texture_mean(tex: Texture2D) -> Color:
	if tex == null:
		return Color(0.5, 0.5, 0.5)
	if not _mean_cache.has(tex):
		var sum := Color(0.5, 0.5, 0.5)
		var img := tex.get_image()
		if img != null and not img.is_empty() and (not img.is_compressed() or img.decompress() == OK):
			img.resize(16, 16, Image.INTERPOLATE_TRILINEAR)
			sum = Color(0, 0, 0)
			for y in 16:
				for x in 16:
					sum += img.get_pixel(x, y) / 256.0
			sum.a = 1.0
		_mean_cache[tex] = sum
	return _mean_cache[tex]


## Surface detail drawn by the toon shader.
enum Pattern { AUTO = -1, PLAIN = 0, WOOD = 1, RUST = 2, FABRIC = 3, PAINTED_METAL = 4, STONE = 5, SKIN = 6, ROPE = 7, STRIPES = 8 }

## Colours used around the game that should get a particular surface.
const _KNOWN := {
	Pattern.WOOD: [Color(0.52, 0.36, 0.22), Color(0.36, 0.25, 0.16), Color(0.5, 0.4, 0.3)],
	Pattern.RUST: [Color(0.55, 0.28, 0.14), Color(0.36, 0.18, 0.1)],
	Pattern.ROPE: [Color(0.78, 0.66, 0.45)],
	Pattern.PAINTED_METAL: [Color(0.62, 0.2, 0.14), Color(0.95, 0.7, 0.12), Color(0.98, 0.78, 0.15),
		Color(1.0, 0.78, 0.1), Color(0.5, 0.5, 0.48), Color(0.92, 0.9, 0.84)],
	Pattern.STONE: [Color(0.55, 0.53, 0.5)],
}


static func _auto_pattern(color: Color, metallic: float) -> int:
	for p in _KNOWN.keys():
		for c in _KNOWN[p]:
			if (c as Color).is_equal_approx(color):
				return p
	if metallic >= 0.3:
		return Pattern.PAINTED_METAL
	# unlisted browns are nearly always timber
	if color.h > 0.04 and color.h < 0.12 and color.s > 0.3 and color.s < 0.65 and color.v > 0.22 and color.v < 0.6:
		return Pattern.WOOD
	return Pattern.PLAIN


## The shared cartoon material. Transparent colours fall back to a standard
## material since the toon shader is opaque only.
static func mat(color: Color, roughness: float = 0.85, metallic: float = 0.0, pattern: int = Pattern.AUTO) -> Material:
	if pattern == Pattern.AUTO:
		pattern = _auto_pattern(color, metallic)
	var key := "%s|%.2f|%.2f|%d" % [color.to_html(), roughness, metallic, pattern]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m: Material
	if color.a < 1.0:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = color
		sm.roughness = roughness
		sm.metallic = metallic
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m = sm
	else:
		if _surface_shader == null:
			_surface_shader = load("res://shaders/surface.gdshader")
		var tm := ShaderMaterial.new()
		tm.shader = _surface_shader
		tm.set_shader_parameter("albedo", color)
		tm.set_shader_parameter("roughness", roughness)
		tm.set_shader_parameter("metallic", metallic)
		tm.set_shader_parameter("pattern", pattern)
		if TEXTURE_SETS.has(pattern):
			var ts: Array = TEXTURE_SETS[pattern]
			var alb := texture(ts[0], "albedo")
			if alb != null:
				tm.set_shader_parameter("use_tex", true)
				tm.set_shader_parameter("tex_albedo", alb)
				tm.set_shader_parameter("tex_mean", texture_mean(alb))
				tm.set_shader_parameter("tex_normal", texture(ts[0], "normal"))
				tm.set_shader_parameter("tex_rough", texture(ts[0], "rough"))
				tm.set_shader_parameter("tex_scale", ts[1])
				tm.set_shader_parameter("tex_normal_strength", ts[2])
				tm.set_shader_parameter("tex_contrast", ts[3])
		m = tm
	m.set_meta("args", [color, roughness, metallic, pattern])
	_mat_cache[key] = m
	return m


## Swaps a mesh's material for the same colour with a different surface.
static func with_pattern(mi: MeshInstance3D, pattern: int) -> MeshInstance3D:
	var m := mi.material_override
	if m != null and m.has_meta("args"):
		var a: Array = m.get_meta("args")
		mi.material_override = mat(a[0], a[1], a[2], pattern)
	return mi


## Cartoon version of a material from mat(): cel lighting plus an ink
## outline pass. Used for the sailors.
static func cel(m: Material) -> Material:
	if m == null or not m.has_meta("args") or not (m is ShaderMaterial):
		return m
	var a: Array = m.get_meta("args")
	var key := "%s|%.2f|%.2f|%d" % [(a[0] as Color).to_html(), a[1], a[2], a[3]]
	if _cel_cache.has(key):
		return _cel_cache[key]
	if _toon_shader == null:
		_toon_shader = load("res://shaders/toon.gdshader")
	var tm := ShaderMaterial.new()
	tm.shader = _toon_shader
	tm.set_shader_parameter("albedo", a[0])
	tm.set_shader_parameter("roughness", a[1])
	tm.set_shader_parameter("metallic", a[2])
	tm.set_shader_parameter("pattern", a[3])
	tm.next_pass = _outline()
	_cel_cache[key] = tm
	return tm


## Converts every mesh under a node to the cartoon look.
static func cel_tree(node: Node) -> void:
	for child in node.get_children():
		var mi := child as MeshInstance3D
		if mi != null and mi.material_override != null:
			mi.material_override = cel(mi.material_override)
		cel_tree(child)


static func _outline() -> ShaderMaterial:
	if _outline_mat == null:
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = load("res://shaders/outline_hull.gdshader")
	return _outline_mat


## Turns the sailors' ink outlines on or off.
static func set_outlines(on: bool) -> void:
	_outline().set_shader_parameter("width", 0.008 if on else 0.0)


static func emissive(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func glass(tint: Color = Color(0.55, 0.75, 0.85, 0.35)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.9
	return m


static func shader_mat(path: String) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(path)
	return sm


static func _mi(mesh: Mesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	return mi


static func box_mesh(size: Vector3, color: Color, roughness: float = 0.85) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mi(bm, mat(color, roughness))


static func cylinder_mesh(radius: float, height: float, color: Color, sides: int = 16, top_radius: float = -1.0) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	return _mi(cm, mat(color))


static func sphere_mesh(radius: float, color: Color, segments: int = 16) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segments
	sm.rings = maxi(segments / 2, 4)
	return _mi(sm, mat(color))


## Open-bottomed dome, flat edge at y 0, top at y = height.
static func dome_mesh(radius: float, height: float, color: Color, segments: int = 16) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = height
	sm.is_hemisphere = true
	sm.radial_segments = segments
	sm.rings = maxi(segments / 3, 3)
	return _mi(sm, mat(color))


static func capsule_mesh(radius: float, height: float, color: Color) -> MeshInstance3D:
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	cm.radial_segments = 12
	cm.rings = 4
	return _mi(cm, mat(color))


static func torus_mesh(inner: float, outer: float, color: Color, rings: int = 16) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = rings
	tm.ring_segments = 8
	return _mi(tm, mat(color, 0.6))


static func box_shape(size: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	return cs


## A solid static box: mesh + collider, positioned at `pos`.
static func static_box(size: Vector3, pos: Vector3, color: Color, node_name: String = "") -> StaticBody3D:
	var body := StaticBody3D.new()
	if node_name != "":
		body.name = node_name
	body.position = pos
	body.add_child(box_mesh(size, color))
	body.add_child(box_shape(size))
	return body


## Invisible collider only.
static func static_collider(size: Vector3, pos: Vector3, node_name: String = "") -> StaticBody3D:
	var body := StaticBody3D.new()
	if node_name != "":
		body.name = node_name
	body.position = pos
	body.add_child(box_shape(size))
	return body


## Extrudes a 2D outline (x right, y up) along Z, centred on z = 0.
## Flat shaded, so it reads as chunky low-poly.
static func extrude_mesh(outline: PackedVector2Array, depth: float) -> ArrayMesh:
	var poly := outline
	if Geometry2D.is_polygon_clockwise(poly):
		poly.reverse()  # make it counter-clockwise so outward normals are easy
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth * 0.5
	var tris := Geometry2D.triangulate_polygon(poly)
	for i in range(0, tris.size(), 3):
		var a := poly[tris[i]]
		var b := poly[tris[i + 1]]
		var c := poly[tris[i + 2]]
		_tri(st, Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3(c.x, c.y, hz), Vector3.BACK)
		_tri(st, Vector3(a.x, a.y, -hz), Vector3(c.x, c.y, -hz), Vector3(b.x, b.y, -hz), Vector3.FORWARD)
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		var edge := q - p
		var n := Vector3(edge.y, -edge.x, 0).normalized()
		var p0 := Vector3(p.x, p.y, hz)
		var p1 := Vector3(q.x, q.y, hz)
		var p2 := Vector3(q.x, q.y, -hz)
		var p3 := Vector3(p.x, p.y, -hz)
		_tri(st, p0, p1, p2, n)
		_tri(st, p0, p2, p3, n)
	return st.commit()


## Adds a triangle facing `n`, whatever order the points came in.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	# Godot treats clockwise (seen from the front) as front-facing.
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)


static func extrude(outline: PackedVector2Array, depth: float, color: Color, roughness: float = 0.85) -> MeshInstance3D:
	return _mi(extrude_mesh(outline, depth), mat(color, roughness))


## Places a thin mesh between two world points (ropes, chains, straps).
static func stretch_between(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		mi.visible = false
		return
	mi.visible = true
	var y := d / length
	var ref := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := y.cross(ref).normalized()
	var z := x.cross(y).normalized()
	mi.global_transform = Transform3D(Basis(x, y * length, z), (a + b) * 0.5)
