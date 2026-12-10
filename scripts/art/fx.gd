class_name Fx
## One-shot particle bursts. Each one cleans itself up when it's done.

static func _burst(parent: Node, pos: Vector3, amount: int, lifetime: float, mesh: Mesh,
		colors: Gradient, velocity: Vector2, spread: float, gravity: Vector3, scale_range: Vector2) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = lifetime
	p.mesh = mesh
	p.direction = Vector3.UP
	p.spread = spread
	p.gravity = gravity
	p.initial_velocity_min = velocity.x
	p.initial_velocity_max = velocity.y
	p.scale_amount_min = scale_range.x
	p.scale_amount_max = scale_range.y
	p.angular_velocity_min = -360
	p.angular_velocity_max = 360
	p.color_initial_ramp = colors
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.7, Color(1, 1, 1, 1))
	p.color_ramp = fade
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	parent.get_tree().create_timer(lifetime + 0.5).timeout.connect(p.queue_free)
	return p


static func _blob_mesh(radius: float, unshaded: bool = false) -> Mesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 1.6
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.3
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	return m


static func _flake_mesh(size: float) -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3(size, size * 0.15, size * 0.6)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	return m


static func _grad(colors: Array) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, colors[0])
	g.set_color(1, colors[colors.size() - 1])
	for i in range(1, colors.size() - 1):
		g.add_point(float(i) / (colors.size() - 1), colors[i])
	return g


## A shovelful of wet mud flung up.
static func mud(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 14, 0.9, _blob_mesh(0.07),
		_grad([Color(0.25, 0.18, 0.12), Color(0.4, 0.3, 0.2)]),
		Vector2(2.5, 4.5), 35.0, Vector3(0, -12, 0), Vector2(0.6, 1.5))


## The mud letting go of something big.
static func splash(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 60, 1.6, _blob_mesh(0.12),
		_grad([Color(0.22, 0.16, 0.1), Color(0.45, 0.35, 0.25), Color(0.5, 0.6, 0.6)]),
		Vector2(3.0, 8.0), 70.0, Vector3(0, -12, 0), Vector2(0.6, 2.2))


## Something shiny turned up.
static func sparkle(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 20, 1.0, _blob_mesh(0.04, true),
		_grad([Color(1.0, 0.9, 0.4), Color(1.0, 1.0, 0.85)]),
		Vector2(1.0, 2.5), 60.0, Vector3(0, -1.5, 0), Vector2(0.5, 1.4))


## Heavy thing hits the deck.
static func dust(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 24, 1.2, _blob_mesh(0.15, true),
		_grad([Color(0.75, 0.68, 0.58, 0.6), Color(0.6, 0.55, 0.5, 0.5)]),
		Vector2(1.0, 2.5), 85.0, Vector3(0, 0.3, 0), Vector2(0.8, 2.0))


## Haul delivered.
static func confetti(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 80, 2.5, _flake_mesh(0.12),
		_grad([Color(0.95, 0.3, 0.25), Color(0.98, 0.8, 0.2), Color(0.3, 0.7, 0.4), Color(0.25, 0.55, 0.9)]),
		Vector2(5.0, 10.0), 40.0, Vector3(0, -5, 0), Vector2(0.7, 1.4))
