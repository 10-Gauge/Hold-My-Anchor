extends Node
## Player settings: graphics, audio, controls and gameplay. Stored per
## machine in user://settings.cfg and applied as soon as they change.

signal changed

const PATH := "user://settings.cfg"

enum WindowMode { WINDOWED, BORDERLESS, FULLSCREEN }
enum Shadows { OFF, LOW, HIGH }
enum Language { SALTY, BLEEPED, CLEAN }

const DEFAULTS := {
	"graphics": {
		"window_mode": WindowMode.WINDOWED,
		"vsync": true,
		"max_fps": 0,          # 0 = unlimited
		"render_scale": 1.0,
		"msaa": 2,             # 0 off, 1 2x, 2 4x, 3 8x
		"shadows": Shadows.HIGH,
		"effects": 1,          # 0 low (no AO / volumetric fog), 1 high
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
		"look": {},            # what you last wore from the sea chest
	},
}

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
}

var _values: Dictionary = {}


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
	apply_all()
	changed.emit()


func load_settings() -> void:
	_values = DEFAULTS.duplicate(true)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for section in DEFAULTS.keys():
		for key in DEFAULTS[section].keys():
			if cfg.has_section_key(section, key):
				var v: Variant = cfg.get_value(section, key)
				# ignore junk of the wrong type rather than crashing on it
				if typeof(v) == typeof(DEFAULTS[section][key]) or (typeof(v) in [TYPE_INT, TYPE_FLOAT] and typeof(DEFAULTS[section][key]) in [TYPE_INT, TYPE_FLOAT]):
					_values[section][key] = v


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
	apply_all()
	changed.emit()


# --- Applying -----------------------------------------------------------------

func apply_all() -> void:
	_apply_graphics()
	_apply_audio()


func _apply_graphics() -> void:
	var g: Dictionary = _values["graphics"]
	if DisplayServer.get_name() != "headless":
		match int(g["window_mode"]):
			WindowMode.WINDOWED:
				if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			WindowMode.BORDERLESS:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			WindowMode.FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if g["vsync"] else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(g["max_fps"])

	var vp := get_viewport()
	vp.scaling_3d_scale = clampf(float(g["render_scale"]), 0.5, 1.0)
	var msaa_levels := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
	vp.msaa_3d = msaa_levels[clampi(int(g["msaa"]), 0, 3)]

	match int(g["shadows"]):
		Shadows.LOW:
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		Shadows.HIGH:
			RenderingServer.directional_shadow_atlas_set_size(4096, true)


func _apply_audio() -> void:
	var a: Dictionary = _values["audio"]
	_set_bus_volume("Master", float(a["master"]))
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
	return int(_values["graphics"]["shadows"]) != Shadows.OFF


func fov() -> float:
	return float(_values["graphics"]["fov"])


func mouse_sensitivity() -> float:
	return 0.0025 * float(_values["controls"]["mouse_sensitivity"])


func invert_y() -> bool:
	return bool(_values["controls"]["invert_y"])


func show_hints() -> bool:
	return bool(_values["gameplay"]["show_hints"])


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
