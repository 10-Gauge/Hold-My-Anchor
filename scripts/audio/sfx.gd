extends Node
## Every sound effect in the game, synthesised at startup. One-shots play in
## 3D at a position or flat for UI; loops attach to a node. Music is recorded
## tracks from music/ (see music/CREDITS.md), crossfaded between moods.

const RATE := 22050
const TAU_F := TAU

var _streams: Dictionary = {}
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
	_rng.seed = 4242
	_build_all()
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

func stream(sound: String) -> AudioStream:
	return _streams.get(sound)


func has_sound(sound: String) -> bool:
	return _streams.has(sound)


## A one-shot. With a position it plays in 3D; without, it plays flat.
func play(sound: String, pos: Variant = null, volume_db := 0.0, pitch_var := 0.08, bus := "SFX", base_pitch := 1.0) -> void:
	var stream: AudioStream = _streams.get(sound)
	if stream == null:
		return
	var pitch := base_pitch + _rng.randf_range(-pitch_var, pitch_var)
	if pos is Vector3:
		var root := get_tree().current_scene
		if root == null:
			root = get_tree().root
		var p := AudioStreamPlayer3D.new()
		p.stream = stream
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
		p.stream = stream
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
	p.stream = _streams.get(sound)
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


# --- Building blocks ----------------------------------------------------------------

func _to_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


func _noise() -> float:
	return _rng.randf() * 2.0 - 1.0


## In-place one-pole lowpass.
func _lowpass(b: PackedFloat32Array, cutoff: float) -> void:
	var a := 1.0 - exp(-TAU_F * cutoff / RATE)
	var y := 0.0
	for i in b.size():
		y += a * (b[i] - y)
		b[i] = y


## In-place resonant bandpass (biquad).
func _bandpass(b: PackedFloat32Array, freq: float, q: float) -> void:
	var w0 := TAU_F * freq / RATE
	var alpha := sin(w0) / (2.0 * q)
	var a0 := 1.0 + alpha
	var b0 := alpha / a0
	var b2 := -alpha / a0
	var a1 := -2.0 * cos(w0) / a0
	var a2 := (1.0 - alpha) / a0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in b.size():
		var x := b[i]
		var y := b0 * x + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		b[i] = y


func _normalize(b: PackedFloat32Array, peak := 0.85) -> void:
	var m := 0.0001
	for v in b:
		m = maxf(m, absf(v))
	var k := peak / m
	for i in b.size():
		b[i] *= k


func _mix(dst: PackedFloat32Array, src: PackedFloat32Array, gain := 1.0, offset := 0) -> void:
	for i in src.size():
		var j := i + offset
		if j >= 0 and j < dst.size():
			dst[j] += src[i] * gain


## Sum of decaying sine partials: [[freq, amp, decay], ...]
func _partials(seconds: float, parts: Array) -> PackedFloat32Array:
	var b := _buf(seconds)
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		for p in parts:
			v += sin(TAU_F * p[0] * t) * p[1] * exp(-t * p[2])
		b[i] = v
	return b


## A sine whose pitch slides from f0 to f1, with an exponential decay.
func _sweep(seconds: float, f0: float, f1: float, decay: float, attack := 0.004) -> PackedFloat32Array:
	var b := _buf(seconds)
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var k := t / seconds
		phase += TAU_F * lerpf(f0, f1, k) / RATE
		b[i] = sin(phase) * exp(-t * decay) * minf(1.0, t / attack)
	return b


func _noise_burst(seconds: float, decay: float, cutoff: float, attack := 0.002) -> PackedFloat32Array:
	var b := _buf(seconds)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = _noise() * exp(-t * decay) * minf(1.0, t / attack)
	_lowpass(b, cutoff)
	return b


# --- The sounds ----------------------------------------------------------------------

func _build_all() -> void:
	# shovel in wet mud: a squelchy thump
	var dig := _noise_burst(0.32, 16.0, 900.0)
	_bandpass(dig, 420.0, 1.4)
	_mix(dig, _sweep(0.25, 110.0, 55.0, 22.0), 0.9)
	_normalize(dig)
	_streams["dig"] = _to_wav(dig)

	# picking something small up
	var pop := _sweep(0.12, 480.0, 1250.0, 20.0)
	_normalize(pop, 0.6)
	_streams["pop"] = _to_wav(pop)

	# coin: two quick bright blips
	var coin := _buf(0.38)
	var c1 := _partials(0.07, [[1318.5, 1.0, 30.0], [2637.0, 0.3, 40.0]])
	var c2 := _partials(0.32, [[1760.0, 1.0, 9.0], [3520.0, 0.25, 14.0]])
	_mix(coin, c1)
	_mix(coin, c2, 1.0, int(0.06 * RATE))
	_normalize(coin, 0.55)
	_streams["coin"] = _to_wav(coin)

	# ka-ching: drawer clack, then bells
	var cash := _buf(0.9)
	_mix(cash, _noise_burst(0.05, 70.0, 5000.0), 0.8)
	_mix(cash, _partials(0.8, [[2093.0, 0.7, 5.0], [3136.0, 0.5, 6.0], [4186.0, 0.35, 8.0], [5274.0, 0.2, 9.0]]), 1.0, int(0.07 * RATE))
	_normalize(cash, 0.7)
	_streams["cash"] = _to_wav(cash)

	# the tide bell
	var bell := _partials(2.8, [[523.0, 1.0, 1.1], [1046.0, 0.5, 1.6], [1443.0, 0.45, 2.0], [2128.0, 0.25, 3.0], [2825.0, 0.15, 4.0]])
	_mix(bell, _noise_burst(0.03, 120.0, 6000.0), 0.4)
	_normalize(bell, 0.8)
	_streams["bell"] = _to_wav(bell)

	# metal clunk (unclipping, drops on deck)
	var clunk := _partials(0.5, [[118.0, 1.0, 9.0], [342.0, 0.6, 14.0], [561.0, 0.45, 18.0], [913.0, 0.3, 25.0], [1480.0, 0.2, 35.0]])
	_mix(clunk, _noise_burst(0.04, 90.0, 3000.0), 0.6)
	_normalize(clunk, 0.8)
	_streams["clunk"] = _to_wav(clunk)

	# hollow wooden thud (stashing into the crate)
	var thud := _sweep(0.28, 150.0, 70.0, 18.0)
	_mix(thud, _noise_burst(0.12, 35.0, 1200.0), 0.5)
	_normalize(thud, 0.8)
	_streams["thud"] = _to_wav(thud)

	# chain sling rattling over a shackle
	var chain := _buf(0.6)
	for k in 6:
		var pitch := 2200.0 + _rng.randf_range(-300.0, 500.0)
		var link := _partials(0.12, [[pitch, 1.0, 55.0], [pitch * 1.48, 0.5, 70.0], [pitch * 0.53, 0.4, 40.0]])
		_mix(chain, link, 1.0 - k * 0.12, int((k * 0.075 + _rng.randf() * 0.02) * RATE))
	_mix(chain, _noise_burst(0.05, 80.0, 5000.0), 0.4)
	_normalize(chain, 0.7)
	_streams["chain"] = _to_wav(chain)

	# shotgun: a sharp crack, a fat low boom and a rattly tail
	var bang := _buf(1.2)
	_mix(bang, _noise_burst(0.06, 60.0, 9000.0, 0.0005), 1.0)
	var boom := _noise_burst(1.1, 4.5, 700.0, 0.001)
	_mix(bang, boom, 1.6)
	_mix(bang, _sweep(0.5, 95.0, 38.0, 7.0, 0.001), 1.2)
	_normalize(bang, 0.95)
	_streams["bang"] = _to_wav(bang)

	# angry gull: a harsh, nasal squawk that bends down
	var squawk := _buf(0.55)
	var sph := 0.0
	for i in squawk.size():
		var t := float(i) / RATE
		var f := lerpf(1350.0, 720.0, t / 0.55) + sin(t * 60.0) * 90.0
		sph += f / RATE
		var saw := fmod(sph, 1.0) * 2.0 - 1.0
		squawk[i] = saw * minf(1.0, t / 0.01) * exp(-t * 4.0)
	_bandpass(squawk, 1500.0, 1.8)
	_normalize(squawk, 0.6)
	_streams["squawk"] = _to_wav(squawk)

	# something warm landing on your hat: splat
	var splat := _noise_burst(0.25, 22.0, 1400.0, 0.001)
	_bandpass(splat, 600.0, 1.2)
	_mix(splat, _sweep(0.12, 260.0, 120.0, 30.0), 0.8)
	_normalize(splat, 0.75)
	_streams["splat"] = _to_wav(splat)

	# a beak on a skull: tok!
	var peck := _partials(0.16, [[1900.0, 1.0, 45.0], [3100.0, 0.5, 60.0], [700.0, 0.6, 35.0]])
	_mix(peck, _noise_burst(0.03, 120.0, 6000.0), 0.6)
	_normalize(peck, 0.8)
	_streams["peck"] = _to_wav(peck)

	# patched up: a quick rising chime
	var heal := _buf(0.7)
	var chime := [659.25, 830.6, 987.8, 1318.5]
	for k in chime.size():
		_mix(heal, _partials(0.45, [[chime[k], 1.0, 7.0], [chime[k] * 2.0, 0.3, 10.0]]), 0.6, int(k * 0.07 * RATE))
	_normalize(heal, 0.6)
	_streams["heal"] = _to_wav(heal)

	# big wet splash
	var splash := _buf(1.1)
	for i in splash.size():
		var t := float(i) / RATE
		splash[i] = _noise() * minf(1.0, t / 0.015) * exp(-t * 3.2) * (0.6 + 0.4 * sin(t * 40.0))
	_lowpass(splash, 2600.0)
	_mix(splash, _sweep(0.4, 90.0, 40.0, 9.0), 0.7)
	_normalize(splash, 0.85)
	_streams["splash"] = _to_wav(splash)

	# the mud letting go: SHLORRRP
	var schlorp := _buf(0.8)
	var ph := 0.0
	for i in schlorp.size():
		var t := float(i) / RATE
		var f := lerpf(420.0, 70.0, pow(t / 0.8, 0.6)) * (1.0 + 0.15 * sin(t * 90.0))
		ph += TAU_F * f / RATE
		schlorp[i] = (sin(ph) * 0.7 + _noise() * 0.35) * minf(1.0, t / 0.02) * exp(-t * 3.5)
	_lowpass(schlorp, 1600.0)
	_normalize(schlorp, 0.85)
	_streams["schlorp"] = _to_wav(schlorp)

	# ship's horn for the tide going out
	var horn := _buf(1.8)
	for i in horn.size():
		var t := float(i) / RATE
		var vib := 1.0 + 0.004 * sin(t * TAU_F * 5.0)
		var env := minf(1.0, t / 0.12) * clampf((1.8 - t) / 0.4, 0.0, 1.0)
		var v := 0.0
		for h in [[98.0, 1.0], [147.0, 0.7], [196.0, 0.4]]:
			v += (fmod(t * h[0] * vib, 1.0) * 2.0 - 1.0) * h[1]
		horn[i] = v * env
	_lowpass(horn, 900.0)
	_normalize(horn, 0.8)
	_streams["horn"] = _to_wav(horn)

	# bosun's whistle: the sea's coming back
	var whistle := _buf(1.1)
	ph = 0.0
	for i in whistle.size():
		var t := float(i) / RATE
		var f := 1900.0 + 350.0 * signf(sin(t * TAU_F * 9.0)) * smoothstep(0.25, 0.35, t)
		ph += TAU_F * f / RATE
		whistle[i] = (sin(ph) + _noise() * 0.06) * minf(1.0, t / 0.03) * clampf((1.1 - t) / 0.2, 0.0, 1.0)
	_normalize(whistle, 0.45)
	_streams["whistle"] = _to_wav(whistle)

	# UI
	var click := _partials(0.05, [[1800.0, 1.0, 90.0], [3200.0, 0.4, 120.0]])
	_normalize(click, 0.5)
	_streams["click"] = _to_wav(click)
	var hover := _partials(0.08, [[660.0, 1.0, 45.0], [1320.0, 0.25, 60.0]])
	_normalize(hover, 0.3)
	_streams["hover"] = _to_wav(hover)
	var blip := _partials(0.18, [[988.0, 1.0, 22.0], [1480.0, 0.5, 26.0]])
	_normalize(blip, 0.35)
	_streams["toast"] = _to_wav(blip)

	# shop purchase: a cheerful arpeggio
	var buy := _buf(0.7)
	var notes := [523.25, 659.25, 783.99, 1046.5]
	for n in notes.size():
		_mix(buy, _partials(0.4, [[notes[n], 1.0, 8.0], [notes[n] * 2.0, 0.3, 12.0]]), 0.8, int(n * 0.075 * RATE))
	_normalize(buy, 0.6)
	_streams["buy"] = _to_wav(buy)

	var deny := _buf(0.35)
	_mix(deny, _partials(0.15, [[180.0, 1.0, 12.0], [270.0, 0.6, 12.0]]))
	_mix(deny, _partials(0.18, [[150.0, 1.0, 12.0], [225.0, 0.6, 12.0]]), 1.0, int(0.14 * RATE))
	_normalize(deny, 0.45)
	_streams["deny"] = _to_wav(deny)

	# end-of-tide fanfare
	var fanfare := _buf(1.6)
	var fan := [[392.0, 0.0], [523.25, 0.12], [659.25, 0.24], [783.99, 0.36]]
	for f in fan:
		_mix(fanfare, _accordion_note(f[0], 1.6 - f[1], 0.9), 0.4, int(f[1] * RATE))
	_normalize(fanfare, 0.6)
	_streams["fanfare"] = _to_wav(fanfare)

	# a sailor's grunt: "HUP"
	var grunt := _buf(0.24)
	ph = 0.0
	for i in grunt.size():
		var t := float(i) / RATE
		ph += TAU_F * lerpf(150.0, 105.0, t / 0.24) / RATE
		grunt[i] = (fmod(ph / TAU_F, 1.0) * 2.0 - 1.0) * minf(1.0, t / 0.01) * exp(-t * 9.0)
	var g2 := grunt.duplicate()
	_bandpass(grunt, 650.0, 4.0)
	_bandpass(g2, 1150.0, 5.0)
	_mix(grunt, g2, 0.7)
	_normalize(grunt, 0.7)
	_streams["grunt"] = _to_wav(grunt)

	# winch strain / stall groan
	var groan := _buf(0.9)
	ph = 0.0
	for i in groan.size():
		var t := float(i) / RATE
		ph += TAU_F * (62.0 + t * 30.0 + _rng.randf_range(-3.0, 3.0)) / RATE
		groan[i] = (fmod(ph / TAU_F, 1.0) * 2.0 - 1.0) * minf(1.0, t / 0.05) * clampf((0.9 - t) / 0.3, 0.0, 1.0)
	_bandpass(groan, 500.0, 1.5)
	_normalize(groan, 0.7)
	_streams["groan"] = _to_wav(groan)

	# ramp gear: an electric winch motor spinning up, hydraulic hiss, the
	# chain ratcheting through the gearbox, then a heavy clank as it stops
	var ramp := _buf(2.3)
	var mph := 0.0
	for i in ramp.size():
		var t := float(i) / RATE
		var run := minf(1.0, t / 0.25) * clampf((1.95 - t) / 0.15, 0.0, 1.0)
		mph += TAU_F * (48.0 + 14.0 * minf(1.0, t / 0.4)) / RATE
		var saw := fmod(mph / TAU_F, 1.0) * 2.0 - 1.0
		ramp[i] = (saw * 0.6 + sin(mph * 3.0) * 0.25 + sin(mph * 7.0) * 0.1) * run
	_lowpass(ramp, 900.0)
	var hiss := _buf(2.3)
	for i in hiss.size():
		var t := float(i) / RATE
		hiss[i] = _noise() * minf(1.0, t / 0.3) * clampf((1.95 - t) / 0.2, 0.0, 1.0)
	_bandpass(hiss, 2600.0, 0.8)
	_mix(ramp, hiss, 0.25)
	var tick_t := 0.12
	while tick_t < 1.85:
		var tick := _partials(0.05, [[1650.0 + _rng.randf_range(-120.0, 120.0), 1.0, 90.0], [2900.0, 0.4, 120.0]])
		_mix(ramp, tick, 0.22, int(tick_t * RATE))
		tick_t += 0.085
	var stop := _partials(0.4, [[92.0, 1.0, 10.0], [231.0, 0.7, 14.0], [610.0, 0.4, 22.0], [1270.0, 0.25, 30.0]])
	_mix(stop, _noise_burst(0.06, 70.0, 2500.0), 0.7)
	_mix(ramp, stop, 1.3, int(1.9 * RATE))
	_normalize(ramp, 0.8)
	_streams["ramp_motor"] = _to_wav(ramp)

	# a big lever: the latch pin clicks out, the handle swings, and it seats
	# with a solid metal clack
	var lever := _buf(0.55)
	_mix(lever, _partials(0.06, [[2400.0, 1.0, 80.0], [3700.0, 0.5, 110.0]]), 0.6)
	var swing := _noise_burst(0.2, 12.0, 1400.0, 0.03)
	_bandpass(swing, 700.0, 1.2)
	_mix(lever, swing, 0.35, int(0.05 * RATE))
	var seat := _partials(0.3, [[176.0, 1.0, 16.0], [455.0, 0.7, 22.0], [1180.0, 0.45, 35.0], [2210.0, 0.3, 50.0]])
	_mix(seat, _noise_burst(0.03, 90.0, 4000.0), 0.6)
	_mix(lever, seat, 1.0, int(0.22 * RATE))
	_normalize(lever, 0.75)
	_streams["lever"] = _to_wav(lever)

	# gull
	var gull := _buf(0.7)
	for rep in 2:
		var chirp := _buf(0.28)
		ph = 0.0
		for i in chirp.size():
			var t := float(i) / RATE
			var f := lerpf(1650.0, 950.0, t / 0.28) * (1.0 + 0.04 * sin(t * TAU_F * 38.0))
			ph += TAU_F * f / RATE
			chirp[i] = (sin(ph) + 0.3 * sin(ph * 2.0)) * minf(1.0, t / 0.02) * clampf((0.28 - t) / 0.08, 0.0, 1.0)
		_mix(gull, chirp, 1.0, int(rep * 0.32 * RATE))
	_normalize(gull, 0.5)
	_streams["gull"] = _to_wav(gull)

	# whale song: a low, wobbly moan that bends up at the end
	var whale := _buf(2.4)
	ph = 0.0
	for i in whale.size():
		var t := float(i) / RATE
		var f := 150.0 - 40.0 * sin(t / 2.4 * PI) + 60.0 * smoothstep(1.6, 2.3, t)
		f *= 1.0 + 0.012 * sin(t * TAU_F * 4.5)
		ph += TAU_F * f / RATE
		whale[i] = (sin(ph) + 0.45 * sin(ph * 2.0) + 0.2 * sin(ph * 3.0)) * minf(1.0, t / 0.3) * clampf((2.4 - t) / 0.5, 0.0, 1.0)
	_bandpass(whale, 420.0, 0.9)
	_normalize(whale, 0.75)
	_streams["whale"] = _to_wav(whale)

	# loops: winch motor, drone buzz, ambient waves
	var winch := _buf(1.0)
	ph = 0.0
	for i in winch.size():
		var t := float(i) / RATE
		ph += TAU_F * 110.0 / RATE
		winch[i] = (fmod(ph / TAU_F, 1.0) - 0.5) * 0.7 + sin(ph * 2.0) * 0.3 + _noise() * 0.15
		winch[i] *= 0.85 + 0.15 * sin(t * TAU_F * 8.0)
	_lowpass(winch, 1400.0)
	_normalize(winch, 0.5)
	_streams["winch"] = _to_wav(winch, true)

	var drone := _buf(1.0)
	ph = 0.0
	for i in drone.size():
		var t := float(i) / RATE
		ph += TAU_F * 190.0 / RATE
		drone[i] = ((fmod(ph / TAU_F, 1.0) - 0.5) + 0.5 * sin(ph * 2.0)) * (0.75 + 0.25 * sin(t * TAU_F * 30.0))
	_lowpass(drone, 2200.0)
	_normalize(drone, 0.45)
	_streams["drone"] = _to_wav(drone, true)

	var waves := _buf(8.0)
	for i in waves.size():
		var t := float(i) / RATE
		var swell := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(t * TAU_F / 4.0), 2.0)
		waves[i] = _noise() * swell
	_lowpass(waves, 700.0)
	# crossfade the tail into the head so the loop is seamless
	var fade := int(0.5 * RATE)
	for i in fade:
		var k := float(i) / fade
		waves[i] = waves[i] * k + waves[waves.size() - fade + i] * (1.0 - k)
	waves.resize(waves.size() - fade)
	_normalize(waves, 0.5)
	_streams["waves"] = _to_wav(waves, true)

	# rain on the flats: hiss plus a patter of drops, loops
	var rain := _buf(3.0)
	for i in rain.size():
		rain[i] = _noise() * 0.35
	_bandpass(rain, 3200.0, 0.5)
	for d in 420:
		var at := _rng.randi_range(0, rain.size() - 400)
		var amp := _rng.randf_range(0.15, 0.6)
		for j in 300:
			rain[at + j] += _noise() * amp * exp(-float(j) / 40.0)
	_lowpass(rain, 6000.0)
	_normalize(rain, 0.6)
	_streams["rain"] = _to_wav(rain, true)

	# thunder: a crack, then a long rolling rumble
	var thunder := _buf(4.5)
	var rum := 0.0
	for i in thunder.size():
		var t := float(i) / RATE
		rum = rum * 0.995 + _noise() * 0.06
		var roll := 0.6 + 0.4 * sin(t * 2.3) * sin(t * 5.1)
		thunder[i] = rum * minf(1.0, t / 0.08) * exp(-t * 0.9) * roll * 6.0
	_lowpass(thunder, 260.0)
	_mix(thunder, _noise_burst(0.35, 9.0, 2400.0), 0.5)
	_normalize(thunder, 0.95)
	_streams["thunder"] = _to_wav(thunder)


# --- Music -----------------------------------------------------------------------------

## A squeezebox-ish note: two detuned saws and a sub, with bellows wobble.
func _accordion_note(freq: float, seconds: float, gain: float) -> PackedFloat32Array:
	var b := _buf(seconds)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		p1 += freq * 1.003 / RATE
		p2 += freq * 0.997 / RATE
		p3 += freq * 0.5 / RATE
		var v := (fmod(p1, 1.0) - 0.5) + (fmod(p2, 1.0) - 0.5) + (absf(fmod(p3, 1.0) - 0.5) - 0.25) * 0.8
		var env := minf(1.0, t / 0.015) * clampf((seconds - t) / 0.05, 0.0, 1.0)
		b[i] = v * env * gain * (0.9 + 0.1 * sin(t * TAU_F * 5.0))
	_lowpass(b, 2400.0)
	return b


func _tuba_note(freq: float, seconds: float, gain: float) -> PackedFloat32Array:
	var b := _buf(seconds)
	var p := 0.0
	for i in b.size():
		var t := float(i) / RATE
		p += freq / RATE
		var tri := absf(fmod(p, 1.0) - 0.5) * 4.0 - 1.0
		b[i] = (tri * 0.6 + sin(p * TAU_F) * 0.6) * minf(1.0, t / 0.01) * exp(-t * 4.0) * gain
	return b


static func _midi(n: int) -> float:
	return 440.0 * pow(2.0, (n - 69) / 12.0)



