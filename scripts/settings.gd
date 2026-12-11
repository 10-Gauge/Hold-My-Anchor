extends Node
## Player settings: graphics, audio, controls and gameplay. Stored per
## machine in user://settings.cfg and applied as soon as they change.

signal changed

const PATH := "user://settings.cfg"

enum WindowMode { WINDOWED, BORDERLESS, FULLSCREEN }
enum Shadows { OFF, LOW, HIGH, ULTRA, MAX }
enum Preset { POTATO, LOW, MEDIUM, HIGH, ULTRA, CUSTOM, MAX }  # saved by number: add new ones at the end
enum Language { SALTY, BLEEPED, CLEAN }

const DEFAULTS := {
	"graphics": {
		"window_mode": WindowMode.FULLSCREEN,
		"resolution": "native", # or "1920x1080"
		"ui_scale": 1.0,        # on top of the automatic scaling to the screen
		"vsync": true,
		"max_fps": 0,          # 0 = unlimited
		"render_scale": 1.0,
		"msaa": 2,             # 0 off, 1 2x, 2 4x, 3 8x
		"preset": Preset.HIGH,
		"shadows": Shadows.HIGH,
		"effects": 3,          # 0 off .. 5 max (AO, bounce light, fog, reflections, GI)
		"detail": 3,           # 0 bare .. 4 everything: beach clutter and how far off it's drawn
		"ink_outlines": false, # cartoon ink lines around the sailors
		"fov": 75.0,
	},
	"audio": {
		"master": 0.8,
		"music": 0.7,
		"sfx": 0.8,
		"voice": 0.8,
	},
	"controls": {
		"mouse_sensitivity": 1.0,
		"invert_y": false,
	},
	"gameplay": {
		"player_name": "",
		"language": Language.SALTY,
		"show_hints": true,
		"slack_tide": false,   # host only: doubles the low tide window
		"dev_mode": false,     # host only, for playtests: free shop, all spots, endless fuel, [F8] panel
		"look": {},            # what you last wore from the sea chest
	},
}

## What each quality preset sets. Potato is for integrated graphics on old
## laptops; Ultra turns on everything the renderer has, and Max also draws the
## picture bigger than the screen and shrinks it down.
const PRESETS := {
	Preset.POTATO: {"render_scale": 0.5, "msaa": 0, "shadows": Shadows.OFF, "effects": 0, "detail": 0},
	Preset.LOW: {"render_scale": 0.7, "msaa": 0, "shadows": Shadows.LOW, "effects": 0, "detail": 1},
	Preset.MEDIUM: {"render_scale": 0.85, "msaa": 1, "shadows": Shadows.LOW, "effects": 1, "detail": 2},
	Preset.HIGH: {"render_scale": 1.0, "msaa": 2, "shadows": Shadows.HIGH, "effects": 3, "detail": 3},
	Preset.ULTRA: {"render_scale": 1.0, "msaa": 3, "shadows": Shadows.ULTRA, "effects": 4, "detail": 3},
	Preset.MAX: {"render_scale": 1.5, "msaa": 2, "shadows": Shadows.MAX, "effects": 5, "detail": 4},
}

## Offered in the resolution list when they fit on the screen.
const RESOLUTIONS := ["5120x2160", "3840x2160", "3440x1440", "2560x1440", "2560x1080",
	"1920x1080", "1600x900", "1366x768", "1280x720"]

const AUDIO_BUSES := ["Music", "SFX", "Voice"]

## Words the language filter knows about, with their "clean" stand-ins.
const SALTY_WORDS := {
	"bloody": "flippin'",
	"blasted": "blessed",
	"damn": "darn",
	"damned": "darned",
	"hell": "heck",
	"arse": "behind",
	"bollocks": "barnacles",
	"crap": "crud",
	"bastard": "rascal",
	"god help us": "heaven help us",
	"arses": "behinds",
	"bastards": "rascals",
	"shit": "shoot",
	"shite": "shoot",
	"piss": "pee",
	"pissed": "peeved",
	"bugger": "blighter",
	"buggered": "banjaxed",
	"sod": "swab",
	"sods": "swabs",
	"son of a bitch": "son of a gun",
	"bitch": "beast",
	"fuck": "fudge",
	"fucking": "flippin'",
	"knackered": "tuckered",
	"cack-handed": "butter-fingered",
}

var _values: Dictionary = {}
var _display_changed := false  # someone's picked a display mode or resolution this run


func _ready() -> void:
	_ensure_audio_buses()
	load_settings()
	apply_all()


func get_value(section: String, key: String) -> Variant:
	return _values[section][key]


func set_value(section: String, key: String, value: Variant) -> void:
	if _values[section][key] == value:
		return
	_values[section][key] = value
	if key in ["window_mode", "resolution"]:
		_display_changed = true
	if section == "graphics" and key == "preset" and PRESETS.has(int(value)):
		_use_preset(int(value))
	elif section == "graphics" and PRESETS[Preset.HIGH].has(key):
		# touching one of the settings a preset controls makes it custom
		_values["graphics"]["preset"] = Preset.CUSTOM
	apply_all()
	changed.emit()


func effects_level() -> int:
	return clampi(int(_values["graphics"]["effects"]), 0, 5)


func detail_level() -> int:
	return clampi(int(_values["graphics"]["detail"]), 0, 4)


## A first guess for a new player, so a weak laptop doesn't start on a
## slideshow. Anything with its own graphics card gets High.
static func suggested_preset() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			return Preset.HIGH
	if DisplayServer.get_name() == "headless":
		return Preset.HIGH
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return Preset.POTATO  # too old for the proper renderer
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_CPU: return Preset.POTATO
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: return Preset.LOW
	return Preset.HIGH


func _use_preset(preset: int) -> void:
	_values["graphics"]["preset"] = preset
	for k in PRESETS[preset]:
		_values["graphics"][k] = PRESETS[preset][k]


func load_settings() -> void:
	_values = DEFAULTS.duplicate(true)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		_use_preset(suggested_preset())
		return
	for section in DEFAULTS.keys():
		for key in DEFAULTS[section].keys():
			if cfg.has_section_key(section, key):
				var v: Variant = cfg.get_value(section, key)
				# ignore junk of the wrong type rather than crashing on it
				if typeof(v) == typeof(DEFAULTS[section][key]) or (typeof(v) in [TYPE_INT, TYPE_FLOAT] and typeof(DEFAULTS[section][key]) in [TYPE_INT, TYPE_FLOAT]):
					_values[section][key] = v
	if not cfg.has_section_key("graphics", "preset"):
		# from before presets: effects was 0 low / 1 high
		_values["graphics"]["effects"] = 3 if int(cfg.get_value("graphics", "effects", 1)) >= 1 else 0
	elif PRESETS.has(int(_values["graphics"]["preset"])):
		# a preset might have changed, or gained a setting, since this was saved
		_use_preset(int(_values["graphics"]["preset"]))
	if not cfg.has_section_key("graphics", "resolution"):
		# settings from before the display options: start fullscreen like a new install
		_values["graphics"]["window_mode"] = WindowMode.FULLSCREEN


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for section in _values.keys():
		for key in _values[section].keys():
			cfg.set_value(section, key, _values[section][key])
	var err := cfg.save(PATH)
	if err != OK:
		push_warning("Couldn't save settings (error %d)" % err)


func reset_to_defaults() -> void:
	_values = DEFAULTS.duplicate(true)
	_use_preset(suggested_preset())
	apply_all()
	changed.emit()


# --- Applying -----------------------------------------------------------------

func apply_all() -> void:
	_apply_graphics()
	_apply_audio()


func _apply_graphics() -> void:
	var g: Dictionary = _values["graphics"]
	var res := resolution_size()
	var screen := native_size()
	var headless := DisplayServer.get_name() == "headless"
	if not headless:
		if not _keep_window():
			_apply_window(int(g["window_mode"]), res, screen)
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if g["vsync"] else DisplayServer.VSYNC_DISABLED)
	# fullscreen always runs at the screen's own size, so a lower resolution
	# draws the 3D smaller and stretches it up to fill the picture. One of
	# another shape keeps its shape, with black bars round it.
	var fill_scale := 1.0
	var bars := false
	if not headless and fills_screen():
		var pic := picture_size(res, screen)
		bars = pic != screen
		fill_scale = clampf(float(res.y) / float(maxi(pic.y, 1)), 0.25, 1.0)
	var root := get_tree().root
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP if bars else Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = _ui_canvas(res) if bars else UI_CANVAS
	root.content_scale_factor = clampf(float(g["ui_scale"]), 0.6, 2.0)
	Engine.max_fps = int(g["max_fps"])

	var vp := get_viewport()
	var scale_3d := clampf(float(g["render_scale"]) * fill_scale, 0.25, 2.0)
	vp.scaling_3d_scale = scale_3d
	# FSR sharpens the upscale when rendering below native
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale_3d < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	var msaa_levels := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
	vp.msaa_3d = msaa_levels[clampi(int(g["msaa"]), 0, 3)]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if int(g["msaa"]) == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	var fx := effects_level()
	vp.use_debanding = fx >= 3
	vp.mesh_lod_threshold = [4.0, 2.0, 1.0, 1.0, 0.5, 0.1][fx]
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X, Viewport.ANISOTROPY_16X, Viewport.ANISOTROPY_16X][fx]
	RenderingServer.environment_set_ssao_quality(
		[RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH, RenderingServer.ENV_SSAO_QUALITY_ULTRA][mini(fx, 4)],
		fx <= 2, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(
		[RenderingServer.ENV_SSIL_QUALITY_VERY_LOW, RenderingServer.ENV_SSIL_QUALITY_LOW, RenderingServer.ENV_SSIL_QUALITY_MEDIUM, RenderingServer.ENV_SSIL_QUALITY_HIGH, RenderingServer.ENV_SSIL_QUALITY_ULTRA][mini(fx, 4)],
		fx <= 2, 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_set_volumetric_fog_volume_size([64, 64, 64, 128, 128, 256][fx], [64, 64, 64, 128, 128, 192][fx])
	RenderingServer.environment_set_ssr_roughness_quality(RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_HIGH if fx >= 4 else RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_LOW)
	vp.positional_shadow_atlas_size = 8192 if int(g["shadows"]) >= Shadows.MAX else 2048
	match int(g["shadows"]):
		Shadows.OFF:
			RenderingServer.directional_shadow_atlas_set_size(256, true)  # hand the memory back
		Shadows.LOW:
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
		Shadows.HIGH:
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
		Shadows.ULTRA:
			RenderingServer.directional_shadow_atlas_set_size(8192, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
		Shadows.MAX:
			RenderingServer.directional_shadow_atlas_set_size(16384, false)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)


func _apply_window(mode: int, res: Vector2i, screen: Vector2i) -> void:
	match mode:
		WindowMode.WINDOWED:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			# no bigger than fits with the title bar showing and clear of the taskbar
			var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			var frame := DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size()
			var want := res.min(room.size - frame)
			if DisplayServer.window_get_size() != want:
				DisplayServer.window_set_size(want)
				DisplayServer.window_set_position(room.position + (room.size - want - frame) / 2
					+ DisplayServer.window_get_position() - DisplayServer.window_get_position_with_decorations())
		WindowMode.BORDERLESS:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		WindowMode.FULLSCREEN:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)


func fills_screen() -> bool:
	return int(_values["graphics"]["window_mode"]) != WindowMode.WINDOWED and not _keep_window()


## How much of the screen a fullscreen resolution covers, keeping its shape.
## Near enough the same shape counts as the same.
static func picture_size(res: Vector2i, screen: Vector2i) -> Vector2i:
	if res.x <= 0 or res.y <= 0 or screen.x <= 0 or screen.y <= 0:
		return screen
	var shape := float(res.x) / res.y
	var full := float(screen.x) / screen.y
	if absf(shape / full - 1.0) < 0.03:
		return screen
	if shape < full:
		return Vector2i(roundi(screen.y * shape), screen.y)
	return Vector2i(screen.x, roundi(screen.x / shape))


## The menus are laid out on a canvas at least this big, stretched to fit.
const UI_CANVAS := Vector2i(1280, 720)


static func _ui_canvas(res: Vector2i) -> Vector2i:
	var shape := float(res.x) / res.y
	if shape >= float(UI_CANVAS.x) / UI_CANVAS.y:
		return Vector2i(roundi(UI_CANVAS.y * shape), UI_CANVAS.y)
	return Vector2i(UI_CANVAS.x, roundi(UI_CANVAS.x / shape))


## What's really being drawn, for the settings screen.
func picture_note() -> String:
	var screen := native_size()
	var win := DisplayServer.window_get_size()
	var drawn := win
	var bars := false
	if fills_screen():
		drawn = picture_size(resolution_size(), screen)
		bars = drawn != screen
		win = screen
	drawn = Vector2i((Vector2(drawn) * get_viewport().scaling_3d_scale).round())
	var text := "Drawing %d x %d" % [drawn.x, drawn.y]
	if not fills_screen():
		text += " in a %d x %d window" % [win.x, win.y]
	elif drawn != screen:
		text += " on a %d x %d screen" % [screen.x, screen.y]
	if bars:
		text += ", with black bars to keep its shape"
	return text


## Screen shots and test runs keep the window size they were started with,
## until a display setting's changed by hand.
func _keep_window() -> bool:
	if _display_changed:
		return false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") or arg in ["--autotest", "--windowed"]:
			return true
	return false


## Test and screenshot runs play silent; --mute does it for any run.
func test_run_muted() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots") or arg in ["--autotest", "--newstart", "--mute", "--walk", "--strain", "--city", "--boot-test"]:
			return true
	return false


func native_size() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(1280, 720)
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


func resolution_size() -> Vector2i:
	var r := str(_values["graphics"]["resolution"])
	var parts := r.split("x")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		return Vector2i(int(parts[0]), int(parts[1]))
	return native_size()


## "native" first, then every listed size that fits on this screen.
func resolution_choices() -> Array:
	var out: Array = ["native"]
	var screen := native_size()
	for r in RESOLUTIONS:
		var p: PackedStringArray = r.split("x")
		if int(p[0]) <= screen.x and int(p[1]) <= screen.y and Vector2i(int(p[0]), int(p[1])) != screen:
			out.append(r)
	return out


func _apply_audio() -> void:
	var a: Dictionary = _values["audio"]
	_set_bus_volume("Master", 0.0 if test_run_muted() else float(a["master"]))
	_set_bus_volume("Music", float(a["music"]))
	_set_bus_volume("SFX", float(a["sfx"]))
	_set_bus_volume("Voice", float(a["voice"]))


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))


func _ensure_audio_buses() -> void:
	for bus_name in AUDIO_BUSES:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")


# --- Helpers used around the game -----------------------------------------------

func shadows_enabled() -> bool:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return false  # there a sun with shadows comes out far too bright
	return int(_values["graphics"]["shadows"]) != Shadows.OFF


func fov() -> float:
	return float(_values["graphics"]["fov"])


func mouse_sensitivity() -> float:
	return 0.0025 * float(_values["controls"]["mouse_sensitivity"])


func invert_y() -> bool:
	return bool(_values["controls"]["invert_y"])


func show_hints() -> bool:
	return bool(_values["gameplay"]["show_hints"])


func dev_mode() -> bool:
	return bool(_values["gameplay"].get("dev_mode", false))


func is_salty() -> bool:
	return int(_values["gameplay"]["language"]) == Language.SALTY


## Runs sailor chatter through the language setting.
func filter_salty(text: String) -> String:
	var mode := int(_values["gameplay"]["language"])
	if mode == Language.SALTY:
		return text
	var out := text
	for word in SALTY_WORDS.keys():
		var replacement: String = SALTY_WORDS[word] if mode == Language.CLEAN else _bleep(word)
		out = _replace_word(out, word, replacement)
	return out


func _bleep(word: String) -> String:
	var symbols := "#@!%&$*"
	var s := ""
	for i in word.length():
		s += symbols[i % symbols.length()] if word[i] != " " else " "
	return s


func _replace_word(text: String, word: String, replacement: String) -> String:
	var regex := RegEx.new()
	regex.compile("(?i)\\b" + word + "\\b")
	var result := ""
	var last := 0
	for m in regex.search_all(text):
		var found := m.get_string()
		var rep := replacement
		if found.length() > 0 and found[0] == found[0].to_upper() and found[0] != found[0].to_lower():
			rep = replacement[0].to_upper() + replacement.substr(1)
		result += text.substr(last, m.get_start() - last) + rep
		last = m.get_end()
	result += text.substr(last)
	return result
