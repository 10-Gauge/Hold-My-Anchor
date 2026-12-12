extends Node3D
## The 3D backdrop behind the title screen: the barge at golden hour, a car
## that's just been landed on deck, a few sailors admiring it, and a camera
## drifting slowly round. play_intro() runs a short opening shot first: the
## car being lowered onto the deck while the crew watches, ending on the
## title camera.

signal intro_finished

const SceneryScript := preload("res://scripts/art/scenery.gd")
const CraneScript := preload("res://scripts/crane.gd")
const SalvageScript := preload("res://scripts/salvage.gd")
const PlayerScript := preload("res://scripts/player.gd")

const INTRO_LEN := 12.0
const MENU_AT := 10.2   # the menu starts sliding in while the camera settles
const CAR_REST := Vector3(0.3, 2.62, 3.4)
const CAR_DROP := 4.5
const LAND_AT := 7.6

var _cam: Camera3D
var _t := 0.0
var _crane: Node3D
var _car: RigidBody3D
var _crew: Array = []
var _intro := -1.0
var _menu_sent := false
var _landed := true
var _shake := 0.0
var _skip_fade := 0.0
var _overlay: CanvasLayer
var _black: ColorRect
var _caption: Label
var _skip_hint: Label


func _ready() -> void:
	var scenery := SceneryScript.new()
	add_child(scenery)
	# nothing has placed the channel markers here, so they'd all stand on deck
	for m in scenery._marks:
		m.visible = false

	var crane: Node3D = CraneScript.new()
	crane.position = Vector3(0, 2.0, -5.0)
	add_child(crane)
	crane.hook.freeze = true
	crane.set_process(true)
	_crane = crane

	var car: RigidBody3D = SalvageScript.new()
	add_child(car)
	car.freeze = true
	car.buried = false
	car.dig = 1.0
	_car = car
	_place_car(0.0)
	car.rigged = [0, 1, 2, 3]
	car.refresh_visuals()
	# swing the boom so its tip hangs straight over the slings
	var ring: Vector3 = car.hook_position_global()
	var flat := Vector3(ring.x - crane.global_position.x, 0, ring.z - crane.global_position.z)
	crane.yaw = atan2(-flat.x, -flat.z)
	crane.boom_length = clampf(flat.length(), 4.0, 12.0)
	crane.attached = car
	# keep the crane where it's set even if a network session is still
	# winding down (a client's crane chases the host's last numbers)
	crane.set("_net_yaw", crane.yaw)
	crane.set("_net_boom", crane.boom_length)
	_hang_hook()

	var crew := [
		[901, Color(0.85, 0.33, 0.25), Vector3(2.6, 2.06, 1.2), 2.6],
		[902, Color(0.25, 0.55, 0.85), Vector3(-2.2, 2.06, 5.8), -2.2],
		[903, Color(0.95, 0.75, 0.2), Vector3(2.9, 2.06, 5.4), 2.2],
	]
	for c in crew:
		var p: CharacterBody3D = PlayerScript.new()
		p.peer_id = c[0]
		p.crew_color = c[1]
		p.display_name = ""
		p.set("character", [2, 0, 6][c[0] - 901])
		p.set_multiplayer_authority(c[0])
		p.position = c[2]
		p.rotation.y = c[3]
		add_child(p)
		_crew.append(p)
		# no health bars in the opening shot
		for bar in p._hp_root.get_children():
			bar.visible = false

	_cam = Camera3D.new()
	_cam.fov = 55
	add_child(_cam)
	_cam.make_current()


func _place_car(lift: float) -> void:
	_car.global_transform = Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.04), CAR_REST + Vector3(0, lift, 0))


## Once she's down: the slings come off and the hook goes up clear of her,
## hanging straight down from the boom tip.
var _unhooked := false


func _unhook() -> void:
	if _unhooked:
		return
	_unhooked = true
	_car.rigged = []
	_car.refresh_visuals()
	_crane.attached = null
	_crane.call("_apply_turret")
	var tip: Vector3 = _crane.tip_global()
	var drop := clampf(tip.y - (_car.global_position.y + 2.4), 1.0, 6.0)
	_crane.set("rope_length", drop)
	_crane.hook.global_position = tip - Vector3(0, drop, 0)


func _hang_hook() -> void:
	if _unhooked:
		return
	_crane.call("_apply_turret")
	var ring: Vector3 = _car.hook_position_global()
	_crane.set("rope_length", _crane.tip_global().y - ring.y)
	_crane.hook.global_position = ring


## The opening shot. Any key or click skips to the menu.
func play_intro() -> void:
	# back on the hook for the drop
	if _unhooked:
		_unhooked = false
		_car.rigged = [0, 1, 2, 3]
		_car.refresh_visuals()
		_crane.attached = _car
	_intro = 0.0
	_landed = false
	_menu_sent = false
	_overlay = CanvasLayer.new()
	_overlay.layer = 15
	add_child(_overlay)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_black)
	_caption = UIKit.title("Low tide, somewhere off the Saltmere coast", 30)
	_caption.add_theme_color_override("font_color", Color(1.0, 0.94, 0.8))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_caption.position.y -= 90
	_caption.modulate.a = 0.0
	_overlay.add_child(_caption)
	_skip_hint = UIKit.label("Press any key to skip", 14, Color(1, 1, 1, 0.55))
	_skip_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_skip_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip_hint.position += Vector2(-16, -12)
	_overlay.add_child(_skip_hint)
	_process(0.0)


func is_playing_intro() -> bool:
	return _intro >= 0.0


func skip_intro() -> void:
	if _intro < 0.0 or _intro >= MENU_AT:
		return
	_intro = MENU_AT
	if not _landed:
		_landed = true
		_place_car(0.0)
		_hang_hook()
	_skip_fade = 0.5


func _unhandled_input(event: InputEvent) -> void:
	if _intro < 0.0 or _intro >= MENU_AT:
		return
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		get_viewport().set_input_as_handled()
		skip_intro()


func _orbit_pos(t: float) -> Vector3:
	var a := 0.9 + t * 0.035
	var r := 21.0
	return Vector3(cos(a) * r, 7.5 + sin(t * 0.2) * 0.6, sin(a) * r + 2.0)


const ORBIT_LOOK := Vector3(0, 3.2, 0)


func _process(delta: float) -> void:
	if _intro >= 0.0:
		_run_intro(delta)
		return
	_unhook()
	_t += delta
	_cam.position = _orbit_pos(_t)
	_cam.look_at(ORBIT_LOOK, Vector3.UP)


func _run_intro(delta: float) -> void:
	# after a hitch, carry on from where it was rather than jump ahead
	delta = minf(delta, 0.05)
	_intro += delta
	var t := _intro
	var smooth_k := func(x: float) -> float: return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))

	# the car comes down on the hook and lands with a thump
	if not _landed:
		var k: float = clampf((t - 3.6) / (LAND_AT - 3.6), 0.0, 1.0)
		var lift := CAR_DROP * (1.0 - (1.0 - pow(1.0 - k, 2.2)))
		lift += sin(t * 2.3) * 0.06 * (1.0 - k)
		_place_car(lift)
		_hang_hook()
		if t >= LAND_AT:
			_landed = true
			_place_car(0.0)
			_hang_hook()
			_shake = 0.35
			Sfx.play("thud", CAR_REST, 2.0)
			Sfx.play("clunk", CAR_REST + Vector3(0, 1, 0), -2.0)
			for p in _crew:
				get_tree().create_timer(randf_range(0.15, 0.5)).timeout.connect(p.cheer)
	elif t >= LAND_AT + 1.4:
		_unhook()

	var pos: Vector3
	var look: Vector3
	var car_look: Vector3 = _car.global_position + Vector3(0, 0.5, 0)
	if t < 4.0:
		# wide and low over the water, drifting in on the barge
		var k: float = smooth_k.call(t / 4.0)
		pos = Vector3(-40, 2.6, 32).lerp(Vector3(-25, 4.2, 19), k)
		look = Vector3(0, 3.0, 0).lerp(Vector3(0, 3.6, 1.5), k)
	elif t < 8.6:
		# down on deck, looking up at the car coming in to land
		var k: float = smooth_k.call((t - 4.0) / 4.6)
		pos = Vector3(-4.3, 2.9, 0.6).lerp(Vector3(-3.5, 2.8, 1.3), k)
		look = car_look
	else:
		# pull up and back to where the title camera picks it up
		var k: float = smooth_k.call((t - 8.6) / (INTRO_LEN - 8.6))
		pos = Vector3(-3.5, 2.8, 1.3).lerp(_orbit_pos(0.0), k)
		look = car_look.lerp(ORBIT_LOOK, k)
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		# a smooth rattle: a fresh random jump each frame turns into a buzz on a fast screen
		pos += Vector3(sin(t * 71.0) + sin(t * 43.0 + 1.0), sin(t * 83.0) + sin(t * 37.0 + 2.0), 0) * _shake * 0.06
	_cam.position = pos
	_cam.look_at(look, Vector3.UP)

	# fades: in from black, a quick dip on the cut, caption over the first shot
	var a := 1.0 - clampf(t / 1.2, 0.0, 1.0)
	a = maxf(a, 1.0 - clampf(absf(t - 4.0) / 0.25, 0.0, 1.0))
	_skip_fade = maxf(_skip_fade - delta, 0.0)
	_black.color.a = maxf(a, _skip_fade / 0.5)
	_caption.modulate.a = clampf(minf((t - 0.8) / 0.6, (3.6 - t) / 0.4), 0.0, 1.0)
	_skip_hint.modulate.a = clampf((MENU_AT - t) / 0.5, 0.0, 1.0)

	if t >= MENU_AT and not _menu_sent:
		_menu_sent = true
		intro_finished.emit()
	if t >= INTRO_LEN:
		_intro = -1.0
		_t = 0.0
		_overlay.queue_free()
		_overlay = null
