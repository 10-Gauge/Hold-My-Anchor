extends Node3D
## What gives a buried wreck away at high tide: air still working its way out
## of it, so a thin fizz of bubbles breaks the surface above it and the
## stirred-up silt leaves a faint muddy stain on the water. Nothing marks it
## out for you; you have to read the sea.

const MIN_DEPTH := 0.4  # any shallower and the hump shows for itself

var world: Node
var _seeps := {}  # salvage instance id -> Node3D
var _stain_mat: StandardMaterial3D
var _pop_mesh: SphereMesh


func _ready() -> void:
	_stain_mat = StandardMaterial3D.new()
	_stain_mat.albedo_color = Color(0.33, 0.27, 0.17, 0.32)
	_stain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_stain_mat.render_priority = 2
	_stain_mat.albedo_texture = _soft_disc()
	_pop_mesh = SphereMesh.new()
	_pop_mesh.radius = 0.07
	_pop_mesh.height = 0.08
	_pop_mesh.radial_segments = 8
	_pop_mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.97, 1.0, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.rim_enabled = true
	m.rim = 1.0
	m.render_priority = 3
	_pop_mesh.material = m


func _process(_delta: float) -> void:
	if world == null:
		return
	var seen := {}
	for s in world.salvage:
		if not is_instance_valid(s) or not s.active or not s.buried or s.kind == "whale":
			continue
		var at: Vector3 = s.global_position
		var surface: float = world.water_surface_at(at)
		var depth: float = surface - at.y
		var id: int = s.get_instance_id()
		var n: Node3D = _seeps.get(id) as Node3D
		if depth < MIN_DEPTH:
			if n != null:
				n.visible = false
			continue
		if n == null:
			n = _make(s)
			_seeps[id] = n
		n.visible = true
		n.global_position = Vector3(at.x, surface + 0.1, at.z)
		seen[id] = true
	for id in _seeps.keys():
		if not seen.has(id):
			var n: Node3D = _seeps[id]
			if n.visible:
				n.visible = false
			if not is_instance_id_valid(id):
				n.queue_free()
				_seeps.erase(id)


func _make(s: Node) -> Node3D:
	var root := Node3D.new()
	root.name = "Seep"
	add_child(root)
	var size: Vector3 = s.size
	var r := clampf(maxf(size.x, size.z) * 0.55, 1.2, 3.2)
	var stain := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(r * 2.0, r * 2.0 * 0.8)
	q.orientation = PlaneMesh.FACE_Y
	stain.mesh = q
	stain.material_override = _stain_mat
	stain.rotation.y = randf() * TAU
	stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(stain)
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 0.9
	p.randomness = 1.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r * 0.35
	p.direction = Vector3.UP
	p.spread = 10.0
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.08
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.2))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	p.mesh = _pop_mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(p)
	return root


## A round blot that fades out to nothing at its rim.
static func _soft_disc() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	return ImageTexture.create_from_image(img)
