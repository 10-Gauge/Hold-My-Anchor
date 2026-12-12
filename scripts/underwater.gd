class_name Underwater
extends Node
## What it's like with your head under: the light goes blue-green and dims as
## you go down, you can only see so far, sun shafts slant down from the
## surface, specks drift past, sound goes dull, bubbles trail off you, and a
## ring of air by the crosshair shows how long your breath will last.
##
## Runs after everything else each frame (the scenery sets the fog for the
## above-water mist; this takes over while the camera's under).

var world: Node

var _under := false
var _saved := {}
var _overlay: ColorRect
var _overlay_mat: ShaderMaterial
var _gauge: _BreathGauge
var _snow: CPUParticles3D
var _bubbles: CPUParticles3D
var _shafts: Node3D
var _shaft_mat: ShaderMaterial
var _lowpass: AudioEffectLowPassFilter
var _lowpass_bus := -1
var _bubble_t := 0.0
## a diver's lamp on the brow: comes on by itself once it gets gloomy
var _torch: SpotLight3D
## 0..1, eased: how far in under a deck or a hull the diver is
var _roofed := 0.0
var _t := 0.0


func _ready() -> void:
	process_priority = 100
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_mat = ShaderMaterial.new()
	_overlay_mat.shader = load("res://shaders/underwater_overlay.gdshader")
	_overlay.material = _overlay_mat
	_overlay.visible = false
	layer.add_child(_overlay)
	_gauge = _BreathGauge.new()
	_gauge.set_anchors_preset(Control.PRESET_CENTER)
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_gauge)
	_snow = _make_snow()
	add_child(_snow)
	_bubbles = _make_bubbles()
	add_child(_bubbles)
	_shafts = _make_shafts()
	add_child(_shafts)
	_torch = SpotLight3D.new()
	_torch.light_color = Color(1.0, 0.95, 0.85)
	_torch.spot_range = 22.0
	_torch.spot_angle = 28.0
	_torch.spot_attenuation = 0.8
	_torch.light_volumetric_fog_energy = 0.0
	_torch.shadow_enabled = false
	_torch.visible = false
	add_child(_torch)
	var bus := AudioServer.get_bus_index("SFX")
	if bus >= 0:
		_lowpass = AudioEffectLowPassFilter.new()
		_lowpass.cutoff_hz = 900.0
		_lowpass.resonance = 0.6
		AudioServer.add_bus_effect(bus, _lowpass)
		_lowpass_bus = bus
		AudioServer.set_bus_effect_enabled(bus, AudioServer.get_bus_effect_count(bus) - 1, false)


func _exit_tree() -> void:
	_set_lowpass(false)
	if _under:
		_restore()


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var env: Environment = world.scenery.environment if world != null and world.scenery != null else null
	if cam == null or env == null:
		return
	var c := cam.global_position
	var surface: float = world.water_surface_at(c)
	var depth := surface - c.y
	var under := depth > 0.03
	if under != _under:
		_under = under
		if under:
			_save(env)
		else:
			_restore()
		_overlay.visible = under
		_snow.emitting = under
		_shafts.visible = under
		_set_lowpass(under)
	var me = world.local_player()
	if me != null:
		_gauge.breath = float(me.breath)
		_gauge.under = under and me.swimming
	# swum out off the shelf at low tide: the drained tide sheet lies below
	# the open sea's surface here, so keep it out of sight while under
	world.hide_tide_sheet(under and world.water_level_at(c) > world.water_level() + 0.05)
	if not under:
		_bubbles.emitting = false
		_torch.visible = false
		return
	var look: Array = SeaAreas.water_look(world.scenery.site) if world.scenery.site >= 0 else SeaAreas.water_look(-1)
	var col: Color = look[0]
	var vis: float = look[1]
	var fall: float = look[2]
	# the deeper you go, the less light gets down
	var light := exp(-maxf(depth, 0.0) * fall)
	var fog_col := col * lerpf(0.25, 1.0, light)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = fog_col
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.25 * light
	env.fog_density = 2.2 / maxf(vis * lerpf(0.6, 1.0, light), 4.0)
	env.fog_sky_affect = 1.0
	env.fog_height_density = 0.0
	env.fog_aerial_perspective = 0.0
	env.volumetric_fog_enabled = false
	_overlay_mat.set_shader_parameter("tint", col)
	_overlay_mat.set_shader_parameter("light", light)
	_overlay_mat.set_shader_parameter("depth", depth)
	var under_mat := world.water_underside_material() as ShaderMaterial
	if under_mat != null:
		under_mat.set_shader_parameter("mirror_color", col * 0.8)
	var sea_under := world.scenery.sea_underside_material() as ShaderMaterial
	if sea_under != null:
		sea_under.set_shader_parameter("mirror_color", col * 0.8)
	# the lamp: off near the top, up to full strength where the light's gone
	var gloom := clampf((0.75 - light) / 0.5, 0.0, 1.0)
	# and inside a wreck, where no sun gets in however shallow it is
	var q := PhysicsRayQueryParameters3D.create(c, c + Vector3(0.0, 14.0, 0.0))
	q.collide_with_areas = false
	var me_body = world.local_player()
	if me_body is CollisionObject3D:
		q.exclude = [(me_body as CollisionObject3D).get_rid()]
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	_roofed = move_toward(_roofed, 1.0 if not hit.is_empty() else 0.0, delta * 1.5)
	gloom = maxf(gloom, _roofed)
	_torch.visible = gloom > 0.01
	_torch.light_energy = 3.5 * gloom
	_torch.global_transform = cam.global_transform.translated_local(Vector3(0.15, 0.1, 0.0))
	# specks and sun shafts hang about the camera
	_snow.global_position = c
	_snow.color = Color(col.lightened(0.6), 0.5)
	_shafts.global_position = Vector3(c.x, surface, c.z)
	_shaft_mat.set_shader_parameter("strength", 0.55 * clampf(light * 1.4, 0.0, 1.0))
	_shaft_mat.set_shader_parameter("tint", col.lightened(0.55))
	for s in _shafts.get_children():
		var sh := s as Node3D
		var k := float(sh.get_meta("k"))
		sh.position.x = sin(_t * 0.05 + k * 2.3) * 10.0 + cos(k * 5.1) * 8.0
		sh.position.z = cos(_t * 0.04 + k * 1.7) * 10.0 + sin(k * 3.7) * 8.0
	# a breath out now and then, and a stream of them when you're bursting
	_bubbles.global_position = c + cam.global_basis * Vector3(0, -0.15, -0.35)
	_bubble_t -= delta
	if me != null and me.swimming and _bubble_t <= 0.0:
		_bubble_t = randf_range(2.2, 4.0) if float(me.breath) > 0.25 else 0.4
		_bubbles.restart()
		_bubbles.emitting = true


func _save(env: Environment) -> void:
	_saved = {"fog_enabled": env.fog_enabled, "fog_mode": env.fog_mode, "fog_light_color": env.fog_light_color,
		"fog_light_energy": env.fog_light_energy, "fog_sun_scatter": env.fog_sun_scatter, "fog_density": env.fog_density,
		"fog_sky_affect": env.fog_sky_affect, "fog_height_density": env.fog_height_density,
		"fog_aerial_perspective": env.fog_aerial_perspective, "volumetric_fog_enabled": env.volumetric_fog_enabled}


func _restore() -> void:
	var env: Environment = world.scenery.environment if world != null and world.scenery != null else null
	if env == null or _saved.is_empty():
		return
	for k in _saved:
		env.set(k, _saved[k])
	_saved = {}


func _set_lowpass(on: bool) -> void:
	if _lowpass_bus < 0 or _lowpass == null:
		return
	for i in AudioServer.get_bus_effect_count(_lowpass_bus):
		if AudioServer.get_bus_effect(_lowpass_bus, i) == _lowpass:
			AudioServer.set_bus_effect_enabled(_lowpass_bus, i, on)
			return


func _make_snow() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 260
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9, 6, 9)
	p.direction = Vector3(0, -1, 0)
	p.spread = 30.0
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.12
	p.gravity = Vector3(0, -0.02, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.025)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	return p


func _make_bubbles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 2.2
	p.one_shot = true
	p.explosiveness = 0.75
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 18.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, 1.4, 0)
	p.damping_min = 0.4
	p.damping_max = 0.8
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.07
	s.radial_segments = 8
	s.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.97, 1.0, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 1.0
	m.rim_enabled = true
	m.rim = 1.0
	s.material = m
	p.mesh = s
	return p


func _make_shafts() -> Node3D:
	var root := Node3D.new()
	root.name = "SunShafts"
	root.visible = false
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = load("res://shaders/sun_shaft.gdshader")
	for k in 9:
		var shaft := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.6 + (k % 3) * 0.35
		cyl.bottom_radius = cyl.top_radius * 2.2
		cyl.height = 30.0
		cyl.cap_top = false
		cyl.cap_bottom = false
		cyl.radial_segments = 10
		shaft.mesh = cyl
		shaft.material_override = _shaft_mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shaft.set_meta("k", float(k))
		# leaning the way the sun comes in
		var pivot := Node3D.new()
		pivot.set_meta("k", float(k))
		pivot.rotation = Vector3(0.22, 0.6, 0.0)
		shaft.position.y = -15.0
		pivot.add_child(shaft)
		root.add_child(pivot)
	return root


## A ring by the crosshair that empties as your breath runs out.
class _BreathGauge:
	extends Control
	var breath := 1.0
	var under := false
	var _shown := 0.0

	func _process(delta: float) -> void:
		var want := 1.0 if under or breath < 0.99 else 0.0
		_shown = move_toward(_shown, want, delta * 3.0)
		queue_redraw()

	func _draw() -> void:
		if _shown <= 0.01:
			return
		var c := Vector2(0, 0)
		var r := 34.0
		var low := breath < 0.3
		var col := Color(0.55, 0.9, 1.0, 0.85 * _shown) if not low else Color(1.0, 0.45, 0.3, (0.6 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.008))) * _shown)
		draw_arc(c, r, 0.0, TAU, 48, Color(0, 0, 0, 0.3 * _shown), 6.0, true)
		draw_arc(c, r, -PI / 2, -PI / 2 + TAU * clampf(breath, 0.0, 1.0), 48, col, 4.0, true)
		# little bubbles round the ring, one for each bit of air left
		var n := int(ceil(breath * 8.0))
		for i in n:
			var a := -PI / 2 + TAU * (float(i) + 0.5) / 8.0
			draw_circle(c + Vector2(cos(a), sin(a)) * (r + 11.0), 3.2, Color(col, col.a * 0.8))
