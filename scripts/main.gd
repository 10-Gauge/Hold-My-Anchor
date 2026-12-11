extends Node3D
## Entry point: input map, title screen, pause menu, and swapping the world
## in and out as sessions start and end.
##
## Command line shortcuts (put them after `--`):
##   --host               host an unsaved session straight away
##   --continue           host the most recent save
##   --new-save="Name"    make a new save and host it
##   --join=127.0.0.1     join straight away
##   --name=Gus           sailor name for this run only
##   --quit-after=SECS    exit after a while (CI)
##   --no-intro           skip the loading screen and opening shot
##   --autotest           (with --host) run the scripted crane lift check and quit
##   --seatest            (with --host --with-barge) check the land, buoys and quay stop the hull, and quit
##   --inertiatest        (with --host --with-barge) check cargo on deck feels her stop, and quit
##   (--host, --autotest and --shots skip the crew lobby: sailors are handed out
##   automatically and the voyage starts at once)

const WorldScript := preload("res://scripts/world.gd")
const TitleScreen := preload("res://scripts/ui/title_screen.gd")
const PauseMenu := preload("res://scripts/ui/pause_menu.gd")
const TitleScene := preload("res://scripts/art/title_scene.gd")
const LoadingScreen := preload("res://scripts/ui/loading_screen.gd")
const MIN_LOADING_MS := 2500

var world: Node3D
var ui_layer: CanvasLayer
var title: Control
var pause: Control
var title_scene: Node3D
var _name_override := ""


func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_tree().root.theme = UIKit.theme()
	_setup_input_map()
	var quick := _quick_boot()
	if quick:
		_show_title_scene(true)

	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI"
	ui_layer.layer = 10
	add_child(ui_layer)

	title = TitleScreen.new()
	title.name = "TitleScreen"
	title.host_requested.connect(_host_save)
	title.join_requested.connect(_join)
	title.steam_join_requested.connect(_join_steam)
	ui_layer.add_child(title)

	pause = PauseMenu.new()
	pause.name = "PauseMenu"
	pause.visible = false
	pause.resume_requested.connect(_close_pause)
	pause.save_requested.connect(_save_from_menu)
	pause.leave_requested.connect(_leave)
	pause.quit_requested.connect(_quit)
	pause.invite_requested.connect(SteamLink.invite_friends)
	SteamLink.invite_accepted.connect(_join_steam)
	ui_layer.add_child(pause)

	Net.session_started.connect(_on_session_started)
	Net.session_ended.connect(_on_session_ended)
	Net.connection_failed.connect(func(reason: String) -> void: title.set_status(reason))
	_handle_cmdline.call_deferred()
	if not quick:
		title.visible = false
		_boot.call_deferred()


## Tests, servers and straight-into-a-game launches skip the loading screen
## and the opening shot.
func _quick_boot() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	for arg in OS.get_cmdline_user_args():
		if arg in ["--host", "--autotest", "--continue", "--no-intro"] or arg.begins_with("--shots=") \
				or arg.begins_with("--join=") or arg.begins_with("--new-save="):
			return true
	return false


## Loading screen while the models load, then the opening shot into the menu.
func _boot() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var loading: Control = LoadingScreen.new()
	layer.add_child(loading)
	var start := Time.get_ticks_msec()
	await loading.preload_assets(func(k: float) -> void: loading.progress = k * 0.85)
	loading.set_status("Rigging the barge...")
	loading.progress = 0.92
	await get_tree().process_frame
	await get_tree().process_frame
	if world != null:
		layer.queue_free()
		return
	_show_title_scene(true)
	loading.progress = 1.0
	while not loading.caught_up() or Time.get_ticks_msec() - start < MIN_LOADING_MS:
		await get_tree().process_frame
	if world == null and title_scene != null:
		title_scene.intro_finished.connect(_reveal_title)
		title_scene.play_intro()
		if "--boot-test" in OS.get_cmdline_user_args():
			title_scene.skip_intro()
	var tw := loading.create_tween()
	tw.tween_property(loading, "modulate:a", 0.0, 0.45)
	await tw.finished
	layer.queue_free()


func _reveal_title() -> void:
	if world != null:
		return
	title.visible = true
	title.modulate.a = 0.0
	title.show_main()
	var tw := title.create_tween()
	tw.tween_property(title, "modulate:a", 1.0, 0.8)
	if "--boot-test" in OS.get_cmdline_user_args():
		# CI: made it through the loading screen and intro to the menu
		await tw.finished
		print("BOOT OK in %.1f s" % (Time.get_ticks_msec() / 1000.0))
		get_tree().quit()


func _handle_cmdline() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg == "--host" or arg == "--autotest" or arg.begins_with("--shots="):
			Net.auto_pick = true
	if DisplayServer.get_name() == "headless":
		Net.auto_pick = true
	for arg in args:
		if arg.begins_with("--name="):
			_name_override = arg.trim_prefix("--name=")
	for arg in args:
		if arg == "--host":
			Saves.current_id = ""
			_start_host(true)
		elif arg == "--continue":
			var recent := Saves.most_recent()
			if not recent.is_empty():
				_host_save(str(recent["id"]))
		elif arg.begins_with("--new-save="):
			_host_save(Saves.create(arg.trim_prefix("--new-save=")))
		elif arg.begins_with("--join="):
			_join(arg.trim_prefix("--join="))
		elif arg.begins_with("--quit-after="):
			get_tree().create_timer(float(arg.trim_prefix("--quit-after="))).timeout.connect(_quit)
	for arg in args:
		if arg.begins_with("--shots="):
			var shots: Node = load("res://tests/screenshots.gd").new()
			shots.name = "Screenshots"
			add_child(shots)
	var lobby := SteamLink.take_launch_lobby()
	if lobby != 0:
		_join_steam(lobby)
	if "--newstart" in args:
		var first: Node = load("res://tests/new_start_test.gd").new()
		first.name = "NewStartTest"
		add_child(first)
	if "--inertiatest" in args:
		var deck: Node = load("res://tests/deck_inertia_test.gd").new()
		deck.name = "DeckInertiaTest"
		add_child(deck)
	if "--seatest" in args:
		var sea: Node = load("res://tests/sea_test.gd").new()
		sea.name = "SeaTest"
		add_child(sea)
	if "--autotest" in args:
		var test: Node = load("res://tests/crane_lift_test.gd").new()
		test.name = "Autotest"
		add_child(test)


func _player_name() -> String:
	if not _name_override.is_empty():
		return _name_override
	var n := str(Settings.get_value("gameplay", "player_name")).strip_edges()
	if n.is_empty() and SteamLink.available:
		n = SteamLink.persona
	return n if not n.is_empty() else "Sailor"


# --- Starting and ending sessions -------------------------------------------------

func _host_save(save_id: String) -> void:
	if save_id.is_empty():
		title.set_status("Couldn't open that save.")
		return
	Saves.current_id = save_id
	_start_host()


## enet: skip Steam even if it's running (command-line hosting for tests and LAN)
func _start_host(enet: bool = false) -> void:
	Net.local_name = _player_name()
	var err := Net.host_enet() if enet else Net.host()
	if err != OK:
		Saves.current_id = ""
		title.set_status("Couldn't host (error %d). Is another copy of the game already hosting?" % err)
	elif SteamLink.available and not enet:
		title.set_status("Opening a Steam lobby...")


func _join_steam(lobby_id: int) -> void:
	if world != null:
		_leave()
	Saves.current_id = ""
	Net.local_name = _player_name()
	title.set_status("Rowing out to your friend's barge...")
	Net.join_steam(lobby_id)


func _join(address: String) -> void:
	Saves.current_id = ""
	Net.local_name = _player_name()
	var err := Net.join(address)
	if err != OK:
		title.set_status("Couldn't start joining (error %d)." % err)
	else:
		title.set_status("Rowing out to %s..." % address)


func _on_session_started() -> void:
	if world != null:
		return
	title.visible = false
	_show_title_scene(false)
	world = WorldScript.new()
	world.name = "World"
	add_child(world)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_session_ended(reason: String) -> void:
	if world != null:
		world.queue_free()
		world = null
	Saves.current_id = ""
	pause.visible = false
	title.visible = true
	_show_title_scene(true)
	title.show_main()
	title.set_status(reason)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_title_scene(on: bool) -> void:
	Sfx.music_mode("title" if on else "game")
	Sfx.music(true)
	Sfx.music_volume(-6.0 if on else -13.0)
	if on and title_scene == null:
		title_scene = TitleScene.new()
		title_scene.name = "TitleScene"
		add_child(title_scene)
	elif not on and title_scene != null:
		title_scene.queue_free()
		title_scene = null


func _save_from_menu() -> void:
	if world != null and multiplayer.is_server():
		world.save_now(true)


func _leave() -> void:
	if world != null and multiplayer.is_server():
		world.save_now(false)
	Net.leave("Back on dry land.")


func _quit() -> void:
	if world != null and multiplayer.is_server():
		world.save_now(false)
	Settings.save_settings()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


# --- Pause menu -------------------------------------------------------------------

func _open_pause() -> void:
	pause.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_pause() -> void:
	pause.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if world != null and not pause.visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_open_pause()


# --- Input ------------------------------------------------------------------------

func _setup_input_map() -> void:
	_bind_key("move_forward", KEY_W)
	_bind_key("move_back", KEY_S)
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("jump", KEY_SPACE)
	_bind_key("sprint", KEY_SHIFT)
	_bind_key("dive", KEY_CTRL)  # in deep water: swim down
	_bind_key("interact", KEY_E)
	_bind_key("let_go", KEY_X)
	_bind_key("winch_up", KEY_R)
	_bind_key("winch_down", KEY_F)
	_bind_key("drive_view", KEY_F)  # at the wheel or in the digger: behind-the-boat view
	_bind_key("pause", KEY_ESCAPE)
	_bind_key("chart", KEY_M)
	_bind_key("crew", KEY_C)
	_bind_key("ledger", KEY_L)
	_bind_key("dev_panel", KEY_F8)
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
