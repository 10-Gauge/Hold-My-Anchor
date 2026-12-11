class_name OpenSea
## The sea past the edge of the near water, and the surface seen from below.


## A flat ring of water round a rectangle of `size` (centred, at y 0) out to
## `reach` metres: its inner edge has the same points as the rectangle's edge
## (`seg_x` by `seg_z` segments) so the two meet without a seam, and it gets
## coarser further out.
static func apron(size: Vector2, seg_x: int, seg_z: int, reach: float) -> ArrayMesh:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var ring := PackedVector2Array()
	for i in seg_x:
		ring.append(Vector2(-hx + size.x * i / seg_x, -hz))
	for i in seg_z:
		ring.append(Vector2(hx, -hz + size.y * i / seg_z))
	for i in seg_x:
		ring.append(Vector2(hx - size.x * i / seg_x, hz))
	for i in seg_z:
		ring.append(Vector2(-hx, hz - size.y * i / seg_z))
	var rows := 12
	var grow := pow(reach / minf(hx, hz), 1.0 / rows)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var n := ring.size()
	for r in rows + 1:
		var s := pow(grow, r)
		for p in ring:
			verts.append(Vector3(p.x * s, 0.0, p.y * s))
			norms.append(Vector3.UP)
	var idx := PackedInt32Array()
	for r in rows:
		for i in n:
			var a := r * n + i
			var b := r * n + (i + 1) % n
			var c := a + n
			var d := b + n
			idx.append_array([a, c, b, b, c, d])
	# keep the faces pointing up (drawn from above)
	var e1 := verts[idx[1]] - verts[idx[0]]
	var e2 := verts[idx[2]] - verts[idx[0]]
	if e1.cross(e2).y > 0.0:
		for t in idx.size() / 3:
			var k := idx[t * 3 + 1]
			idx[t * 3 + 1] = idx[t * 3 + 2]
			idx[t * 3 + 2] = k
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The underside of the surface: only drawn from below, bright overhead and
## mirror-dark off to the sides, the way it looks with your head under.
static func underside() -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(5200, 5200)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8
	var mi := MeshInstance3D.new()
	mi.name = "Underside"
	mi.mesh = plane
	mi.material_override = Build.shader_mat("res://shaders/water_underside.gdshader")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = -0.04
	return mi
