extends CharacterBody3D
## A sailor. Each peer owns and moves its own sailor and broadcasts where it
## is; everybody else just smooths toward the latest position.

const SPEED := 5.0
const SPRINT := 1.75  # no stamina, run as much as you like
const JUMP_VELOCITY := 5.2
const GRAVITY := 14.0
const EYE_HEIGHT := 1.55
## Deeper than this and you're swimming, not wading.
const SWIM_DEPTH := 1.25
const SWIM_SPEED := 2.6
const LADDER_SPEED := 1.8
## seconds of air with your head under
const BREATH_SECONDS := 40.0  # long enough to reach a wreck's hold and the trench floor
const DIVE_SPEED := 4.2  # kicking down hard, faster than paddling along the top
const SURFACE_SPEED := 5.0  # out of air: straight up
const SEND_RATE := 20.0
const DIG_REACH := 3.6
const SIGNALS := ["UP!", "DOWN!", "LEFT!", "RIGHT!", "STOP!", "WIGGLE IT!"]

var peer_id := 1
var display_name := "Sailor"
var crew_color := Color.WHITE
var world: Node  # set by world.gd before add_child
var character := -1  # index into Crew.CHARACTERS, -1 until they've picked
var look: Dictionary = {}  # what they're wearing from the sea chest

var camera: Camera3D
var _head: Node3D
var _pitch := 0.0
var _send_accum := 0.0
var _was_seated := false
var _cab_yaw_was := 0.0
var _was_helm := false
## F at the wheel or in the digger: a camera up behind the boat (or the digger)
## looking where she's going. The mouse swings it round.
var _chase: Camera3D
var _chase_on := false
var _chase_yaw0 := 0.0
const CHASE_HELM := [Vector3(0, 8.5, -18.0), Vector3(0, 3.0, 12.0)]  # eye, aim, in the barge's frame (bow is +z)
const CHASE_DIGGER := [Vector3(0, 4.2, -8.0), Vector3(0, 1.2, 4.0)]
var _was_digger := false
var _was_wet := false
var swimming := false
## 0..1 of a lungful, while your head's under
var breath := 1.0
var _gasping := false
var _on_ladder := false
var _ripple_t := 0.0
var _has_net_state := false
var _target_pos := Vector3.ZERO
var _target_yaw := 0.0
var _name_label: Label3D
var _signal_label: Label3D
var _signal_timer := 0.0
var _model: SailorModel
var _walk_phase := 0.0
var _walk_amount := 0.0
var _last_anim_pos := Vector3.ZERO
var _dig_t := 0.0
var _dig_aim := Vector3.ZERO
var _hard_ground_ms := -10000
var _pick_t := 0.0
var _cheer_t := 0.0
const CHEER_TIME := 1.8
var _anim_vy := 0.0
const PICK_ANIM_TIME := 0.7
var _t := 0.0
var _shake := 0.0
var _last_step := 0
var _air_t := 0.0
const DIG_ANIM_TIME := 0.8  # one full shovelful: stab, lever, lift, toss
const SHOT_COOLDOWN := 0.75

var knocked := false  # flat out, seeing stars, until the host revives us
var _bubble: Node3D
var _bubble_label: Label3D
var _bubble_back: MeshInstance3D
var _bubble_t := 0.0
var _voice: AudioStreamPlayer3D
const BUBBLE_SHADER := """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec2 size = vec2(2.0, 0.5);
uniform float fade = 1.0;
float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV - 0.5) * size;
	p.y = -p.y;
	float tail_h = 0.18;
	vec2 body = vec2(size.x * 0.5, size.y * 0.5 - tail_h * 0.5);
	float d = box(p - vec2(0.0, tail_h * 0.5), body, 0.14);
	// a little tail pointing down at whoever's talking
	float ty = (p.y + size.y * 0.5) / tail_h;
	float c = -size.x * 0.12 + (1.0 - ty) * 0.09;
	float tail = max(abs(p.x - c) - 0.13 * ty, max(-ty, ty - 1.2) * tail_h);
	d = min(d, tail);
	float edge = smoothstep(0.0, -0.012, d);
	float rim = smoothstep(-0.035, -0.022, d);
	ALBEDO = mix(vec3(0.98, 0.95, 0.86), vec3(0.18, 0.12, 0.08), rim);
	ALPHA = edge * fade;
}"""
static var _bubble_mat_shader: Shader
var _knock_k := 0.0
var _shove := Vector3.ZERO
const SHOVE_FADE := 9.0  # m/s of a shove lost each second
var _stars: Node3D
var _gun: Node3D
## the spade in our own hands (first person only)
var _view: ShovelView
var _gun_kick := 0.0
var _shot_cd := 0.0
var _splat: Node3D
var _splat_t := 0.0
var _hp_root: Node3D
var _hp_fill: MeshInstance3D
var _hp_fill_mesh: QuadMesh
var _hp_shown := 1.0
var _hp_target := 1.0
const HP_BAR_W := 0.62


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	collision_mask = 1 | Solid.CREW_ONLY
	shape.shape = capsule
	shape.position = Vector3(0, 0.85, 0)
	add_child(shape)

	_build_body()

	_name_label = Label3D.new()
	_name_label.text = display_name
	_name_label.position = Vector3(0, _model.top_height() + 0.3, 0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 48
	_name_label.pixel_size = 0.004
	_name_label.outline_size = 12
	# shown through walls and wrecks so you can always find your crew
	_name_label.no_depth_test = true
	_name_label.render_priority = 3
	_name_label.outline_render_priority = 2
	_fade_up_close(_name_label)
	add_child(_name_label)

	_signal_label = Label3D.new()
	_signal_label.position = Vector3(0, _model.top_height() + 0.75, 0)
	_signal_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_signal_label.no_depth_test = true
	_signal_label.font_size = 96
	_signal_label.pixel_size = 0.005
	_signal_label.outline_size = 24
	_signal_label.modulate = Color(1, 0.9, 0.3)
	_signal_label.visible = false
	add_child(_signal_label)

	if not is_multiplayer_authority():
		_build_health_bar()

	if is_multiplayer_authority():
		camera = Camera3D.new()
		camera.position = Vector3(0, EYE_HEIGHT, 0)
		camera.fov = Settings.fov()
		# the camera hangs off a pivot at the feet that keeps the view level
		# with the horizon when the barge isn't (see _process)
		_head = Node3D.new()
		_head.name = "Head"
		add_child(_head)
		_head.add_child(camera)
		camera.make_current()
		Settings.changed.connect(func() -> void: camera.fov = Settings.fov())
		_name_label.visible = false
		_build_view()
	_target_pos = global_position
	_last_anim_pos = global_position


func _build_view() -> void:
	if camera == null:
		return
	if _view != null:
		_view.queue_free()
	_view = ShovelView.new()
	_view.name = "ShovelView"
	camera.add_child(_view)
	_view.build(_model.skin_color if _model != null else Color(0.9, 0.7, 0.55), _model.sleeve_color if _model != null else crew_color,
		_model.first_person_arms() if _model != null else null)
	_view.bit.connect(_on_blade_bit)
	_view.tossed.connect(_on_clod_tossed)


func _process(delta: float) -> void:
	_t += delta
	_animate(delta)
	_animate_view(delta)
	_footsteps()
	_shot_cd -= delta
	# knocked flat: tip over backwards with stars going round
	_knock_k = move_toward(_knock_k, 1.0 if knocked else 0.0, delta * (3.0 if knocked else 2.0))
	if _model != null:
		_model.rotation.x = (_knock_k if _model._body != null else -_knock_k) * 1.45
		_model.position.y = -_knock_k * 0.25
	if _stars != null:
		_stars.visible = _knock_k > 0.5
		_stars.rotation.y += delta * 4.0
	if camera != null:
		camera.position.y = lerpf(EYE_HEIGHT, 0.45, _knock_k)
		camera.rotation.z = _knock_k * 0.5
		# The eye stays level with the horizon while the barge rolls under it:
		# the scene keeps the deck upright and leans the sea, so the head leans
		# back by the same amount and it's the deck that's seen to tilt.
		if _head != null and world != null and world.has_method("horizon_basis"):
			var lean: Basis = world.horizon_basis()
			_head.basis = (global_basis.inverse() * lean * global_basis).orthonormalized()
	_update_chase(delta)
	_declutter_tag(delta)
	if _gun != null:
		_gun_kick = move_toward(_gun_kick, 0.0, delta * 5.0)
		if _gun.has_meta("held"):
			# in their hands: the body works out where it sits
			_gun.set_meta("kick", _gun_kick)
		else:
			_gun.position = _gun.get_meta("rest") + Vector3(0, _gun_kick * 0.05, _gun_kick * 0.14)
			_gun.rotation.x = _gun_kick * 0.35
	if _hp_root != null:
		_hp_shown = move_toward(_hp_shown, _hp_target, delta * 1.5)
		_hp_fill_mesh.size.x = HP_BAR_W * _hp_shown
		_hp_fill_mesh.center_offset.x = -HP_BAR_W * (1.0 - _hp_shown) * 0.5
		var mat := _hp_fill.material_override as StandardMaterial3D
		mat.albedo_color = Color(0.3, 0.85, 0.35).lerp(Color(0.9, 0.2, 0.15), 1.0 - _hp_shown) if _hp_shown > 0.35 \
			else Color(0.9, 0.2, 0.15).lerp(Color(1.0, 0.8, 0.2), 0.5 + sin(_t * 8.0) * 0.5)
		_hp_root.visible = not knocked
	if _bubble != null and _bubble.visible:
		_bubble_t -= delta
		var fade := clampf(_bubble_t / 0.3, 0.0, 1.0)
		_bubble_label.modulate.a = fade
		(_bubble_back.material_override as ShaderMaterial).set_shader_parameter("fade", fade)
		if _bubble_t <= 0.0:
			_bubble.visible = false
	if _splat != null:
		_splat_t -= delta
		if _splat_t <= 0.0:
			_splat.queue_free()
			_splat = null
	if camera != null:
		_shake = maxf(_shake - delta * 1.6, 0.0)
		var k := _shake * _shake
		camera.h_offset = (sin(_t * 47.0) + sin(_t * 31.0)) * 0.08 * k
		camera.v_offset = (sin(_t * 53.0 + 1.0) + sin(_t * 23.0)) * 0.08 * k


func has_necklace() -> bool:
	return _model != null and _model.has_meta("necklace")


## The whale-tooth necklace, for crews that have saved a whale.
func add_necklace() -> void:
	if _model == null or _model.torso == null:
		return
	_model.set_meta("necklace", true)
	var n := Node3D.new()
	n.position = Vector3(0, 0.72, -0.12)
	_model.wear_round_neck(n)
	for k in 9:
		var a := lerpf(-1.1, 1.1, k / 8.0)
		var bead := Build.sphere_mesh(0.03, Color(0.3, 0.55, 0.65) if k % 2 == 0 else Color(0.85, 0.75, 0.5), 6)
		bead.position = Vector3(sin(a) * 0.32, -cos(a) * 0.12 + 0.05, -cos(a) * 0.3)
		n.add_child(bead)
	var tooth := Build.cylinder_mesh(0.045, 0.16, Color(0.97, 0.95, 0.88), 8, 0.0)
	tooth.position = Vector3(0, -0.12, -0.33)
	tooth.rotation.x = PI
	n.add_child(tooth)
	if is_multiplayer_authority():
		_model._shadow_only(n)


## Screen shake (0..1). Adds up, so a big bang on top of digging hits harder.
## Keeps the camera trembling at least this much for as long as it's called.
func hold_shake(amount: float) -> void:
	_shake = maxf(_shake, clampf(amount, 0.0, 1.0))


func add_shake(amount: float) -> void:
	_shake = clampf(_shake + amount, 0.0, 1.0)


## Something's thrown us off our feet for a moment (the barge stopping dead
## under us): a push on top of wherever we were walking. Our own sailor only.
func shove(push: Vector3) -> void:
	if not is_multiplayer_authority() or is_seated() or is_at_helm() or is_in_excavator():
		return
	_shove = (_shove + push).limit_length(6.0)


## With the crew bunched up, the name tags ran into each other on screen
## ("Salty SueGus Gutsby"). A tag that lands on a nearer sailor's tag fades
## right down, so the nearest name always reads.
var _tag_alpha := 1.0
var _tag_hidden := false

func _declutter_tag(delta: float) -> void:
	if _name_label == null or not _name_label.visible or camera != null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := _name_label.global_position
	if cam.is_position_behind(at):
		return
	var mine := cam.unproject_position(at)
	var my_d := cam.global_position.distance_to(at)
	var my_w := _tag_width(_name_label, my_d, cam)
	var hidden := false
	for other in get_parent().get_children():
		if other == self or not (other is CharacterBody3D):
			continue
		var lbl: Label3D = other.get("_name_label")
		# a tag that has itself given way doesn't push anyone else out
		if lbl == null or not lbl.visible or other.get("camera") != null or other.get("_tag_hidden"):
			continue
		var p := lbl.global_position
		var d := cam.global_position.distance_to(p)
		# only a nearer tag wins, and one that is itself readable (not faded
		# out up close)
		if d >= my_d or d < 2.4 or cam.is_position_behind(p):
			continue
		var there := cam.unproject_position(p)
		var their_w := _tag_width(lbl, d, cam)
		var tall := _tag_height(d, cam)
		# with a little gap, so two tags never butt up into one long word
		if absf(there.x - mine.x) < (my_w + their_w) * 0.6 + 10.0 and absf(there.y - mine.y) < tall:
			hidden = true
			break
	_tag_hidden = hidden
	_tag_alpha = move_toward(_tag_alpha, 0.12 if hidden else 1.0, delta * 4.0)
	_name_label.modulate.a = _tag_alpha
	_name_label.outline_modulate.a = _tag_alpha


## How wide a name tag shows on screen at this distance, in pixels.
func _tag_width(lbl: Label3D, dist: float, cam: Camera3D) -> float:
	var font: Font = lbl.font if lbl.font != null else ThemeDB.fallback_font
	var w := font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.font_size).x * lbl.pixel_size
	return w * _px_per_m(dist, cam)


func _tag_height(dist: float, cam: Camera3D) -> float:
	return _name_label.font_size * _name_label.pixel_size * _px_per_m(dist, cam)


func _px_per_m(dist: float, cam: Camera3D) -> float:
	return get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5) * maxf(dist, 0.5))


## Name tag, health bar and signals sit just over this sailor's hat.
func _fit_tags() -> void:
	var top := _model.top_height()
	if _name_label != null:
		_name_label.position.y = top + 0.3
	if _signal_label != null:
		_signal_label.position.y = top + 0.75
	if _hp_root != null:
		_hp_root.position.y = top + 0.15


## Teammates see a little health bar under your name.
func _build_health_bar() -> void:
	_hp_root = Node3D.new()
	_hp_root.position = Vector3(0, _model.top_height() + 0.15, 0)
	add_child(_hp_root)
	var back := MeshInstance3D.new()
	var bm := QuadMesh.new()
	bm.size = Vector2(HP_BAR_W + 0.05, 0.1)
	back.mesh = bm
	back.material_override = _bar_mat(Color(0.08, 0.05, 0.04, 0.85), 0)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fade_up_close(back)
	_hp_root.add_child(back)
	_hp_fill_mesh = QuadMesh.new()
	_hp_fill_mesh.size = Vector2(HP_BAR_W, 0.06)
	_hp_fill = MeshInstance3D.new()
	_hp_fill.mesh = _hp_fill_mesh
	_hp_fill.material_override = _bar_mat(Color(0.3, 0.85, 0.35), 1)
	_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fade_up_close(_hp_fill)
	_hp_root.add_child(_hp_fill)


## A name tag or health bar right in your face filled half the screen with
## letters: they fade out as you walk up to someone.
func _fade_up_close(g: GeometryInstance3D) -> void:
	g.visibility_range_begin = 2.4
	g.visibility_range_begin_margin = 0.8
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func _bar_mat(color: Color, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = priority
	m.no_depth_test = true
	return m


func set_health_fraction(k: float) -> void:
	_hp_target = clampf(k, 0.0, 1.0)


func set_knocked(on: bool) -> void:
	knocked = on
	if on and _stars == null:
		_stars = Node3D.new()
		_stars.position = Vector3(0, 0.75, 0.9)
		add_child(_stars)
		for k in 4:
			var star := Build.sphere_mesh(0.07, Color(1.0, 0.85, 0.2), 6)
			star.material_override = Build.emissive(Color(1.0, 0.85, 0.2), 1.2)
			var a := TAU * k / 4.0
			star.position = Vector3(cos(a) * 0.35, 0, sin(a) * 0.35)
			_stars.add_child(star)


## Holding the crew's shotgun (or not). First person: it sits in view.
func set_gun(on: bool) -> void:
	if on == (_gun != null):
		return
	if not on:
		_gun.queue_free()
		_gun = null
		return
	_gun = Props.shotgun()
	if camera != null:
		_gun.set_meta("rest", Vector3(0.24, -0.26, -0.42))
		camera.add_child(_gun)
	elif _model != null and _model.hold_gun(_gun):
		return
	else:
		_gun.set_meta("rest", Vector3(0.28, 1.2, -0.35))
		add_child(_gun)
	_gun.position = _gun.get_meta("rest")


func has_gun() -> bool:
	return _gun != null


## Bang. Purely visual; the host works out what got hit.
func play_shot() -> void:
	_gun_kick = 1.0
	if camera != null:
		add_shake(0.5)
	var muzzle := muzzle_position()
	Fx.muzzle(get_parent(), muzzle)
	Sfx.play("bang", muzzle, 2.0, 0.06)
	# pump another shell in once the kick settles
	get_tree().create_timer(0.55).timeout.connect(func() -> void:
		if is_inside_tree():
			Sfx.play("rack", global_position + Vector3(0, 1.3, 0), -6.0, 0.04))


func muzzle_position() -> Vector3:
	if _gun != null:
		return _gun.global_transform * Vector3(0, 0.047, -0.86)
	return hand_position()


## A gull's parting gift, sat on top of your hat for a while.
func add_splat() -> void:
	_splat_t = 25.0
	if _splat != null or _model == null or _model.head == null:
		return
	_splat = Node3D.new()
	_splat.position = Vector3(0.05, 0.5, 0.02)
	_model.wear_on_hat(_splat)
	var blob := Build.sphere_mesh(0.13, Color(0.97, 0.97, 0.92), 10)
	blob.scale = Vector3(1.2, 0.45, 1.0)
	_splat.add_child(blob)
	for k in 3:
		var drip := Build.sphere_mesh(0.045, Color(0.97, 0.97, 0.92), 6)
		drip.scale = Vector3(1.0, 1.8, 1.0)
		drip.position = Vector3(-0.1 + k * 0.1, -0.08 - k * 0.03, 0.08 - k * 0.05)
		_splat.add_child(drip)
	var dark := Build.sphere_mesh(0.04, Color(0.35, 0.33, 0.25), 6)
	dark.position = Vector3(0.03, 0.04, 0.0)
	_splat.add_child(dark)
	if is_multiplayer_authority():
		_model._shadow_only(_splat)


func _footsteps() -> void:
	# one step per half walk cycle: squelch on mud, boots on deck planks,
	# sloshing when wading
	var grounded := is_on_floor_ish()
	var on_deck: bool = world != null and world.on_deck(global_position)
	var wading: bool = world != null and world.water_level_at(global_position) > global_position.y + 0.05
	if not grounded:
		_air_t += get_process_delta_time()
	elif _air_t > 0.0:
		if _air_t > 0.35 and not (is_seated() or is_in_excavator()):
			if wading:
				Sfx.play("splash_small", global_position, -6.0, 0.1)
			else:
				Sfx.play("land_deck" if on_deck else "land_mud", global_position, -6.0, 0.06)
		_air_t = 0.0
	var step := int(floor(_walk_phase / PI))
	if step != _last_step:
		_last_step = step
		if _walk_amount > 0.35 and grounded:
			var loud := -10.0 + _walk_amount * 2.0
			if wading:
				Sfx.play("splash_small", global_position, loud - 6.0, 0.15)
			elif on_deck:
				Sfx.play("step_deck", global_position, loud, 0.08)
			else:
				Sfx.play("step_mud", global_position, loud, 0.1)


func is_on_floor_ish() -> bool:
	return is_on_floor() if is_multiplayer_authority() else absf(global_position.y - _last_anim_pos.y) < 0.05


func _build_body() -> void:
	_model = SailorModel.new()
	_model.name = "Model"
	add_child(_model)
	if Crew.valid(character):
		var c := Crew.info(character)
		_model.build(int(c["seed"]), c["color"], is_multiplayer_authority(), 1 if c["peg"] else 0, look)
	else:
		# a plain deckhand in the crew colour until they pick someone
		_model.build(peer_id + 1000, crew_color, is_multiplayer_authority(), 0)


## Swaps the sailor's body for another character (from the crew lobby or the
## sea chest). Keeps the whale necklace if they'd earned one.
func apply_character(idx: int, new_look: Dictionary = {}) -> void:
	if idx == character and new_look == look and _model != null:
		return
	character = idx
	look = new_look.duplicate()
	if Crew.valid(idx):
		crew_color = Crew.info(idx)["color"]
	var necklace := has_necklace()
	# a gun in the old sailor's hands goes with them, so hand it back after
	var armed := _gun != null and _gun.has_meta("held")
	if armed:
		set_gun(false)
	if _model != null:
		_model.queue_free()
		remove_child(_model)
		_model = null
	_splat = null
	_build_body()
	_fit_tags()
	if necklace:
		add_necklace()
	if armed:
		set_gun(true)
	if is_multiplayer_authority():
		_build_view()
	if is_inside_tree():
		Fx.confetti(get_parent(), global_position + Vector3(0, 1.2, 0))


func _animate(delta: float) -> void:
	if _model == null:
		return
	if world != null:
		_model.set_tools(world.tool_tiers())
	var flat := global_position - _last_anim_pos
	var vy := flat.y / maxf(delta, 0.0001)
	flat.y = 0
	_last_anim_pos = global_position
	var speed := flat.length() / maxf(delta, 0.0001)
	var seated := is_seated() or is_in_excavator()
	if seated:
		speed = 0.0
	_walk_amount = lerpf(_walk_amount, clampf(speed / SPEED, 0.0, 1.0), 1.0 - exp(-10.0 * delta))
	_walk_phase += delta * (4.0 + minf(speed, SPEED * SPRINT) * 1.6)
	_anim_vy = lerpf(_anim_vy, vy, 1.0 - exp(-20.0 * delta))
	var airborne := false
	if not seated and not knocked:
		if is_multiplayer_authority():
			airborne = not is_on_floor()
		else:
			airborne = absf(_anim_vy) > 1.2
	var dig_k := -1.0
	if _dig_t > 0.0:
		_dig_t -= delta
		dig_k = 1.0 - _dig_t / DIG_ANIM_TIME
	var pick_k := -1.0
	if _pick_t > 0.0:
		_pick_t -= delta
		pick_k = 1.0 - _pick_t / PICK_ANIM_TIME
	_model.animate(delta, _walk_amount, _walk_phase, dig_k, rotation.y, {
		"sprint": clampf((speed - SPEED) / (SPEED * (SPRINT - 1.0)), 0.0, 1.0),
		"air": airborne,
		"vy": _anim_vy,
		"seated": seated,
		"knocked": knocked,
		"pick_k": pick_k,
		"cheer_k": 1.0 - _cheer_t / CHEER_TIME if _cheer_t > 0.0 else -1.0,
	})
	_cheer_t = maxf(_cheer_t - delta, 0.0)


func is_in_excavator() -> bool:
	return world != null and world.excavator != null and world.excavator.operator_id == peer_id


func _send_excavator_input(active: bool) -> void:
	var v := Vector2.ZERO
	if active:
		v.x = Input.get_axis("move_left", "move_right")
		v.y = Input.get_axis("move_back", "move_forward")
	world.rpc_id(1, "excavator_input", v)


func is_seated() -> bool:
	return world != null and world.crane.operator_id == peer_id


func is_at_helm() -> bool:
	return world != null and world.helm_id == peer_id


func _update_chase(delta: float) -> void:
	if camera == null:
		return
	var digger := is_in_excavator()
	if not _chase_on or not (digger or is_at_helm()):
		if _chase != null and _chase.current:
			camera.make_current()
		return
	if _chase == null:
		_chase = Camera3D.new()
		_chase.name = "ChaseCamera"
		_chase.top_level = true
		add_child(_chase)
	_chase.fov = camera.fov
	var frame: Transform3D
	var spots: Array = CHASE_DIGGER if digger else CHASE_HELM
	if digger:
		var ex: Node3D = world.excavator
		var fwd := ex.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.BACK
		frame = Transform3D(Basis(Vector3.UP.cross(fwd), Vector3.UP, fwd), ex.global_position)
	else:
		# the barge sits still in the scene and the sea leans round her: keep
		# this eye level with the horizon too, like the first-person one
		frame = Transform3D(world.horizon_basis(), Vector3.ZERO)
	var swing := Basis(Vector3.UP, rotation.y - _chase_yaw0)
	var eye: Vector3 = frame * (swing * (spots[0] as Vector3))
	var aim: Vector3 = frame * (swing * (spots[1] as Vector3))
	var first := not _chase.current
	_chase.global_position = eye if first else _chase.global_position.lerp(eye, minf(1.0, delta * 8.0))
	_chase.look_at(aim, frame.basis.y)
	if first:
		_chase.make_current()


func hand_position() -> Vector3:
	var forward := -global_transform.basis.z
	return global_position + forward * 1.0 + Vector3(0, 1.1, 0)


func look_direction() -> Vector3:
	if camera != null:
		return -camera.global_transform.basis.z
	return -global_transform.basis.z


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := Settings.mouse_sensitivity()
		var dy := -motion.relative.y if Settings.invert_y() else motion.relative.y
		rotate_y(-motion.relative.x * sens)
		_pitch = clampf(_pitch - dy * sens, -1.45, 1.45)
		camera.rotation.x = _pitch
	elif event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_water_fx(delta)
	if not is_multiplayer_authority():
		_smooth_remote(delta)
		_tick_signal(delta)
		return

	# with a menu open (mouse released) the sailor stands still and listens
	var active := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var seated := is_seated()
	var helm := is_at_helm()
	var digger := is_in_excavator()
	if digger:
		velocity = Vector3.ZERO
		global_position = world.excavator.seat_global()
		_send_excavator_input(active)
		if active and Input.is_action_just_pressed("dig"):
			world.rpc_id(1, "request_excavate")
	elif _was_digger:
		global_position = world.excavator.exit_global()
		velocity = Vector3.ZERO
	if digger:
		pass
	elif helm:
		velocity = Vector3.ZERO
		if not _was_helm:
			rotation.y = PI  # face the bow
		global_position = global_position.lerp(world.HELM_STAND, 0.3)
		_send_helm_input(active)
	elif seated:
		velocity = Vector3.ZERO
		global_position = world.crane.cab_seat_global()
		# the cab slews round with the boom: turn the view with it, or a long
		# swing leaves you staring at the back wall
		var cab_yaw: float = world.crane.yaw
		if _was_seated and world.crane.picker_tip == null:
			rotation.y += wrapf(cab_yaw - _cab_yaw_was, -PI, PI)
		_cab_yaw_was = cab_yaw
		_send_crane_input(active)
		if active and Input.is_action_just_pressed("let_go"):
			world.rpc_id(1, "request_let_go")
	elif knocked:
		_walk(delta, false)
	else:
		if _was_seated:
			global_position = world.crane.cab_exit_global()
		_walk(delta, active)
		if active and has_gun() and Input.is_action_just_pressed("dig"):
			_try_shoot()
		elif active and not has_gun() and Input.is_action_pressed("dig") and _dig_t <= 0.0:
			# hold the button to keep shovelling
			_try_dig()
	if not (helm or digger):
		_chase_on = false
	elif active and Input.is_action_just_pressed("drive_view"):
		_chase_on = not _chase_on
		_chase_yaw0 = rotation.y
	_was_seated = seated
	_was_helm = helm
	_was_digger = digger
	if active and not knocked and Input.is_action_just_pressed("chart"):
		world.open_chart()
	if active and Input.is_action_just_pressed("crew"):
		world.open_crew_lobby()
	if active and Input.is_action_just_pressed("ledger"):
		world.open_ledger()
	if active and Input.is_action_just_pressed("dev_panel"):
		world.open_dev_panel()

	if active and not knocked:
		if Input.is_action_just_pressed("interact"):
			world.local_interact()
		for i in SIGNALS.size():
			if Input.is_action_just_pressed("signal_%d" % (i + 1)):
				show_signal.rpc(i)

	if global_position.y < -20.0 or _wandered_off():
		global_position = world.spawn_point(peer_id)
		velocity = Vector3.ZERO
		world.hud.toast("Too far from the boat. Back aboard you go.")
	_keep_above_ground()

	_send_accum += delta
	if _send_accum >= 1.0 / SEND_RATE:
		_send_accum = 0.0
		_net_state.rpc(global_position, rotation.y)
	_tick_signal(delta)


## The boarding ladder on the barge's side: push into it (or press E) at the
## foot and it's hand over hand up to the deck. True while we're on it.
func _climb_ladder(delta: float, active: bool) -> bool:
	if not world.at_ladder(global_position):
		_on_ladder = false
		return false
	if active and (Input.is_action_just_pressed("interact") or Input.is_action_pressed("move_forward") \
			or Input.is_action_pressed("jump")):
		_on_ladder = true
	if not _on_ladder:
		return false
	swimming = false
	velocity = Vector3.ZERO
	var rung := Vector3(world.LADDER_POS.x - 0.45, global_position.y + LADDER_SPEED * delta, world.LADDER_POS.z)
	global_position = global_position.lerp(rung, 1.0 - exp(-delta * 10.0))
	global_position.y = rung.y
	if global_position.y >= world.DECK_Y - 0.1:
		# over the rail and aboard
		global_position = world.ladder_top()
		_on_ladder = false
	return true


func _walk(delta: float, active: bool) -> void:
	if _climb_ladder(delta, active):
		return
	var depth: float = world.water_level_at(global_position) - global_position.y
	swimming = depth > SWIM_DEPTH and not is_on_floor() or depth > SWIM_DEPTH + 0.15
	if swimming:
		_swim(delta, active, depth)
		return
	breath = minf(breath + delta / 2.0, 1.0)
	_gasping = false
	# spoil thrown down on top of us, or a heap slumping over our boots:
	# climb out on top of it rather than drop through the mud
	var field: DigField = world.dig_field()
	if field != null and field.contains(global_position):
		var ground := field.height_at(global_position)
		if global_position.y < ground - 0.05 and global_position.y > ground - 1.5:
			global_position.y = ground + 0.02
			velocity.y = maxf(velocity.y, 0.0)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif active and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
	var input_dir := Vector2.ZERO
	if active:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var speed := SPEED
	if active and Input.is_action_pressed("sprint"):
		speed *= SPRINT
	if world.water_level_at(global_position) > global_position.y + 0.3:
		speed *= 0.55  # wading
	if world.weather != null and not world.on_deck(global_position):
		speed *= world.weather.walk_mult()  # rain-soaked mud
	if dir != Vector3.ZERO:
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0, SPEED * 8.0 * delta)
	if _shove != Vector3.ZERO:
		# thrown along the deck: it carries us with it and dies away
		var walk := Vector2(velocity.x, velocity.z)
		velocity.x += _shove.x
		velocity.z += _shove.z
		move_and_slide()
		velocity.x = walk.x
		velocity.z = walk.y
		_shove = _shove.move_toward(Vector3.ZERO, SHOVE_FADE * delta)
		return
	move_and_slide()


## Out of your depth: float with your head above water and paddle about.
## Ctrl dives along where you're looking, Space kicks back up; stay under
## too long and you're made to surface for air.
func _swim(delta: float, active: bool, _depth: float) -> void:
	var level: float = world.water_level_at(global_position)
	var input_dir := Vector2.ZERO
	if active:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var look := -camera.global_basis.z if camera != null else -global_basis.z
	var flat := (global_basis * Vector3(input_dir.x, 0, input_dir.y))
	var diving := active and Input.is_action_pressed("dive") and not _gasping
	var swim: float = world.swim_speed()
	var want := flat * swim
	if diving:
		# head down the way you're facing
		want = look.normalized() * DIVE_SPEED * swim / SWIM_SPEED * maxf(-input_dir.y, 0.6)
		want.y = minf(want.y, -0.8)
	elif not _gasping and global_position.y + EYE_HEIGHT < level - 1.0:
		# under but not kicking down: swim the way you look, so you can follow
		# a wreck's ramp or a trench wall, and drift gently up when you stop
		want = look.normalized() * SWIM_SPEED * -input_dir.y + global_basis.x * input_dir.x * SWIM_SPEED
		if active and Input.is_action_pressed("jump"):
			want.y = maxf(want.y, 2.5)
		elif input_dir == Vector2.ZERO:
			want.y = 0.35
	var float_y := level - SWIM_DEPTH
	if not diving and global_position.y + EYE_HEIGHT >= level - 1.0:
		# bob up to tread water at the surface
		var up := clampf((float_y - global_position.y) * 3.0, -2.0, 3.5)
		if active and Input.is_action_pressed("jump"):
			up = maxf(up, 2.5)
		want.y = up + sin(_t * 2.2) * 0.12
	velocity = velocity.lerp(want, 1.0 - exp(-delta * 4.0))
	move_and_slide()
	# air: only while your head's under
	var head_under := global_position.y + EYE_HEIGHT < level - 0.05
	if head_under and world.in_air_pocket(global_position + Vector3(0, EYE_HEIGHT, 0)):
		head_under = false  # a pocket of air trapped in the wreck: gulp it down
	if head_under:
		breath = maxf(breath - delta / world.breath_seconds(), 0.0)
		if breath <= 0.0 and not _gasping:
			_gasping = true
			world.hud.toast("Out of breath! Kicking for the surface...")
	else:
		breath = minf(breath + delta / 2.0, 1.0)
		if breath > 0.4:
			_gasping = false
	if _gasping:
		velocity.y = maxf(velocity.y, SURFACE_SPEED)


## Splashes and rings of foam round anyone in the water. Runs on every machine
## for every sailor, so the whole crew sees them.
func _water_fx(delta: float) -> void:
	if world == null:
		return
	var level: float = world.water_level_at(global_position)
	var feet := global_position.y
	var wet := feet < level - 0.05 and feet > level - 3.0
	var at := Vector3(global_position.x, level + 0.03, global_position.z)
	if wet and not _was_wet and _anim_vy < -2.0:
		Fx.splash_water(world, at)
		Fx.ripple(world, at, 1.3, 2.2)
		Sfx.play("splash", at, -4.0)
	if wet:
		_ripple_t -= delta
		if _ripple_t <= 0.0:
			var moving := _walk_amount > 0.2
			_ripple_t = 0.28 if moving else 1.3
			Fx.ripple(world, at, 0.75 if moving else 0.45)
			if moving and randf() < 0.3:
				Sfx.play("splash_small", at, -14.0, 0.15)
	_was_wet = wet


func _send_helm_input(active: bool) -> void:
	var steer := Input.get_axis("move_left", "move_right") if active else 0.0
	world.rpc_id(1, "helm_input", steer)
	if not active:
		return
	var telegraph := 0
	if Input.is_action_just_pressed("move_forward"):
		telegraph = 1
	elif Input.is_action_just_pressed("move_back"):
		telegraph = -1
	if Input.is_action_just_pressed("winch_up"):
		world.rpc_id(1, "request_tow")
	var anchor := Input.is_action_just_pressed("let_go")
	if telegraph != 0 or anchor:
		world.rpc_id(1, "helm_order", telegraph, anchor)


func _send_crane_input(active: bool) -> void:
	var v := Vector3.ZERO
	if active:
		v.x = Input.get_axis("move_right", "move_left")
		v.y = Input.get_axis("move_back", "move_forward")
		v.z = Input.get_axis("winch_down", "winch_up")
	world.rpc_id(1, "crane_input", v)


func _try_shoot() -> void:
	if _shot_cd > 0.0:
		return
	_shot_cd = SHOT_COOLDOWN * world.gun_cooldown() / 0.6
	if world.shells <= 0:
		Sfx.play("click", global_position, -2.0, 0.05)
		world.rpc_id(1, "request_shoot", camera.global_position, look_direction())
		return
	play_shot()
	world.rpc_id(1, "request_shoot", camera.global_position, look_direction())


func _try_dig() -> void:
	if not world.dig_allowed() or world.on_deck(global_position) or world.dig_field() == null:
		return
	var at := _dig_target()
	if not world.dig_field().contains(at):
		var now := Time.get_ticks_msec()
		if now - _hard_ground_ms > 8000:
			_hard_ground_ms = now
			world.hud.toast("It's packed solid out here. The mud's only soft inside the roped-off dig.")
			if multiplayer.is_server():
				world.bark(peer_id, "packed", 0.5)
			else:
				world.rpc_id(1, "ask_bark", "packed")
		return
	_dig_aim = at
	play_dig.rpc(at)


## Where the blade goes in: wherever we're looking on the mud within reach,
## or just in front of our boots if we're looking at the sky.
func _dig_target() -> Vector3:
	var from := camera.global_position
	var to := from + look_direction() * 3.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var p: Vector3 = hit["position"]
		var flat := p - global_position
		flat.y = 0.0
		if p.y < global_position.y + 0.6 and flat.length() > 0.45:
			return p
	var front := global_position - global_transform.basis.z * 1.15
	front.y = world.dig_field().height_at(front)
	return front


func _smooth_remote(delta: float) -> void:
	if not _has_net_state:
		return
	var t := 1.0 - exp(-15.0 * delta)
	global_position = global_position.lerp(_target_pos, t)
	rotation.y = lerp_angle(rotation.y, _target_yaw, t)


func _tick_signal(delta: float) -> void:
	if _signal_timer > 0.0:
		_signal_timer -= delta
		if _signal_timer <= 0.0:
			_signal_label.visible = false


@rpc("authority", "call_remote", "unreliable_ordered")
func _net_state(pos: Vector3, yaw: float) -> void:
	_target_pos = pos
	_target_yaw = yaw
	if not _has_net_state:
		_has_net_state = true
		global_position = pos
		rotation.y = yaw


@rpc("authority", "call_local", "reliable")
func show_signal(index: int) -> void:
	if index < 0 or index >= SIGNALS.size():
		return
	var text: String = SIGNALS[index]
	_signal_label.text = text
	_signal_label.visible = true
	_signal_timer = 2.5
	if world != null:
		world.on_hand_signal(display_name, text)


## Arms up, a hop and a whoop. Called locally on every machine.
func cheer() -> void:
	if knocked or is_seated() or is_at_helm():
		return
	_cheer_t = CHEER_TIME * randf_range(0.85, 1.0)
	if randf() < 0.5:
		get_tree().create_timer(randf_range(0.0, 0.4)).timeout.connect(func() -> void:
			if is_inside_tree():
				Sfx.play("grunt", global_position + Vector3(0, 1.5, 0), -6.0, 0.25, "Voice"))


@rpc("authority", "call_local", "unreliable")
func play_pick_up() -> void:
	# bend down, grab it, stuff it in the bag
	_pick_t = PICK_ANIM_TIME
	Sfx.play("pop", global_position, -6.0, 0.15)


## One shovelful at `at`. Everyone sees the swing and the mud fly; our own
## machine also asks the host to take the mud out as the blade bites.
@rpc("authority", "call_local", "unreliable")
func play_dig(at: Vector3) -> void:
	_dig_t = DIG_ANIM_TIME
	_dig_aim = at
	if is_multiplayer_authority() and _view != null:
		_view.swing(at)
		return  # the spade's own timing drives the rest (_on_blade_bit, _on_clod_tossed)
	get_tree().create_timer(DIG_ANIM_TIME * ShovelView.BITE_AT).timeout.connect(func() -> void:
		if is_inside_tree():
			Fx.mud_puff(get_parent(), at, world.shovel_bite().x)
			Fx.mud_chunks(get_parent(), at + Vector3(0, 0.1, 0))
			_jet(at)
			Sfx.play("dig", at, 0.0, 0.12))
	get_tree().create_timer(DIG_ANIM_TIME * ShovelView.TOSS_AT).timeout.connect(func() -> void:
		if is_inside_tree():
			Fx.mud(get_parent(), _toss_spot()))


## The water jet throws up spray where it cuts in.
func _jet(at: Vector3) -> void:
	if world.tool_tiers().x >= ShovelView.JET_TIER:
		Fx.jet_spray(get_parent(), at + Vector3(0, 0.05, 0))
		Sfx.play("splash_small", at, -8.0, 0.2)


func _on_blade_bit() -> void:
	if not is_inside_tree():
		return
	world.rpc_id(1, "request_dig", _dig_aim)
	# a puff of mud right where the blade went in hides the ground changing
	Fx.mud_puff(get_parent(), _dig_aim, world.shovel_bite().x)
	Fx.mud_chunks(get_parent(), _dig_aim + Vector3(0, 0.1, 0))
	_jet(_dig_aim)
	Sfx.play("dig", _dig_aim, 0.0, 0.12)
	add_shake(0.12)


## The host says the blade hit something it can't go through.
@rpc("any_peer", "call_local", "reliable")
func spade_bounced() -> void:
	if multiplayer.get_remote_sender_id() > 1:
		return
	add_shake(0.3)
	if _view != null:
		_view.bounce()


func _on_clod_tossed() -> void:
	if not is_inside_tree():
		return
	Fx.mud(get_parent(), _view.clod_global() if _view != null else _toss_spot())


## Over the left shoulder, which is where the host drops the spoil too.
func _toss_spot() -> Vector3:
	return global_position + global_transform.basis.z * 0.6 - global_transform.basis.x * 0.6 + Vector3(0, 1.2, 0)


func _animate_view(delta: float) -> void:
	if _view == null:
		return
	_view.visible = not (has_gun() or knocked or is_seated() or is_at_helm() or is_in_excavator())
	if _view.visible:
		_view.set_tier(world.tool_tiers().x)
		var sprint := clampf((_walk_amount - 0.85) * 6.0, 0.0, 1.0) if Input.is_action_pressed("sprint") else 0.0
		_view.animate(delta, _walk_amount, _walk_phase, sprint)


## Shouts a line in a speech bubble over our head, with the recorded take if
## there is one. We read our own lines at the bottom of the screen instead.
func say(text: String, voice := "") -> void:
	if text.is_empty():
		return
	if not voice.is_empty():
		if _voice == null:
			_voice = AudioStreamPlayer3D.new()
			_voice.position = Vector3(0, 1.6, 0)
			_voice.bus = "SFX"
			_voice.unit_size = 6.0
			add_child(_voice)
		_voice.stream = load(voice)
		_voice.play()
	if is_multiplayer_authority():
		if world != null and world.hud != null:
			world.hud.toast("You: \"%s\"" % text)
		return
	if _bubble == null:
		_build_bubble()
	_bubble_label.text = text
	_bubble_t = Barks.duration(text)
	var font := _bubble_label.font if _bubble_label.font != null else ThemeDB.fallback_font
	var w := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, _bubble_label.width, _bubble_label.font_size).x
	var lines := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, _bubble_label.width, _bubble_label.font_size).y / float(font.get_height(_bubble_label.font_size))
	var size := Vector2(minf(w, _bubble_label.width) * _bubble_label.pixel_size + 0.3, maxf(lines, 1.0) * _bubble_label.font_size * _bubble_label.pixel_size * 1.2 + 0.4)
	(_bubble_back.mesh as QuadMesh).size = size
	(_bubble_back.material_override as ShaderMaterial).set_shader_parameter("size", size)
	_bubble.position.y = (_model.top_height() if _model != null else 2.05) + 0.7 + size.y * 0.5
	_bubble.visible = true


func _build_bubble() -> void:
	if _bubble_mat_shader == null:
		_bubble_mat_shader = Shader.new()
		_bubble_mat_shader.code = BUBBLE_SHADER
	_bubble = Node3D.new()
	add_child(_bubble)
	_bubble_back = MeshInstance3D.new()
	_bubble_back.mesh = QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = _bubble_mat_shader
	mat.render_priority = 0
	_bubble_back.material_override = mat
	_bubble_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble_back.custom_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 4, 6))
	_bubble.add_child(_bubble_back)
	_bubble_label = Label3D.new()
	_bubble_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble_label.font_size = 40
	_bubble_label.pixel_size = 0.0045
	_bubble_label.outline_size = 0
	_bubble_label.modulate = Color(0.16, 0.1, 0.06)
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.width = 420.0
	_bubble_label.render_priority = 1
	_bubble_label.position.y = 0.09  # sits in the body, above the tail
	_bubble.add_child(_bubble_label)
	_bubble.visible = false


## Something heavy (the whale, a swinging load) can shove a sailor through the
## thin skin of the dug mud. Anyone who ends up well under it is popped back
## up onto it.
## Out past the edge of the place: nothing out there but bare seabed, so
## anyone who gets that far is brought back to the boat.
func _wandered_off() -> bool:
	if world == null or world.sailing():
		return false
	# measured from the middle of the spot, not the boat: she may be moored
	# anywhere on it
	var here: Vector3 = world.scenery.world_root.global_transform.affine_inverse() * global_position
	var limit := 480.0 if world.at_area() else 300.0
	return Vector2(here.x, here.z).length() > limit


func _keep_above_ground() -> void:
	if world == null or world.sailing() or world.on_deck(global_position):
		return
	# only over the dig patch: everywhere else the seabed is a solid lump,
	# and down the slope into the sea the ground's meant to be lower
	var field: DigField = world.dig_field()
	if field == null or not field.contains(global_position):
		return
	var ground := field.height_at(global_position)
	if global_position.y < ground - 0.8:
		global_position.y = ground + 0.1
		velocity = Vector3.ZERO
