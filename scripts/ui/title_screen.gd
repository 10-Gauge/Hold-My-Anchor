extends Control
## Title screen: Continue, New Game, Load Game, Join a Friend, Settings, Quit.
## It only collects choices; main.gd does the actual hosting and joining.

signal host_requested(save_id: String)
signal join_requested(address: String)
signal steam_join_requested(lobby_id: int)

const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const TitleLogo := preload("res://scripts/ui/title_logo.gd")

const VIGNETTE := """
shader_type canvas_item;
void fragment() {
	float d = distance(UV * vec2(1.6, 1.0), vec2(1.0, 0.45));
	float v = smoothstep(0.45, 1.25, d) * 0.7;
	float left = (1.0 - smoothstep(0.0, 0.5, UV.x)) * 0.5;
	COLOR = vec4(0.05, 0.03, 0.06, max(v, left));
}
"""

var _screen: Control
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.theme()
	_build_backdrop()
	_status = UIKit.label("", 16, Color(1, 0.8, 0.45))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# one line across the bottom, never squeezed into a column a letter wide
	_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_status.custom_minimum_size = Vector2(900, 0)
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_status.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_status.position.y -= 30
	add_child(_status)
	show_main()


func set_status(text: String) -> void:
	_status.text = text


func _build_backdrop() -> void:
	# the 3D harbour scene shows through; a painted vignette frames it
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = VIGNETTE
	mat.shader = sh
	shade.material = mat
	add_child(shade)
	var version := UIKit.label("Prototype build", 13, UIKit.MUTED)
	version.autowrap_mode = TextServer.AUTOWRAP_OFF
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.position += Vector2(-12, -8)
	add_child(version)


func _swap(screen: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = screen
	add_child(screen)
	_status.text = ""
	# sub-screens pop in like a sign swinging into view
	if screen is CenterContainer and screen.get_child_count() > 0:
		var panel: Control = screen.get_child(0)
		panel.modulate.a = 0.0
		panel.scale = Vector2(0.9, 0.9)
		panel.resized.connect(func() -> void: panel.pivot_offset = panel.size * 0.5)
		var tw := panel.create_tween()
		tw.tween_property(panel, "modulate:a", 1.0, 0.15)
		tw.parallel().tween_property(panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Sfx.play_ui("thud", -10.0)


# --- Main menu --------------------------------------------------------------------

func show_main() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var logo: Control = TitleLogo.new()
	logo.position = Vector2(60, 40)
	root.add_child(logo)

	# the menu is a wooden signboard hanging straight down off the logo's
	# ribbon, centred under it
	var board := UIKit.panel(400)
	board.position = Vector2(logo.position.x + TitleLogo.WIDTH * 0.5 - 200, 372)
	root.add_child(board)
	var centre_x := logo.position.x + TitleLogo.WIDTH * 0.5
	board.resized.connect(func() -> void:
		board.position.x = centre_x - board.size.x * 0.5
		# on short screens shrink the logo and signboard together so the
		# bottom button never drops off the edge
		var need := board.position.y + board.size.y + 28.0
		var room := get_viewport().get_visible_rect().size.y
		root.scale = Vector2.ONE * minf(1.0, room / need))
	var ropes := _Ropes.new()
	root.add_child(ropes)
	ropes.board = board
	ropes.logo = logo
	var box := UIKit.vbox(10)
	board.add_child(box)

	var recent := Saves.most_recent()
	var buttons: Array[Button] = []
	if not recent.is_empty():
		buttons.append(UIKit.button("Continue: %s" % recent.get("name", "?"), func() -> void: host_requested.emit(str(recent["id"]))))
	buttons.append(UIKit.button("New Game", show_new_game))
	var load_btn := UIKit.button("Load Game", show_load_game)
	load_btn.disabled = recent.is_empty()
	buttons.append(load_btn)
	buttons.append(UIKit.button("Join a Friend", show_join))
	buttons.append(UIKit.button("Settings", _open_settings))
	buttons.append(UIKit.button("Quit", func() -> void: get_tree().quit()))
	for i in buttons.size():
		var b := buttons[i]
		box.add_child(b)
		# slide in one after another
		b.modulate.a = 0.0
		var tw := b.create_tween()
		tw.tween_interval(0.08 + i * 0.06)
		tw.tween_property(b, "modulate:a", 1.0, 0.2)
	board.modulate.a = 0.0
	board.rotation = -0.06
	board.resized.connect(func() -> void: board.pivot_offset = Vector2(board.size.x * 0.5, 0))
	var btw := board.create_tween()
	btw.tween_property(board, "modulate:a", 1.0, 0.2)
	btw.parallel().tween_property(board, "rotation", 0.0, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_swap(root)
	buttons[0].grab_focus.call_deferred()


## Two ropes from the logo ribbon straight down to the signboard, with brass
## rings at both ends. Drawn over the board so the knots sit on top.
class _Ropes extends Control:
	var board: Control
	var logo  # TitleLogo

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if board == null or logo == null or board.modulate.a <= 0.01:
			return
		var a := board.modulate.a
		var xf := board.get_global_transform()
		var inset := 46.0
		for side in [-1.0, 1.0]:
			var local_x: float = board.size.x * 0.5 + side * (board.size.x * 0.5 - inset)
			var bottom: Vector2 = xf * Vector2(local_x, 12)
			var top: Vector2 = logo.position + logo.rope_point(bottom.x - logo.position.x - TitleLogo.WIDTH * 0.5)
			draw_line(top, bottom, Color(0.25, 0.16, 0.08, a), 9.0, true)
			draw_line(top, bottom, Color(0.82, 0.68, 0.44, a), 6.0, true)
			var n := int(top.distance_to(bottom) / 7.0)
			for i in n:
				var p := top.lerp(bottom, (i + 0.5) / n)
				draw_line(p + Vector2(-3, -2), p + Vector2(3, 2), Color(0.55, 0.42, 0.24, a), 1.5, true)
			for p in [top, bottom]:
				draw_arc(p, 7.0, 0, TAU, 18, Color(0.2, 0.13, 0.05, a), 5.0, true)
				draw_arc(p, 7.0, 0, TAU, 18, Color(0.93, 0.74, 0.3, a), 2.5, true)


func _open_settings() -> void:
	var s: Control = SettingsMenu.new()
	s.closed.connect(show_main)
	_swap(s)


# --- New game ---------------------------------------------------------------------

func show_new_game() -> void:
	var p := UIKit.panel()
	var box := UIKit.vbox(12)
	p.add_child(box)
	box.add_child(UIKit.title("New Game", 32))
	box.add_child(UIKit.label("You'll host this crew. Friends can join any time from \"Join a Friend\" or your Steam friends list, and you can invite them from the Esc menu.", 15, UIKit.MUTED))

	var barge := LineEdit.new()
	barge.text = "The Optimist"
	barge.max_length = 32
	box.add_child(UIKit.row("Barge name", barge))
	var sailor := _sailor_name_edit()
	box.add_child(UIKit.row("Your name", sailor))

	var start := func() -> void:
		Settings.set_value("gameplay", "player_name", sailor.text.strip_edges())
		Settings.save_settings()
		var id := Saves.create(barge.text)
		if id.is_empty():
			set_status("Couldn't create the save file. Is the disk full?")
			return
		host_requested.emit(id)
	barge.text_submitted.connect(func(_t: String) -> void: start.call())
	box.add_child(UIKit.button("Cast off", start))
	box.add_child(UIKit.button("Back", show_main, 16))
	_swap(UIKit.centered(p))
	barge.grab_focus.call_deferred()
	barge.select_all.call_deferred()


# --- Load game --------------------------------------------------------------------

func show_load_game() -> void:
	var p := UIKit.panel(620)
	var box := UIKit.vbox(12)
	p.add_child(box)
	box.add_child(UIKit.title("Load Game", 32))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := UIKit.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	var saves := Saves.list_saves()
	if saves.is_empty():
		list.add_child(UIKit.label("No saves yet. Start a New Game!", 16, UIKit.MUTED))
	for meta in saves:
		list.add_child(_save_row(meta))

	box.add_child(UIKit.button("Back", show_main, 16))
	_swap(UIKit.centered(p))


func _save_row(meta: Dictionary) -> Control:
	var id := str(meta["id"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var info := UIKit.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UIKit.label(str(meta.get("name", "Unnamed barge")), 18))
	info.add_child(UIKit.label("%s  ·  %d hauls  ·  played %s  ·  last %s" % [
		UIKit.cash(int(meta.get("money", 0))), int(meta.get("hauls", 0)),
		Saves.format_playtime(float(meta.get("playtime", 0))),
		Saves.format_date(float(meta.get("last_played", 0)))], 13, UIKit.MUTED))
	row.add_child(info)
	var play := UIKit.button("Play", func() -> void: host_requested.emit(id), 16)
	play.custom_minimum_size = Vector2(80, 40)
	row.add_child(play)
	var del := UIKit.button("Delete", func() -> void: _confirm_delete(id, str(meta.get("name", ""))), 16)
	del.custom_minimum_size = Vector2(80, 40)
	row.add_child(del)
	return row


func _confirm_delete(id: String, save_name: String) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Scuttle this save?"
	dialog.dialog_text = "Delete \"%s\" for good? This can't be undone." % save_name
	dialog.ok_button_text = "Delete"
	dialog.confirmed.connect(func() -> void:
		Saves.delete(id)
		if Saves.list_saves().is_empty():
			show_main()
		else:
			show_load_game())
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free())
	dialog.theme = UIKit.theme()
	add_child(dialog)
	dialog.popup_centered()


# --- Join -------------------------------------------------------------------------

func show_join() -> void:
	var p := UIKit.panel()
	var box := UIKit.vbox(12)
	p.add_child(box)
	box.add_child(UIKit.title("Join a Friend", 32))
	if SteamLink.available:
		box.add_child(UIKit.label("Friends out on the flats right now. You can also join from your Steam friends list, or accept an invite.", 14, UIKit.MUTED))
		var list := UIKit.vbox(6)
		box.add_child(list)
		var fill := func() -> void:
			for c in list.get_children():
				c.queue_free()
			var crews := SteamLink.friends_at_sea()
			if crews.is_empty():
				list.add_child(UIKit.label("Nobody's out yet. Ask a friend to host, then refresh.", 14, UIKit.MUTED))
			for crew in crews:
				var id := int(crew["lobby"])
				list.add_child(UIKit.button("Join %s" % crew["name"], func() -> void: steam_join_requested.emit(id), 16))
		fill.call()
		box.add_child(UIKit.button("Refresh", fill, 16))
		box.add_child(UIKit.label("Or on the same network, by IP address:", 14, UIKit.MUTED))
	else:
		box.add_child(UIKit.label("Steam isn't running (%s), so it's IP only. On the same Wi-Fi the host's address looks like 192.168.x.x. Over the internet they need UDP port %d forwarded." % [SteamLink.init_message, Net.DEFAULT_PORT], 14, UIKit.MUTED))

	var ip := LineEdit.new()
	ip.text = "127.0.0.1"
	ip.placeholder_text = "Host IP address"
	box.add_child(UIKit.row("Host IP", ip))
	var sailor := _sailor_name_edit()
	box.add_child(UIKit.row("Your name", sailor))

	var go := func() -> void:
		Settings.set_value("gameplay", "player_name", sailor.text.strip_edges())
		Settings.save_settings()
		var address := ip.text.strip_edges()
		join_requested.emit(address if not address.is_empty() else "127.0.0.1")
	ip.text_submitted.connect(func(_t: String) -> void: go.call())
	box.add_child(UIKit.button("Row out", go))
	box.add_child(UIKit.button("Back", show_main, 16))
	_swap(UIKit.centered(p))
	ip.grab_focus.call_deferred()


func _sailor_name_edit() -> LineEdit:
	var e := LineEdit.new()
	e.max_length = 16
	e.placeholder_text = "Your sailor's name"
	var saved := str(Settings.get_value("gameplay", "player_name"))
	e.text = saved if not saved.is_empty() else _random_name()
	return e


func _random_name() -> String:
	var names := ["Gus", "Barnaby", "Mags", "Old Pete", "Dot", "Skipper Lou", "Wet Kevin", "Brine Annie"]
	return names[randi() % names.size()]


func _unhandled_input(event: InputEvent) -> void:
	# Esc backs out of the sub-screens (settings handles its own)
	if event.is_action_pressed("ui_cancel") and _screen is CenterContainer:
		get_viewport().set_input_as_handled()
		show_main()
