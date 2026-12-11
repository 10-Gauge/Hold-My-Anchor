class_name RigPoint
extends Node3D
## One place on a load where a sling can go. Before anything's rigged there it's
## a guide: a glowing ring on the surface with chevrons pointing down at it.
## Once it's rigged the guide goes and there's a steel lifting eye bolted on.
## Origin on the surface, +y out of it.

const EYE_UP := 0.118  # middle of the eye above its base
const EYE_HOLE := 0.036
const GLOW := Color(1.0, 0.82, 0.16)
const HALO := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float beat = 0.5 + 0.5 * sin(TIME * 3.5);
	float line = smoothstep(0.085, 0.06, abs(r - 0.6));
	float edge = smoothstep(0.15, 0.11, abs(r - 0.6));
	float glow = exp(-pow((r - 0.6) / 0.2, 2.0)) * (0.25 + 0.3 * beat);
	// a dark edge, so it shows on pale paint too
	ALBEDO = mix(mix(tint.rgb, vec3(0.12, 0.07, 0.0), edge * 0.8), tint.rgb * 1.15, line);
	ALPHA = clamp(max(edge * 0.6, line * 0.95) + glow * (1.0 - edge), 0.0, 0.95) * smoothstep(1.0, 0.85, r);
}"
const CHEVRONS := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color;
void vertex() {
	// stands upright, turned to face you, and grows a little with distance
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - at;
	float size = clamp(length(to) / 9.0, 1.0, 2.6);
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.0001, 0.0, 0.0));
	vec3 p = at + (side * VERTEX.x + vec3(0.0, VERTEX.y + 0.36 + 0.03 * sin(TIME * 3.5), 0.0)) * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	vec2 p = vec2(abs(UV.x - 0.5) * 2.0, UV.y);
	float a = 0.0;
	float dark = 0.0;
	for (int i = 0; i < 2; i++) {
		float tip = 0.42 + float(i) * 0.4;
		float d = abs(p.y + p.x * 0.36 - tip);
		float on = 0.75 + 0.25 * sin(TIME * 5.0 - float(i) * 1.6);
		a = max(a, smoothstep(0.1, 0.08, d) * smoothstep(0.84, 0.8, p.x) * on);
		dark = max(dark, smoothstep(0.15, 0.12, d) * smoothstep(0.95, 0.9, p.x));
	}
	ALBEDO = mix(vec3(0.12, 0.07, 0.0), tint.rgb * 1.15, a);
	ALPHA = max(a * 0.95, dark * 0.6);
}"

static var _mats: Array[ShaderMaterial] = []
static var _eye_mesh: Mesh
static var _bolt_mesh: Mesh
static var _ring_mesh: Mesh

var _guide: Node3D
var _eye: MeshInstance3D
var _strop := false


## strop: hung on a loop of webbing rather than bolted on (whales object).
## narrow: no room for a plate, so it's on a single bolt.
func build(strop: bool, narrow: bool) -> void:
	_strop = strop
	if _mats.is_empty():
		for code: String in [HALO, CHEVRONS]:
			var m := ShaderMaterial.new()
			m.shader = Shader.new()
			m.shader.code = code
			m.set_shader_parameter("tint", GLOW)
			_mats.append(m)
		var kit := Props.custom_model("crane_rigging")
		if kit != null:
			_eye_mesh = _part(kit, "PadEye")
			_bolt_mesh = _part(kit, "EyeBolt")
			_ring_mesh = _part(kit, "Ring")
			kit.free()
	_guide = Node3D.new()
	add_child(_guide)
	var halo := PlaneMesh.new()
	halo.size = Vector2(0.7, 0.7)
	_guide_piece(halo, _mats[0]).position.y = 0.03
	var arrow := QuadMesh.new()
	arrow.size = Vector2(0.4, 0.48)
	var mi := _guide_piece(arrow, _mats[1])
	mi.custom_aabb = AABB(Vector3.ONE * -1.5, Vector3.ONE * 3.0)
	_eye = MeshInstance3D.new()
	_eye.mesh = _ring_mesh if strop else (_bolt_mesh if narrow else _eye_mesh)
	_eye.scale = Vector3.ONE * (0.5 if strop else 1.0)
	_eye.position.y = EYE_UP
	add_child(_eye)


static func _part(kit: Node3D, piece: String) -> Mesh:
	var mi := kit.find_child(piece, true, false) as MeshInstance3D
	return mi.mesh if mi != null else null


func _guide_piece(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guide.add_child(mi)
	return mi


func show_as(exposed: bool, rigged: bool) -> void:
	_guide.visible = exposed and not rigged
	_eye.visible = rigged


## Middle of the eye with its hole along z, and how far from there to the steel.
func eye() -> Array:
	var x := global_transform.orthonormalized()
	if _strop:
		return [x * Transform3D(Basis.IDENTITY, Vector3(0, EYE_UP - 0.0565, 0)), 0.0565]
	return [x * Transform3D(Basis.IDENTITY, Vector3(0, EYE_UP, 0)), EYE_HOLE]


## A model's own surface, in the space its parent sits in. Null if it's empty.
static func skin(model: Node3D) -> TriangleMesh:
	var faces := PackedVector3Array()
	var todo: Array = [[model, model.transform]]
	while not todo.is_empty():
		var n: Array = todo.pop_back()
		var mi := n[0] as MeshInstance3D
		if mi != null and mi.mesh != null:
			faces.append_array((n[1] as Transform3D) * mi.mesh.get_faces())
		for c in (n[0] as Node).get_children():
			if c is Node3D and (c as Node3D).visible:
				todo.append([c, (n[1] as Transform3D) * (c as Node3D).transform])
	var mesh := TriangleMesh.new()
	return mesh if not faces.is_empty() and mesh.create_from_faces(faces) else null


## How high a load stands all over, measured from the middle of its box on a
## grid of nx by nz spots that reaches its edges, for slings to drape on.
static func tops(mesh: TriangleMesh, centre: Vector3, half: Vector3, nx: int, nz: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(nx * nz)
	out.fill(half.y if mesh == null else -half.y)
	if mesh == null:
		return out
	for z in nz:
		for x in nx:
			var at := centre + Vector3(lerpf(-half.x, half.x, float(x) / (nx - 1)), half.y + 1.0, lerpf(-half.z, half.z, float(z) / (nz - 1)))
			var hit := mesh.intersect_ray(at, Vector3.DOWN)
			if not hit.is_empty():
				out[z * nx + x] = maxf((hit["position"] as Vector3).y - centre.y, -half.y)
	return out


## The same with every spot as high as the highest next to it.
static func spread(tops: PackedFloat32Array, nx: int, nz: int) -> PackedFloat32Array:
	var out := tops.duplicate()
	for z in nz:
		for x in nx:
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var i := x + d.x
				var j := z + d.y
				if i >= 0 and i < nx and j >= 0 and j < nz:
					out[z * nx + x] = maxf(out[z * nx + x], tops[j * nx + i])
	return out


## Finds the nearest good bit of surface to each point and how it faces, so
## eyes are bolted to something: [where, no room for a plate] for each. The
## eye's hole runs across the way the slings pull.
static func mounts(mesh: TriangleMesh, points: Array) -> Array:
	var solid := mesh != null
	var out: Array = []
	for pt in points:
		var p: Vector3 = pt[0]
		var flat := Vector3(p.x, 0, p.z)
		var inward := -flat.normalized() if flat.length() > 0.05 else Vector3.BACK
		var best := p - Vector3(0, EYE_UP, 0)
		var up := Vector3.UP
		var narrow := false
		var near := 1.0
		# straight down round about the point, then in from outside
		var rays: Array = []
		for x in range(-3, 4):
			for z in range(-3, 4):
				rays.append([Vector3(x, 0, z) * 0.065, Vector3.DOWN])
		for way: Vector3 in [Vector3(signf(inward.x), 0, 0), Vector3(0, 0, signf(inward.z)), inward]:
			if way.length() > 0.5:
				rays.append([Vector3.ZERO, way])
		for ray: Array in rays if solid else []:
			var way: Vector3 = ray[1]
			var hit := mesh.intersect_ray(p + ray[0] - way * 0.3, way)
			# nothing there, or too steep to bolt to
			if hit.is_empty() or absf((hit["normal"] as Vector3).dot(way)) < 0.6:
				continue
			var at: Vector3 = hit["position"]
			# a flat top is the better place to bolt to, if there's one close by
			var far := at.distance_to(p) * (1.0 if way == Vector3.DOWN else 1.5)
			if far + 0.02 >= near:
				continue
			var held := _held(mesh, at, way, inward)
			far += 0.025 * (4 - held) + 0.4 * (1.0 - absf((hit["normal"] as Vector3).dot(way)))
			if far < near:
				near = far
				best = at
				narrow = held < 4
				up = _facing(mesh, at, way)
		var along := inward if absf(up.y) > 0.6 else Vector3.UP
		along = (along - up * along.dot(up)).normalized()
		out.append([Transform3D(Basis(along, up, along.cross(up)), best), narrow])
	return out


## How many corners of a plate would be sat on something here.
static func _held(mesh: TriangleMesh, at: Vector3, way: Vector3, inward: Vector3) -> int:
	var a := (inward if absf(way.y) > 0.5 else Vector3.UP) * 0.085
	var b := way.cross(a).normalized() * 0.05
	var n := 0
	for o: Vector3 in [a + b, a - b, -a + b, -a - b]:
		var hit := mesh.intersect_ray(at + o - way * 0.1, way)
		if not hit.is_empty() and absf(((hit["position"] as Vector3) - at).dot(way)) < 0.03:
			n += 1
	return n


## Which way the surface faces round a spot, smoothing over seams and rivets.
static func _facing(mesh: TriangleMesh, at: Vector3, way: Vector3) -> Vector3:
	var a := way.cross(Vector3.UP if absf(way.y) < 0.5 else Vector3.RIGHT).normalized()
	var b := way.cross(a)
	var sum := Vector3.ZERO
	for o: Vector3 in [Vector3.ZERO, a, -a, b, -b]:
		var hit := mesh.intersect_ray(at + o * 0.05 - way * 0.1, way)
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(at) < 0.12:
			var n: Vector3 = hit["normal"]
			sum += n if n.dot(way) < 0.0 else -n
	var out := sum.normalized() if sum.length() > 0.1 else -way
	# don't let a rounded edge tip it right over
	return out.slerp(-way, 0.5).normalized()
