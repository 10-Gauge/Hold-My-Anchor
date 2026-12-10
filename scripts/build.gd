class_name Build
## Helpers for building low-poly art in code: materials, primitive meshes,
## and polygon extrusion for hulls, roofs, car bodies and so on.

static var _mat_cache: Dictionary = {}


static func mat(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), roughness, metallic]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m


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
