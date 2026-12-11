extends Control
## Settings screen, shared by the title screen and the pause menu.
## Changes apply live; they're written to disk when you leave the screen.

signal closed

var _refreshers: Array[Callable] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# a preset changes several controls at once
	Settings.changed.connect(func() -> void:
		for r in _refreshers:
			r.call())
	theme = UIKit.theme()
	add_child(UIKit.backdrop(Color(0, 0, 0, 0.55)))

	var p := UIKit.panel(640)
	add_child(UIKit.centered(p))
	var box := UIKit.vbox(14)
	p.add_child(box)
	box.add_child(UIKit.title("Settings", 32))

	var tabs := TabContainer.new()
	box.add_child(tabs)
	for page in [_graphics_tab(), _audio_tab(), _controls_tab(), _gameplay_tab()]:
		var scroll := ScrollContainer.new()
		scroll.name = page.name
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(page)
		tabs.add_child(scroll)
	# as tall as there's room for, leaving the title and the buttons on screen
	var fit := func() -> void:
		tabs.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 210.0, 240.0, 640.0)
	fit.call()
	resized.connect(fit)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	var reset := UIKit.button("Reset to defaults", _on_reset, 16)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(reset)
	var back := UIKit.button("Back", close, 16)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(back)
	back.grab_focus.call_deferred()


func close() -> void:
	Settings.save_settings()
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _on_reset() -> void:
	Settings.reset_to_defaults()
	for r in _refreshers:
		r.call()


# --- Tabs -----------------------------------------------------------------------

func _tab(tab_name: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.name = tab_name
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	var box := UIKit.vbox(12)
	margin.add_child(box)
	return box


func _graphics_tab() -> Control:
	var box := _tab("Graphics")
	box.add_child(UIKit.row("Quality preset", _option_values("graphics", "preset",
		["Potato (very old PCs)", "Low", "Medium", "High", "Ultra", "Max (monster PCs only)", "Custom"],
		[Settings.Preset.POTATO, Settings.Preset.LOW, Settings.Preset.MEDIUM, Settings.Preset.HIGH,
		Settings.Preset.ULTRA, Settings.Preset.MAX, Settings.Preset.CUSTOM])))
	box.add_child(UIKit.row("Display mode", _option("graphics", "window_mode",
		["Windowed", "Borderless fullscreen", "Fullscreen"])))
	box.add_child(UIKit.row("Resolution", _resolution_option()))
	var drawing := UIKit.label("", 14, UIKit.MUTED)
	_refreshers.append(func() -> void: drawing.text = Settings.picture_note())
	box.add_child(UIKit.row("", drawing))
	drawing.text = Settings.picture_note()
	get_window().size_changed.connect(func() -> void: drawing.text = Settings.picture_note())
	box.add_child(UIKit.row("Menu and text size", _slider("graphics", "ui_scale", 0.75, 1.75, 0.05, "%d%%", 100.0)))
	box.add_child(UIKit.row("V-Sync", _check("graphics", "vsync")))
	box.add_child(UIKit.row("Frame rate cap", _option_values("graphics", "max_fps",
		["Unlimited", "30", "60", "120", "144", "240"], [0, 30, 60, 120, 144, 240])))
	box.add_child(UIKit.row("Render scale", _slider("graphics", "render_scale", 0.5, 2.0, 0.05, "%d%%", 100.0)))
	box.add_child(UIKit.row("Anti-aliasing", _option("graphics", "msaa", ["Off", "2x MSAA", "4x MSAA", "8x MSAA"])))
	box.add_child(UIKit.row("Shadows", _option("graphics", "shadows", ["Off", "Low", "High", "Ultra", "Max (lamps too)"])))
	box.add_child(UIKit.row("Effects", _option("graphics", "effects",
		["Off", "Low (ambient occlusion)", "Medium (+ bounce light)", "High (+ light fog)", "Ultra (+ reflections)", "Max (the same, finer)"])))
	box.add_child(UIKit.row("Beach clutter", _option("graphics", "detail", ["Bare", "Low", "Medium", "High", "Everything"])))
	box.add_child(UIKit.row("Sailor outlines", _check("graphics", "ink_outlines")))
	box.add_child(UIKit.row("Field of view", _slider("graphics", "fov", 60.0, 100.0, 1.0, "%d", 1.0)))
	return box.get_parent()


func _audio_tab() -> Control:
	var box := _tab("Audio")
	box.add_child(UIKit.row("Master volume", _slider("audio", "master", 0.0, 1.0, 0.05, "%d%%", 100.0)))
	box.add_child(UIKit.row("Music", _slider("audio", "music", 0.0, 1.0, 0.05, "%d%%", 100.0)))
	box.add_child(UIKit.row("Sound effects", _slider("audio", "sfx", 0.0, 1.0, 0.05, "%d%%", 100.0)))
	box.add_child(UIKit.row("Sailor voices", _slider("audio", "voice", 0.0, 1.0, 0.05, "%d%%", 100.0)))
	return box.get_parent()


func _controls_tab() -> Control:
	var box := _tab("Controls")
	box.add_child(UIKit.row("Mouse sensitivity", _slider("controls", "mouse_sensitivity", 0.2, 3.0, 0.1, "%.1fx", 1.0)))
	box.add_child(UIKit.row("Invert mouse Y", _check("controls", "invert_y")))
	box.add_child(UIKit.label(
		"WASD move  ·  Shift sprint  ·  Mouse look  ·  Space jump  ·  E use  ·  Hold left mouse to dig\n"
		+ "1-6 hand signals  ·  Esc pause menu\n"
		+ "Crane cab: A/D swing  ·  W/S boom  ·  R raise hook  ·  F lower hook  ·  X let go",
		14, UIKit.MUTED))
	return box.get_parent()


func _gameplay_tab() -> Control:
	var box := _tab("Gameplay")
	var name_edit := LineEdit.new()
	name_edit.max_length = 16
	name_edit.placeholder_text = "Your sailor's name"
	name_edit.text = str(Settings.get_value("gameplay", "player_name"))
	name_edit.text_changed.connect(func(t: String) -> void: Settings.set_value("gameplay", "player_name", t))
	_refreshers.append(func() -> void: name_edit.text = str(Settings.get_value("gameplay", "player_name")))
	box.add_child(UIKit.row("Sailor name", name_edit))
	box.add_child(UIKit.row("Sailor language", _option("gameplay", "language",
		["Salty (full cussing)", "Bleeped (#@!%)", "Clean (family friendly)"])))
	box.add_child(UIKit.row("Show control hints", _check("gameplay", "show_hints")))
	box.add_child(UIKit.row("Slack Tide (host: double low tide)", _check("gameplay", "slack_tide")))
	box.add_child(UIKit.row("Dev mode (host: free shop, all spots, endless fuel, F8 panel)", _check("gameplay", "dev_mode")))
	return box.get_parent()


# --- Control builders -------------------------------------------------------------

func _option(section: String, key: String, items: Array) -> OptionButton:
	var values: Array = []
	for i in items.size():
		values.append(i)
	return _option_values(section, key, items, values)


func _option_values(section: String, key: String, items: Array, values: Array) -> OptionButton:
	var ob := OptionButton.new()
	for item in items:
		ob.add_item(str(item))
	var refresh := func() -> void:
		var idx := values.find(int(Settings.get_value(section, key)))
		ob.select(maxi(idx, 0))
	refresh.call()
	_refreshers.append(refresh)
	ob.item_selected.connect(func(i: int) -> void: Settings.set_value(section, key, values[i]))
	return ob


func _resolution_option() -> OptionButton:
	var ob := OptionButton.new()
	var values: Array = Settings.resolution_choices()
	for v in values:
		if v == "native":
			var n := Settings.native_size()
			ob.add_item("Native (%d x %d)" % [n.x, n.y])
		else:
			ob.add_item(str(v).replace("x", " x "))
	var refresh := func() -> void:
		ob.select(maxi(values.find(str(Settings.get_value("graphics", "resolution"))), 0))
	refresh.call()
	_refreshers.append(refresh)
	ob.item_selected.connect(func(i: int) -> void: Settings.set_value("graphics", "resolution", values[i]))
	return ob


func _check(section: String, key: String) -> CheckButton:
	var cb := CheckButton.new()
	cb.button_pressed = bool(Settings.get_value(section, key))
	_refreshers.append(func() -> void: cb.set_pressed_no_signal(bool(Settings.get_value(section, key))))
	cb.toggled.connect(func(on: bool) -> void: Settings.set_value(section, key, on))
	return cb


func _slider(section: String, key: String, lo: float, hi: float, step: float, fmt: String, display_mult: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(s)
	var value_label := UIKit.label("", 15)
	value_label.custom_minimum_size = Vector2(56, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(value_label)
	var show := func(v: float) -> void:
		value_label.text = fmt % (v * display_mult) if "%d" not in fmt else fmt % int(round(v * display_mult))
	s.set_value_no_signal(float(Settings.get_value(section, key)))
	show.call(s.value)
	_refreshers.append(func() -> void:
		s.set_value_no_signal(float(Settings.get_value(section, key)))
		show.call(s.value))
	s.value_changed.connect(func(v: float) -> void:
		show.call(v)
		Settings.set_value(section, key, v))
	return h
