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


## A rough little lump of mud, coloured as given (the plain blobs come out paler).
static func _clod_mesh(radius: float) -> Mesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 1.3
	m.radial_segments = 9
	m.rings = 5
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.95
	mat.metallic_specular = 0.2
	mat.disable_receive_shadows = true  # in our own shadow they went black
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


## A shovelful of wet mud flung up: a handful of lumps in a spray of crumbs.
static func mud(parent: Node, pos: Vector3) -> void:
	var cols := _grad([Color(0.4, 0.31, 0.23), Color(0.58, 0.47, 0.35)])
	_burst(parent, pos, 9, 0.9, _clod_mesh(0.026), cols,
		Vector2(2.2, 3.8), 30.0, Vector3(0, -12, 0), Vector2(0.7, 1.5))
	_burst(parent, pos, 34, 0.8, _clod_mesh(0.009), cols,
		Vector2(2.0, 4.6), 42.0, Vector3(0, -12, 0), Vector2(0.6, 1.6))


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
	_burst(parent, pos, 12, 0.6, _blob_mesh(0.09, true),
		_grad([Color(0.78, 0.7, 0.6, 0.45), Color(0.65, 0.6, 0.55, 0.3)]),
		Vector2(0.8, 1.8), 85.0, Vector3(0, 0.4, 0), Vector2(0.6, 1.3))


## Haul delivered.
static func confetti(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 80, 2.5, _flake_mesh(0.12),
		_grad([Color(0.95, 0.3, 0.25), Color(0.98, 0.8, 0.2), Color(0.3, 0.7, 0.4), Color(0.25, 0.55, 0.9)]),
		Vector2(5.0, 10.0), 40.0, Vector3(0, -5, 0), Vector2(0.7, 1.4))


## A soft burst of mud the colour of the flats, right over a bite, full on
## the first frame and gone in a third of a second.
static func mud_puff(parent: Node, pos: Vector3, radius: float = 0.6) -> void:
	var p := _burst(parent, pos + Vector3(0, 0.05, 0), 22, 0.35, _blob_mesh(0.16 * radius / 0.6, true),
		_grad([Color(0.5, 0.4, 0.29, 0.9), Color(0.62, 0.52, 0.4, 0.8)]),
		Vector2(0.4, 1.4), 85.0, Vector3(0, -2.0, 0), Vector2(1.2, 2.4))
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius * 0.7
	p.explosiveness = 1.0


## Crumbs kicked up where the blade goes in, on top of the spray.
static func mud_chunks(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 20, 0.8, _clod_mesh(0.015),
		_grad([Color(0.38, 0.3, 0.22), Color(0.55, 0.45, 0.34)]),
		Vector2(1.4, 3.0), 50.0, Vector3(0, -14, 0), Vector2(0.5, 1.5))


## A little puff and twinkle when a find is picked up.
static func pickup(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 10, 0.5, _blob_mesh(0.04, true),
		_grad([Color(1.0, 0.95, 0.6), Color(1.0, 0.8, 0.3)]),
		Vector2(1.2, 2.4), 80.0, Vector3(0, -2, 0), Vector2(0.6, 1.2))


## "+$600" floating up from where the money was made.
static func cash_text(parent: Node, pos: Vector3, amount: int) -> void:
	if amount <= 0:
		return
	var label := Label3D.new()
	label.text = "+%s" % UIKit.cash(amount)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 96 if amount >= 100 else 64
	label.pixel_size = 0.006
	label.outline_size = 22
	label.modulate = Color(1.0, 0.85, 0.25)
	label.outline_modulate = Color(0.25, 0.12, 0.02)
	var font = UIKit.heading_font()
	if font != null:
		label.font = font
	parent.add_child(label)
	label.global_position = pos
	label.scale = Vector3.ONE * 0.2
	var tw := label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "scale", Vector3.ONE * 1.15, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "global_position", pos + Vector3(0, 1.6, 0), 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(label, "modulate:a", 0.0, 0.4)
	tw.tween_property(label, "outline_modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(label.queue_free)


static func _coin_mesh() -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.07
	m.bottom_radius = 0.07
	m.height = 0.018
	m.radial_segments = 10
	m.rings = 1
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = 0.85
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color(0.6, 0.42, 0.05)
	mat.emission_energy_multiplier = 0.6
	m.material = mat
	return m


## Gold coins spinning up out of the mud and tumbling back down.
static func coins(parent: Node, pos: Vector3, count: int = 6) -> void:
	var gold := _grad([Color(1.0, 0.85, 0.3), Color(1.0, 0.72, 0.15)])
	var p := _burst(parent, pos, count, 1.1, _coin_mesh(), gold, Vector2(3.5, 5.5), 28.0, Vector3(0, -14, 0), Vector2(0.9, 1.3))
	p.angular_velocity_min = -900
	p.angular_velocity_max = 900


## A small "+$1" that hops up and fades, for the little stuff.
static func small_cash(parent: Node, pos: Vector3, text: String, color: Color = Color(1.0, 0.85, 0.25)) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 48
	label.pixel_size = 0.005
	label.outline_size = 16
	label.modulate = color
	label.outline_modulate = Color(0.25, 0.12, 0.02)
	var font = UIKit.heading_font()
	if font != null:
		label.font = font
	parent.add_child(label)
	label.global_position = pos
	label.scale = Vector3.ONE * 0.3
	var tw := label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "global_position", pos + Vector3(randf_range(-0.3, 0.3), 1.0, 0), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(label, "modulate:a", 0.0, 0.3)
	tw.tween_property(label, "outline_modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(label.queue_free)


## Something big going into the sea: a crown of spray streaks thrown up
## and falling back, a few heavier drops, and a patch of foam left on top.
static func splash_water(parent: Node, pos: Vector3) -> void:
	var p := _burst(parent, pos, 46, 1.1, spray_mesh(0.05, 0.5),
		_grad([Color(0.9, 0.97, 1.0, 0.85), Color(0.75, 0.9, 0.95, 0.6)]),
		Vector2(3.0, 7.0), 38.0, Vector3(0, -11, 0), Vector2(0.7, 1.5))
	p.particle_flag_align_y = true
	p.angular_velocity_min = 0.0
	p.angular_velocity_max = 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.6
	p.emission_ring_inner_radius = 0.3
	p.emission_ring_height = 0.05
	_burst(parent, pos, 14, 0.9, _blob_mesh(0.05, true),
		_grad([Color(0.9, 0.97, 1.0, 0.8), Color(0.7, 0.88, 0.95, 0.6)]),
		Vector2(1.5, 4.0), 50.0, Vector3(0, -11, 0), Vector2(0.5, 1.2))
	foam_patch(parent, pos + Vector3(0, -0.45, 0), 2.6, 3.0)


## A thin streak of spray that stretches along the way it's flying (give the
## particles particle_flag_align_y), soft at both ends.
static func spray_mesh(width: float, length: float) -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(width, length)
	var tex := GradientTexture2D.new()
	tex.width = 16
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = _grad([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	q.material = m
	return q


static var _foam_mat: ShaderMaterial


## The white-water material (shaders/foam.gdshader): one noise for the
## big shapes of the foam, one for the lace at its edges.
static func foam_material() -> ShaderMaterial:
	if _foam_mat == null:
		_foam_mat = ShaderMaterial.new()
		_foam_mat.shader = load("res://shaders/foam.gdshader")
		var big := FastNoiseLite.new()
		big.noise_type = FastNoiseLite.TYPE_CELLULAR
		big.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		big.frequency = 0.03
		big.fractal_type = FastNoiseLite.FRACTAL_FBM
		big.fractal_octaves = 3
		# warped, so the cells smear into streaks and lace, not bubbles
		big.domain_warp_enabled = true
		big.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
		big.domain_warp_amplitude = 40.0
		big.domain_warp_frequency = 0.02
		var lace := FastNoiseLite.new()
		lace.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		lace.frequency = 0.06
		lace.fractal_octaves = 4
		for e in [["noise_tex", big], ["detail_tex", lace]]:
			var t := NoiseTexture2D.new()
			t.width = 256
			t.height = 256
			t.seamless = true
			t.normalize = true
			t.noise = e[1]
			t.generate_mipmaps = true
			_foam_mat.set_shader_parameter(e[0], t)
	return _foam_mat


## A flat square of white water lying on the sea (y up), one metre across.
static func foam_mesh() -> PlaneMesh:
	var m := PlaneMesh.new()
	m.size = Vector2(1.0, 1.0)
	m.material = foam_material()
	return m


## A patch of foam on the water that spreads, tears up and goes.
static func foam_patch(parent: Node, pos: Vector3, size: float = 2.0, life: float = 2.5) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = foam_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3.ONE * size * 0.5
	mi.set_instance_shader_parameter("seed", randf() * 10.0)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * size, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(v: float) -> void: mi.set_instance_shader_parameter("age", v), 0.0, 1.0, life)
	tw.chain().tween_callback(mi.queue_free)


## Fine muddy spray where the water jet cuts in, close enough to be in your face.
static func jet_spray(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 90, 0.55, _blob_mesh(0.016, true),
		_grad([Color(0.85, 0.93, 1.0, 0.75), Color(0.7, 0.78, 0.8, 0.6), Color(0.5, 0.4, 0.3, 0.7)]),
		Vector2(1.5, 4.2), 55.0, Vector3(0, -12, 0), Vector2(0.5, 1.5))


## A gull meeting the business end of a shotgun.
static func feathers(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 26, 2.4, _flake_mesh(0.1),
		_grad([Color(1.0, 1.0, 1.0), Color(0.85, 0.85, 0.88), Color(0.6, 0.6, 0.62)]),
		Vector2(1.5, 4.0), 180.0, Vector3(0, -1.2, 0), Vector2(0.6, 1.4))


## Muzzle flash and a puff of smoke.
static func muzzle(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 8, 0.12, _blob_mesh(0.07, true),
		_grad([Color(1.0, 0.95, 0.6), Color(1.0, 0.55, 0.15)]),
		Vector2(1.0, 3.0), 25.0, Vector3.ZERO, Vector2(0.8, 1.6))
	_burst(parent, pos, 10, 1.2, _blob_mesh(0.1, true),
		_grad([Color(0.85, 0.85, 0.82, 0.55), Color(0.6, 0.6, 0.6, 0.25)]),
		Vector2(0.3, 1.0), 60.0, Vector3(0, 0.8, 0), Vector2(0.8, 1.8))


## Getting patched up with the med kit.
static func heal(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 22, 1.2, _blob_mesh(0.05, true),
		_grad([Color(1.0, 1.0, 1.0), Color(0.5, 1.0, 0.55), Color(1.0, 0.35, 0.35)]),
		Vector2(0.6, 1.8), 70.0, Vector3(0, 1.5, 0), Vector2(0.6, 1.4))


## A dollop of mud and seawater pouring off something hanging from the crane.
static func drip(parent: Node, pos: Vector3) -> void:
	var p := _burst(parent, pos, 5, 1.1, _blob_mesh(0.06),
		_grad([Color(0.24, 0.17, 0.11), Color(0.36, 0.3, 0.22), Color(0.45, 0.52, 0.5)]),
		Vector2(0.2, 0.8), 25.0, Vector3(0, -14, 0), Vector2(0.6, 1.6))
	p.direction = Vector3.DOWN
	p.explosiveness = 0.3


## Shackle pins rattling home as a sling goes on.
static func rig(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 8, 0.5, _flake_mesh(0.05),
		_grad([Color(1.0, 0.85, 0.3), Color(1.0, 0.6, 0.2)]),
		Vector2(1.5, 3.0), 60.0, Vector3(0, -6, 0), Vector2(0.6, 1.2))


static var _ripple_mat: StandardMaterial3D


## A ring of foam spreading out on the water and fading: someone swimming,
## wading or plopping into the sea.
static func ripple(parent: Node, pos: Vector3, size: float = 1.0, life: float = 1.6) -> void:
	if _ripple_mat == null:
		_ripple_mat = StandardMaterial3D.new()
		_ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ripple_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.7)
		_ripple_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	tm.rings = 24
	tm.ring_segments = 4
	var ring := MeshInstance3D.new()
	ring.mesh = tm
	ring.material_override = _ripple_mat.duplicate()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = pos
	ring.scale = Vector3(size * 0.4, 0.15, size * 0.4)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(size * 2.4, 0.15, size * 2.4), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(ring.material_override, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(ring.queue_free)


## A firework bursting in the sky: a glowing ball of sparks that droops as it fades.
static func firework(parent: Node, pos: Vector3, color: Color) -> void:
	var p := _burst(parent, pos, 170, 2.4, _blob_mesh(0.2, true),
		_grad([color.lightened(0.4), color, color.darkened(0.2)]),
		Vector2(11.0, 15.0), 180.0, Vector3(0, -3.5, 0), Vector2(0.6, 1.2))
	p.damping_min = 3.0
	p.damping_max = 4.5
	var flash := OmniLight3D.new()
	flash.light_color = color
	flash.light_energy = 6.0
	flash.omni_range = 40.0
	parent.add_child(flash)
	flash.global_position = pos
	var tw := flash.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.9)
	tw.tween_callback(flash.queue_free)
