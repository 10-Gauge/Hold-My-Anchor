extends Node
## Every sound effect in the game. The recordings live in sounds/ as
## <name>_<n>.ogg (see sounds/CREDITS.md); a sound with several takes picks one
## at random each time, never the same one twice running, so footsteps and
## shovelfuls don't machine-gun. One-shots play in 3D at a position or flat for
## UI; loops attach to a node. Music is recorded tracks from music/ (see
## music/CREDITS.md), crossfaded between moods.

## name -> number of takes in sounds/
const SOUNDS := {
	"dig": 8,
	"step_mud": 14,
	"step_deck": 12,
	"land_deck": 2,
	"land_mud": 2,
	"pop": 4,
	"schlorp": 3,
	"splash": 6,
	"splash_small": 5,
	"coin": 3,
	"cash": 2,
	"thud": 5,
	"clunk": 5,
	"chain": 5,
	"groan": 5,
	"lever": 3,
	"ramp_motor": 1,
	"winch": 1,
	"engine": 1,
	"barge_engine": 1,
	"drone": 1,
	"bang": 3,
	"rack": 1,
	"squawk": 5,
	"gull": 6,
	"splat": 3,
	"peck": 3,
	"whale": 3,
	"grunt": 4,
	"heal": 2,
	"bell": 1,
	"horn": 1,
	"whistle": 1,
	"thunder": 3,
	"rain": 1,
	"waves": 1,
	"click": 2,
	"hover": 1,
	"toast": 1,
	"buy": 1,
	"fanfare": 1,
}
## seconds to skip into a take whose thump comes well after it starts
const TAKE_START := {"land_deck_1": 0.28, "land_deck_2": 0.34, "schlorp_1": 0.2}
## decibels to bring takes of one sound nearer each other
const TAKE_DB := {
	"splash_2": -5.0, "splash_3": 4.0, "chain_2": 4.0, "chain_3": -3.0, "chain_4": -3.0, "chain_5": -3.5,
	"coin_2": 3.0, "bang_2": -2.0, "bang_3": 3.0, "splash_small_1": -2.0, "splash_small_2": -2.0,
	"gull_6": -2.0, "splat_2": 3.0, "land_mud_1": -1.0,
}
const LOOPS := ["winch", "engine", "barge_engine", "drone", "rain", "waves"]

var _streams: Dictionary = {}  # name -> Array of AudioStream
var _last_take: Dictionary = {}
const MUSIC := {
	"title": ["res://music/master_of_the_feast.ogg"],
	# out on the barge the music comes from the wheelhouse radio instead
	"game": [],
	"hurry": ["res://music/scheming_weasel_faster.ogg"],
}
const MUSIC_FADE := 2.5
const SILENT_DB := -60.0

var _music_players: Array[AudioStreamPlayer] = []
var _music_active := 0
var _music_mode := "title"
var _music_next: Dictionary = {}  # mode -> next track index
var _music_wanted := false
var _music_db := -6.0
var _music_tweens: Array = [null, null]
var _ui_players: Array[AudioStreamPlayer] = []
var _ui_next := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_load_all()
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_ui_players.append(p)
	for i in 2:
		var mp := AudioStreamPlayer.new()
		mp.bus = "Music"
		mp.volume_db = SILENT_DB
		add_child(mp)
		mp.finished.connect(_on_track_finished.bind(i))
		_music_players.append(mp)


# --- Public API ---------------------------------------------------------------------

## One take of a sound (a random one if it has several).
func stream(sound: String) -> AudioStream:
	var takes: Array = _streams.get(sound, [])
	if takes.is_empty():
		return null
	if takes.size() == 1:
		return takes[0]
	var last := int(_last_take.get(sound, -1))
	var i := _rng.randi_range(0, takes.size() - 1)
	if i == last:
		i = (i + 1 + _rng.randi_range(0, takes.size() - 2)) % takes.size()
	_last_take[sound] = i
	return takes[i]


func has_sound(sound: String) -> bool:
	return _streams.has(sound)


## A one-shot. With a position it plays in 3D; without, it plays flat.
func play(sound: String, pos: Variant = null, volume_db := 0.0, pitch_var := 0.08, bus := "SFX", base_pitch := 1.0) -> void:
	var take: AudioStream = stream(sound)
	if take == null:
		return
	var from := float(take.get_meta("from", 0.0))
	var db := float(take.get_meta("db", 0.0))
	var pitch := base_pitch + _rng.randf_range(-pitch_var, pitch_var)
	if pos is Vector3:
		var root := get_tree().current_scene
		if root == null:
			root = get_tree().root
		var p := AudioStreamPlayer3D.new()
		p.stream = take
		p.bus = bus
		p.volume_db = volume_db + db
		p.pitch_scale = pitch
		p.unit_size = 7.0
		p.max_distance = 70.0
		p.attenuation_filter_cutoff_hz = 9000.0
		root.add_child(p)
		p.global_position = pos
		p.finished.connect(p.queue_free)
		p.play(from)
	else:
		var p := _ui_players[_ui_next]
		_ui_next = (_ui_next + 1) % _ui_players.size()
		p.stream = take
		p.bus = bus
		p.volume_db = volume_db + db
		p.pitch_scale = pitch
		p.play(from)


func play_ui(sound: String, volume_db := -4.0) -> void:
	play(sound, null, volume_db, 0.03)


## A looping sound stuck to a node. Returns the player so the caller can
## change its pitch/volume or stop it.
func attach_loop(sound: String, parent: Node3D, volume_db := 0.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound)
	p.bus = "SFX"
	p.volume_db = volume_db
	p.unit_size = 6.0
	p.max_distance = 60.0
	parent.add_child(p)
	return p


func music(on: bool) -> void:
	_music_wanted = on
	if on and not _music_players[_music_active].playing:
		_crossfade_to(_next_track(_music_mode))
	elif not on:
		for mp in _music_players:
			mp.stop()


## title, game or hurry (the last minute of a low tide).
func music_mode(mode: String) -> void:
	if mode == _music_mode or not MUSIC.has(mode):
		return
	_music_mode = mode
	if not _music_wanted:
		return
	if (MUSIC[mode] as Array).is_empty():
		for i in _music_players.size():
			if _music_players[i].playing:
				_fade(i, SILENT_DB, MUSIC_FADE, true)
	else:
		_crossfade_to(_next_track(mode))


func music_volume(db: float) -> void:
	_music_db = db
	var mp := _music_players[_music_active]
	if mp.playing:
		_fade(_music_active, db, 0.6, false)


func _next_track(mode: String) -> String:
	var list: Array = MUSIC[mode]
	if list.is_empty():
		return ""
	var i := int(_music_next.get(mode, 0))
	_music_next[mode] = (i + 1) % list.size()
	return str(list[i % list.size()])


func _crossfade_to(path: String) -> void:
	if path.is_empty():
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	var old := _music_active
	_music_active = 1 - _music_active
	var mp := _music_players[_music_active]
	mp.stream = stream
	mp.volume_db = SILENT_DB
	mp.play()
	_fade(_music_active, _music_db, MUSIC_FADE, false)
	if _music_players[old].playing:
		_fade(old, SILENT_DB, MUSIC_FADE, true)


func _fade(i: int, db: float, seconds: float, stop_after: bool) -> void:
	if _music_tweens[i] != null:
		(_music_tweens[i] as Tween).kill()
	var t := create_tween()
	t.tween_property(_music_players[i], "volume_db", db, seconds).set_trans(Tween.TRANS_SINE)
	if stop_after:
		t.tween_callback(_music_players[i].stop)
	_music_tweens[i] = t


# --- The barge radio ------------------------------------------------------------------

const RADIO_DIR := "res://music/radio/"
## played when the radio folder is empty
const RADIO_FALLBACK := ["res://music/fiddles_mcginty.ogg", "res://music/celtic_impulse.ogg",
	"res://music/pippin_the_hunchback.ogg", "res://music/achaidh_cheide.ogg"]

var _radio: AudioStreamPlayer3D
var _radio_list: Array[String] = []


## Every song the radio can play, in a fixed order so the whole crew agrees
## on what track N is.
func radio_tracks() -> Array[String]:
	if _radio_list.is_empty():
		if DirAccess.dir_exists_absolute(RADIO_DIR):
			for name in ResourceLoader.list_directory(RADIO_DIR):
				if name.get_extension() in ["ogg", "mp3", "wav"] and not name.get_basename().ends_with("_clean"):
					_radio_list.append(RADIO_DIR + name)
		_radio_list.sort()
		if _radio_list.is_empty():
			for f in RADIO_FALLBACK:
				_radio_list.append(f)
	return _radio_list


## Plays track index on a speaker stuck to parent (the wheelhouse radio), or
## stops it with index < 0. Emits radio_finished when a song ends.
signal radio_finished

func radio_play(index: int, parent: Node3D) -> void:
	if _radio == null or not is_instance_valid(_radio):
		_radio = AudioStreamPlayer3D.new()
		_radio.bus = "Music"
		_radio.unit_size = 9.0
		_radio.max_distance = 55.0
		_radio.attenuation_filter_cutoff_hz = 6500.0
		_radio.finished.connect(func() -> void: radio_finished.emit())
	if parent != null and _radio.get_parent() != parent:
		if _radio.get_parent() != null:
			_radio.get_parent().remove_child(_radio)
		parent.add_child(_radio)
	if index < 0:
		_radio.stop()
		return
	var list := radio_tracks()
	var path := list[index % list.size()]
	# the clean take, if there is one and the host's not running a salty ship
	var clean := path.get_basename() + "_clean." + path.get_extension()
	if int(Settings.get_value("gameplay", "language")) != Settings.Language.SALTY and ResourceLoader.exists(clean):
		path = clean
	var st := load(path) as AudioStream
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = false
	_radio.stream = st
	_radio.volume_db = _music_db + 2.0
	_radio.play()


func radio_song_name(index: int) -> String:
	var list := radio_tracks()
	if list.is_empty() or index < 0:
		return ""
	return list[index % list.size()].get_file().get_basename().replace("_", " ").capitalize()


func _on_track_finished(i: int) -> void:
	if i == _music_active and _music_wanted:
		_crossfade_to(_next_track(_music_mode))


func _load_all() -> void:
	for sound in SOUNDS:
		var takes: Array = []
		for i in int(SOUNDS[sound]):
			var path := "res://sounds/%s_%d.ogg" % [sound, i + 1]
			var s := load(path) as AudioStream
			if s == null:
				push_warning("missing sound " + path)
				continue
			if sound in LOOPS and s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
			var take := "%s_%d" % [sound, i + 1]
			s.set_meta("from", float(TAKE_START.get(take, 0.0)))
			s.set_meta("db", float(TAKE_DB.get(take, 0.0)))
			takes.append(s)
		if not takes.is_empty():
			_streams[sound] = takes
