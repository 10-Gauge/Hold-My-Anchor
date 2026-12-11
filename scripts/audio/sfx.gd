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
const LOOPS := ["winch", "engine", "barge_engine", "drone", "rain", "waves"]

var _streams: Dictionary = {}  # name -> Array of AudioStream
var _last_take: Dictionary = {}
const MUSIC := {
	"title": ["res://music/master_of_the_feast.ogg"],
	"game": ["res://music/fiddles_mcginty.ogg", "res://music/celtic_impulse.ogg",
		"res://music/pippin_the_hunchback.ogg", "res://music/achaidh_cheide.ogg"],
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
	var pitch := base_pitch + _rng.randf_range(-pitch_var, pitch_var)
	if pos is Vector3:
		var root := get_tree().current_scene
		if root == null:
			root = get_tree().root
		var p := AudioStreamPlayer3D.new()
		p.stream = take
		p.bus = bus
		p.volume_db = volume_db
		p.pitch_scale = pitch
		p.unit_size = 7.0
		p.max_distance = 70.0
		p.attenuation_filter_cutoff_hz = 9000.0
		root.add_child(p)
		p.global_position = pos
		p.finished.connect(p.queue_free)
		p.play()
	else:
		var p := _ui_players[_ui_next]
		_ui_next = (_ui_next + 1) % _ui_players.size()
		p.stream = take
		p.bus = bus
		p.volume_db = volume_db
		p.pitch_scale = pitch
		p.play()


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
	if _music_wanted:
		_crossfade_to(_next_track(mode))


func music_volume(db: float) -> void:
	_music_db = db
	var mp := _music_players[_music_active]
	if mp.playing:
		_fade(_music_active, db, 0.6, false)


func _next_track(mode: String) -> String:
	var list: Array = MUSIC[mode]
	var i := int(_music_next.get(mode, 0))
	_music_next[mode] = (i + 1) % list.size()
	return str(list[i % list.size()])


func _crossfade_to(path: String) -> void:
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
			takes.append(s)
		if not takes.is_empty():
			_streams[sound] = takes
