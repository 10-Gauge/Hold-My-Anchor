extends Node3D
## Entry point: input map, the title menu, and swapping the world in and out.
##
## Command line shortcuts for quick two-window testing (put them after `--`):
##   --host            host straight away
##   --join=127.0.0.1  join straight away
##   --name=Gus        set your sailor's name
##   --autotest        (with --host) run the scripted crane lift check and quit

const WorldScript := preload("res://scripts/world.gd")

var world: Node3D
var menu_layer: CanvasLayer
var name_edit: LineEdit
var ip_edit: LineEdit
var status_label: Label


func _ready() -> void:
	_setup_input_map()
	_build_menu()
	Net.session_started.connect(_on_session_started)
	Net.session_ended.connect(_on_session_ended)
	Net.connection_failed.connect(_on_connection_failed)
	_handle_cmdline.call_deferred()


func _handle_cmdline() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--name="):
			name_edit.text = arg.trim_prefix("--name=")
	for arg in args:
		if arg == "--host":
			_on_host_pressed()
		elif arg.begins_with("--join="):
			ip_edit.text = arg.trim_prefix("--join=")
			_on_join_pressed()
		elif arg.begins_with("--quit-after="):
			# used by CI to run a session for a while and exit cleanly
			get_tree().create_timer(float(arg.trim_prefix("--quit-after="))).timeout.connect(get_tree().quit)
	if "--autotest" in args:
		var test: Node = load("res://tests/crane_lift_test.gd").new()
		test.name = "Autotest"
		add_child(test)


# --- Menu -------------------------------------------------------------------

func _build_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.name = "Menu"
	add_child(menu_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.13, 0.17)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var title := Label.new()
	title.text = "HOLD MY ANCHOR"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Prototype 1: the two-person crane lift"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(1, 1, 1, 0.7)
	box.add_child(sub)

	box.add_child(HSeparator.new())

	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Your sailor's name"
	name_edit.text = _default_name()
	name_edit.max_length = 16
	box.add_child(name_edit)

	var host_btn := Button.new()
	host_btn.text = "Host a barge"
	host_btn.pressed.connect(_on_host_pressed)
	box.add_child(host_btn)

	var join_row := HBoxContainer.new()
	box.add_child(join_row)
	ip_edit = LineEdit.new()
	ip_edit.text = "127.0.0.1"
	ip_edit.placeholder_text = "Host IP"
	ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(ip_edit)
	var join_btn := Button.new()
	join_btn.text = "Join"
	join_btn.pressed.connect(_on_join_pressed)
	join_row.add_child(join_btn)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.modulate = Color(1, 0.85, 0.5)
	box.add_child(status_label)

	box.add_child(HSeparator.new())

	var help := Label.new()
	help.text = (
		"On foot: WASD move, mouse look, Space jump\n"
		+ "E use (crane cab, grab hook, clip/unclip)\n"
		+ "Left click dig   1-6 hand signals   Esc free mouse\n"
		+ "In the cab: A/D swing, W/S boom, R/F winch, X let go"
	)
	help.modulate = Color(1, 1, 1, 0.6)
	help.add_theme_font_size_override("font_size", 13)
	box.add_child(help)


func _default_name() -> String:
	var names := ["Gus", "Barnaby", "Mags", "Old Pete", "Dot", "Skipper Lou", "Wet Kevin"]
	return names[randi() % names.size()]


func _on_host_pressed() -> void:
	Net.local_name = name_edit.text
	var err := Net.host()
	if err != OK:
		status_label.text = "Couldn't host (error %d). Is another copy already hosting?" % err


func _on_join_pressed() -> void:
	Net.local_name = name_edit.text
	var address := ip_edit.text.strip_edges()
	if address.is_empty():
		address = "127.0.0.1"
	var err := Net.join(address)
	if err != OK:
		status_label.text = "Couldn't start joining (error %d)." % err
	else:
		status_label.text = "Rowing out to %s..." % address


func _on_connection_failed(reason: String) -> void:
	status_label.text = reason


# --- Session lifecycle ------------------------------------------------------

func _on_session_started() -> void:
	if world != null:
		return
	status_label.text = ""
	menu_layer.visible = false
	world = WorldScript.new()
	world.name = "World"
	add_child(world)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_session_ended(reason: String) -> void:
	if world != null:
		world.queue_free()
		world = null
	menu_layer.visible = true
	status_label.text = reason
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Input ------------------------------------------------------------------

func _setup_input_map() -> void:
	_bind_key("move_forward", KEY_W)
	_bind_key("move_back", KEY_S)
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("jump", KEY_SPACE)
	_bind_key("interact", KEY_E)
	_bind_key("let_go", KEY_X)
	_bind_key("winch_up", KEY_R)
	_bind_key("winch_down", KEY_F)
	_bind_key("free_mouse", KEY_ESCAPE)
	_bind_key("leave", KEY_F10)
	var keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
	for i in keys.size():
		_bind_key("signal_%d" % (i + 1), keys[i])
	_bind_mouse("dig", MOUSE_BUTTON_LEFT)


func _bind_key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)


func _bind_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("leave") and Net.is_in_session():
		Net.leave()
