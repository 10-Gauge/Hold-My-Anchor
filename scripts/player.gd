extends CharacterBody3D
## A sailor. Each peer owns and moves its own sailor and broadcasts where it
## is; everybody else just smooths toward the latest position.

const SPEED := 5.0
const JUMP_VELOCITY := 5.2
const GRAVITY := 14.0
const EYE_HEIGHT := 1.55
const SEND_RATE := 20.0
const DIG_REACH := 3.6
const SIGNALS := ["UP!", "DOWN!", "LEFT!", "RIGHT!", "STOP!", "WIGGLE IT!"]

var peer_id := 1
var display_name := "Sailor"
var crew_color := Color.WHITE
var world: Node  # set by world.gd before add_child

var camera: Camera3D
var _pitch := 0.0
var _send_accum := 0.0
var _was_seated := false
var _has_net_state := false
var _target_pos := Vector3.ZERO
var _target_yaw := 0.0
var _name_label: Label3D
var _signal_label: Label3D
var _signal_timer := 0.0
var _model: Node3D
var _torso: Node3D
var _head: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _walk_phase := 0.0
var _walk_amount := 0.0
var _last_anim_pos := Vector3.ZERO
var _dig_t := 0.0
var _t := 0.0
const DIG_ANIM_TIME := 0.45


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0, 0.85, 0)
	add_child(shape)

	_build_body()

	_name_label = Label3D.new()
	_name_label.text = display_name
	_name_label.position = Vector3(0, 2.2, 0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 48
	_name_label.pixel_size = 0.004
	_name_label.outline_size = 12
	add_child(_name_label)

	_signal_label = Label3D.new()
	_signal_label.position = Vector3(0, 2.65, 0)
	_signal_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_signal_label.no_depth_test = true
	_signal_label.font_size = 96
	_signal_label.pixel_size = 0.005
	_signal_label.outline_size = 24
	_signal_label.modulate = Color(1, 0.9, 0.3)
	_signal_label.visible = false
	add_child(_signal_label)

	if is_multiplayer_authority():
		camera = Camera3D.new()
		camera.position = Vector3(0, EYE_HEIGHT, 0)
		camera.fov = Settings.fov()
		add_child(camera)
		camera.make_current()
		Settings.changed.connect(func() -> void: camera.fov = Settings.fov())
		_name_label.visible = false
	_target_pos = global_position
	_last_anim_pos = global_position


func _process(delta: float) -> void:
	_t += delta
	_animate(delta)


func _build_body() -> void:
	# Chunky, slightly gross sailor. Looks vary per player so the crew can
	# tell each other apart from across the mud.
	var rng := RandomNumberGenerator.new()
	rng.seed = peer_id * 7919 + 13
	var skin: Color = [Color(0.95, 0.76, 0.62), Color(0.85, 0.62, 0.48), Color(0.62, 0.42, 0.3), Color(0.45, 0.3, 0.22)][rng.randi() % 4]
	var beard_col: Color = [Color(0.3, 0.2, 0.12), Color(0.62, 0.32, 0.15), Color(0.7, 0.7, 0.68), Color(0.15, 0.12, 0.1)][rng.randi() % 4]
	var trousers := Color(0.22, 0.24, 0.3)
	var striped := rng.randf() < 0.5

	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)

	# legs
	for sx in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(sx * 0.16, 0.72, 0)
		_model.add_child(hip)
		var leg := Build.capsule_mesh(0.12, 0.62, trousers)
		leg.position = Vector3(0, -0.3, 0)
		hip.add_child(leg)
		var boot := Build.box_mesh(Vector3(0.2, 0.18, 0.34), Color(0.18, 0.14, 0.1))
		boot.position = Vector3(0, -0.62, -0.05)
		hip.add_child(boot)
		if sx < 0:
			_leg_l = hip
		else:
			_leg_r = hip

	# torso: a barrel with a belly
	_torso = Node3D.new()
	_torso.position = Vector3(0, 0.72, 0)
	_model.add_child(_torso)
	var body := Build.cylinder_mesh(0.4, 0.72, crew_color, 14, 0.34)
	body.position.y = 0.36
	_torso.add_child(body)
	var belly := Build.sphere_mesh(0.34, crew_color, 14)
	belly.position = Vector3(0, 0.25, -0.1)
	belly.scale = Vector3(1.0, 0.9, 0.9)
	_torso.add_child(belly)
	if striped:
		for i in 3:
			var stripe := Build.cylinder_mesh(0.405 - i * 0.02, 0.07, Color(0.95, 0.93, 0.88), 14)
			stripe.position.y = 0.2 + i * 0.17
			_torso.add_child(stripe)
	var belt := Build.cylinder_mesh(0.41, 0.08, Color(0.25, 0.18, 0.1), 14)
	belt.position.y = 0.03
	_torso.add_child(belt)
	var buckle := Build.box_mesh(Vector3(0.12, 0.09, 0.04), Color(0.85, 0.7, 0.3))
	buckle.position = Vector3(0, 0.03, -0.42)
	_torso.add_child(buckle)

	# arms
	for sx in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(sx * 0.43, 0.62, 0)
		_torso.add_child(shoulder)
		var arm := Build.capsule_mesh(0.1, 0.6, crew_color.darkened(0.1))
		arm.position = Vector3(sx * 0.03, -0.27, 0)
		shoulder.add_child(arm)
		var hand := Build.sphere_mesh(0.1, skin, 8)
		hand.position = Vector3(sx * 0.04, -0.6, 0)
		shoulder.add_child(hand)
		if sx < 0:
			_arm_l = shoulder
		else:
			_arm_r = shoulder
			var shovel := Props.shovel()
			# held mid-handle, blade down and forward
			shovel.position = Vector3(0.05, -1.15, -0.23)
			shovel.rotation = Vector3(0.39, 0, 0)
			shovel.scale = Vector3(0.9, 0.9, 0.9)
			shoulder.add_child(shovel)

	# head
	_head = Node3D.new()
	_head.position = Vector3(0, 0.95, 0)
	_torso.add_child(_head)
	var head := Build.sphere_mesh(0.3, skin, 16)
	head.position.y = 0.05
	_head.add_child(head)
	var nose := Build.sphere_mesh(0.1, skin.lerp(Color(0.9, 0.35, 0.3), 0.45), 10)
	nose.position = Vector3(0, 0.02, -0.3)
	_head.add_child(nose)
	for sx in [-1, 1]:
		var eye := Build.sphere_mesh(0.065, Color(0.98, 0.98, 0.95), 8)
		eye.position = Vector3(sx * 0.11, 0.12, -0.25)
		_head.add_child(eye)
		var pupil := Build.sphere_mesh(0.032, Color(0.05, 0.05, 0.05), 6)
		pupil.position = Vector3(sx * 0.11 + rng.randf_range(-0.01, 0.01), 0.12, -0.305)
		_head.add_child(pupil)
		var brow := Build.box_mesh(Vector3(0.13, 0.04, 0.05), beard_col)
		brow.position = Vector3(sx * 0.11, 0.21, -0.26)
		brow.rotation.z = sx * rng.randf_range(-0.3, 0.2)
		_head.add_child(brow)
	# big scruffy beard made of lumps
	var beard_size := rng.randf_range(0.8, 1.25)
	for b in [[0.0, -0.12, -0.2, 0.2], [-0.13, -0.06, -0.18, 0.14], [0.13, -0.06, -0.18, 0.14], [0.0, -0.25, -0.15, 0.15], [-0.2, 0.02, -0.08, 0.1], [0.2, 0.02, -0.08, 0.1]]:
		var lump := Build.sphere_mesh(b[3] * beard_size, beard_col, 8)
		lump.position = Vector3(b[0], b[1], b[2])
		_head.add_child(lump)
	# hat: beanie with a bobble, or a battered captain's cap
	if rng.randf() < 0.65:
		var beanie := Build.sphere_mesh(0.31, crew_color.darkened(0.35), 12)
		beanie.position.y = 0.17
		beanie.scale = Vector3(1, 0.75, 1)
		_head.add_child(beanie)
		var rim := Build.torus_mesh(0.24, 0.33, crew_color.darkened(0.5), 12)
		rim.position.y = 0.13
		_head.add_child(rim)
		var bobble := Build.sphere_mesh(0.08, Color(0.95, 0.93, 0.88), 8)
		bobble.position.y = 0.42
		_head.add_child(bobble)
	else:
		var cap := Build.cylinder_mesh(0.3, 0.16, Color(0.15, 0.17, 0.25), 12, 0.33)
		cap.position.y = 0.27
		_head.add_child(cap)
		var peak := Build.box_mesh(Vector3(0.36, 0.03, 0.2), Color(0.08, 0.08, 0.1))
		peak.position = Vector3(0, 0.2, -0.3)
		peak.rotation.x = 0.25
		_head.add_child(peak)
		var badge := Build.sphere_mesh(0.04, Color(0.9, 0.75, 0.3), 6)
		badge.position = Vector3(0, 0.29, -0.31)
		_head.add_child(badge)
	if rng.randf() < 0.4:
		var pipe := Build.cylinder_mesh(0.02, 0.22, Color(0.3, 0.2, 0.12), 6)
		pipe.rotation.x = PI / 2
		pipe.position = Vector3(0.1, -0.06, -0.38)
		_head.add_child(pipe)
		var bowl := Build.cylinder_mesh(0.045, 0.09, Color(0.3, 0.2, 0.12), 6)
		bowl.position = Vector3(0.1, -0.02, -0.5)
		_head.add_child(bowl)

	if is_multiplayer_authority():
		# your own head and belly would fill the view, but keep their shadows;
		# arms (and the shovel) stay visible
		_set_shadow_only(_head)
		for child in _torso.get_children():
			if child is GeometryInstance3D:
				(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _set_shadow_only(node: Node) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_set_shadow_only(child)


func _animate(delta: float) -> void:
	if _model == null:
		return
	var flat := global_position - _last_anim_pos
	flat.y = 0
	_last_anim_pos = global_position
	var speed := flat.length() / maxf(delta, 0.0001)
	_walk_amount = lerpf(_walk_amount, clampf(speed / SPEED, 0.0, 1.0), 1.0 - exp(-10.0 * delta))
	_walk_phase += delta * (4.0 + speed * 1.6)
	var swing := sin(_walk_phase) * 0.7 * _walk_amount
	_leg_l.rotation.x = swing
	_leg_r.rotation.x = -swing
	var bob := absf(sin(_walk_phase)) * 0.06 * _walk_amount
	var breathe := sin(_t * 2.0) * 0.012
	_torso.position.y = 0.72 + bob + breathe
	_torso.rotation.z = sin(_walk_phase) * 0.06 * _walk_amount

	if _dig_t > 0.0:
		_dig_t -= delta
		var k := 1.0 - _dig_t / DIG_ANIM_TIME
		var chop := sin(k * PI)
		# wind up over the shoulder, then chop down into the mud
		_arm_r.rotation.x = 2.2 - 2.0 * k
		_arm_l.rotation.x = 1.9 - 1.7 * k
		_torso.rotation.x = -chop * 0.35
	else:
		_arm_l.rotation.x = -swing * 0.9
		_arm_r.rotation.x = swing * 0.9 - 0.15
		_torso.rotation.x = lerpf(_torso.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
	_arm_l.rotation.z = -0.12
	_arm_r.rotation.z = 0.12


func is_seated() -> bool:
	return world != null and world.crane.operator_id == peer_id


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
	if not is_multiplayer_authority():
		_smooth_remote(delta)
		_tick_signal(delta)
		return

	# with a menu open (mouse released) the sailor stands still and listens
	var active := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var seated := is_seated()
	if seated:
		velocity = Vector3.ZERO
		global_position = world.crane.cab_seat_global()
		_send_crane_input(active)
		if active and Input.is_action_just_pressed("let_go"):
			world.rpc_id(1, "request_let_go")
	else:
		if _was_seated:
			global_position = world.crane.cab_exit_global()
		_walk(delta, active)
		if active and Input.is_action_just_pressed("dig"):
			_try_dig()
	_was_seated = seated

	if active:
		if Input.is_action_just_pressed("interact"):
			world.local_interact()
		for i in SIGNALS.size():
			if Input.is_action_just_pressed("signal_%d" % (i + 1)):
				show_signal.rpc(i)

	if global_position.y < -20.0:
		global_position = world.spawn_point(peer_id)
		velocity = Vector3.ZERO

	_send_accum += delta
	if _send_accum >= 1.0 / SEND_RATE:
		_send_accum = 0.0
		_net_state.rpc(global_position, rotation.y)
	_tick_signal(delta)


func _walk(delta: float, active: bool) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif active and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
	var input_dir := Vector2.ZERO
	if active:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var speed := SPEED
	if world.water_level() > global_position.y + 0.3:
		speed *= 0.55  # wading
	if dir != Vector3.ZERO:
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0, SPEED * 8.0 * delta)
	move_and_slide()


func _send_crane_input(active: bool) -> void:
	var v := Vector3.ZERO
	if active:
		v.x = Input.get_axis("move_right", "move_left")
		v.y = Input.get_axis("move_back", "move_forward")
		v.z = Input.get_axis("winch_down", "winch_up")
	world.rpc_id(1, "crane_input", v)


func _try_dig() -> void:
	if not world.dig_allowed():
		return
	if world.nearest_buried(global_position, DIG_REACH) >= 0:
		world.rpc_id(1, "request_dig")
		play_dig.rpc()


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


@rpc("authority", "call_local", "unreliable")
func play_dig() -> void:
	_dig_t = DIG_ANIM_TIME
	var spot := global_position - global_transform.basis.z * 0.9 + Vector3(0, 0.15, 0)
	get_tree().create_timer(DIG_ANIM_TIME * 0.55).timeout.connect(func() -> void:
		if is_inside_tree():
			Fx.mud(get_parent(), spot))
