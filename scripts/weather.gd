extends Node3D
## Low-tide weather. Now and then a shower or a proper thunderstorm rolls in
## partway through the tide. Rain turns the flats to porridge: everyone
## slogs slower on the mud and buried salvage sucks down harder.
##
## The host rolls it and steps it; everyone else follows the snapshot and
## draws the rain, the gloom and the lightning themselves.

const SalvageScript := preload("res://scripts/salvage.gd")

enum { CLEAR, RAIN, STORM }
const WALK_ON_MUD := [1.0, 0.8, 0.66]
const SUCTION := [1.0, 1.35, 1.75]
const FADE_SECONDS := 18.0

var world: Node3D
var kind := CLEAR
var k := 0.0                 # how hard it's coming down, 0..1
var _target := 0.0
var _start_in := -1.0
var _announced := false

var _rain: GPUParticles3D
var _rain_mat: ParticleProcessMaterial
var _rain_snd: AudioStreamPlayer
var _base := {}
## how far the evening's drawn in for the ending, 0..1 (eases towards dusk_want)
var dusk_want := 0.0
var _dusk := 0.0
var _flash := 0.0
var _flash_wait := 8.0
var _thunder_in := -1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_build_rain()
	_rain_snd = AudioStreamPlayer.new()
	_rain_snd.bus = "SFX"
	_rain_snd.stream = Sfx.stream("rain")
	_rain_snd.volume_db = -60.0
	add_child(_rain_snd)


# --- Host ---------------------------------------------------------------------------------

## Host: decide this tide's weather. The first tide is always fair.
## `preset` is a weather already forecast (CLEAR, RAIN, STORM), or -1 to roll.
## `stormy` is storm season: twice the storms.
func roll(tide_number: int, rng: RandomNumberGenerator, preset: int = -1, stormy: bool = false) -> void:
	_target = 0.0
	_announced = false
	_start_in = -1.0
	if preset == CLEAR:
		kind = CLEAR
		return
	if preset == RAIN or preset == STORM:
		kind = preset
	else:
		if tide_number <= 1:
			return
		var r := rng.randf() * (0.5 if stormy else 1.0)
		if r < 0.15:
			kind = STORM
		elif r < 0.45:
			kind = RAIN
		else:
			return
	_start_in = rng.randf_range(25.0, 120.0)


func server_step(delta: float, low_tide: bool) -> void:
	if low_tide and _start_in > 0.0:
		_start_in -= delta
		if _start_in <= 0.0:
			_target = 1.0
	if not low_tide:
		_target = 0.0
		_start_in = -1.0
	k = move_toward(k, _target, delta / FADE_SECONDS)
	if _target > 0.0 and k > 0.15 and not _announced and world != null:
		_announced = true
		if kind == STORM:
			world.call("_toast_all", "THUNDERSTORM! The mud's turned to porridge and the big stuff's stuck fast.")
		else:
			world.call("_toast_all", "Rain's rolling in. The mud's going soft, so mind your boots.")
	if k <= 0.0 and _target <= 0.0:
		kind = CLEAR


## For tests and screenshots: set the weather outright.
func force(new_kind: int, strength: float) -> void:
	kind = new_kind
	k = strength
	_target = strength
	_start_in = -1.0
	_announced = true
	apply_effects()


func state() -> Array:
	return [kind, k]


func apply_state(s: Array) -> void:
	kind = int(s[0])
	k = float(s[1])


# --- Effects ----------------------------------------------------------------------------

## Walking speed multiplier off the deck.
func walk_mult() -> float:
	return lerpf(1.0, WALK_ON_MUD[kind], k)


func suction_mult() -> float:
	return lerpf(1.0, SUCTION[kind], k)


func apply_effects() -> void:
	SalvageScript.weather_suction = suction_mult()


# --- Presentation (all peers) -------------------------------------------------------------

func _process(delta: float) -> void:
	apply_effects()
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_rain.global_position = cam.global_position + Vector3(0, 9.0, 0)
	var storm := kind == STORM
	_rain.emitting = k > 0.02
	_rain.amount_ratio = clampf(k * (1.0 if storm else 0.55), 0.0, 1.0)
	_rain_mat.direction = Vector3(0.3 if storm else 0.08, -1.0, 0.1)
	var vol := k * (1.0 if storm else 0.6)
	_rain_snd.volume_db = linear_to_db(maxf(vol, 0.0001)) - 4.0
	if vol > 0.01 and not _rain_snd.playing:
		_rain_snd.play()
	elif vol <= 0.01 and _rain_snd.playing:
		_rain_snd.stop()
	# lightning, then thunder a moment later
	_flash = maxf(0.0, _flash - delta * 4.0)
	if storm and k > 0.6:
		_flash_wait -= delta
		if _flash_wait <= 0.0:
			_flash_wait = _rng.randf_range(7.0, 16.0)
			_flash = 1.0
			_thunder_in = _rng.randf_range(0.5, 2.4)
	if _thunder_in > 0.0:
		_thunder_in -= delta
		if _thunder_in <= 0.0:
			Sfx.play("thunder", null, -2.0, 0.15)
	_dusk = move_toward(_dusk, dusk_want, delta / 5.0)
	_apply_look()


func _apply_look() -> void:
	if world == null:
		return
	var scenery = world.get("scenery")
	if scenery == null:
		return
	var env: Environment = scenery.environment
	var sun: DirectionalLight3D = scenery.sun
	if env == null or sun == null:
		return
	if _base.is_empty():
		var sky_mat: ProceduralSkyMaterial = null
		if env.sky != null:
			sky_mat = env.sky.sky_material as ProceduralSkyMaterial
		_base = {
			"fog": env.fog_density, "fog_col": env.fog_light_color, "sat": env.adjustment_saturation,
			"bright": env.adjustment_brightness, "amb": env.ambient_light_energy, "sun": sun.light_energy,
			"sun_col": sun.light_color, "amb_col": env.ambient_light_color,
			"ground": sky_mat.ground_horizon_color if sky_mat != null else Color.WHITE,
			"top": sky_mat.sky_top_color if sky_mat != null else Color.BLUE,
			"hor": sky_mat.sky_horizon_color if sky_mat != null else Color.WHITE,
		}
	var storm := kind == STORM
	var g := k * (1.0 if storm else 0.7)
	# a flicker: two quick pulses
	var flash := _flash * (0.6 + 0.4 * sin(_flash * 40.0))
	env.fog_density = lerpf(_base["fog"], 0.016 if storm else 0.009, g)
	env.fog_light_color = (_base["fog_col"] as Color).lerp(Color(0.55, 0.58, 0.62), g)
	env.adjustment_saturation = lerpf(_base["sat"], 0.85, g)
	env.adjustment_brightness = lerpf(_base["bright"], 0.74, g) + flash * 0.9
	env.ambient_light_energy = lerpf(_base["amb"], 0.75, g)
	sun.light_energy = lerpf(_base["sun"], 0.3, g) + flash * 2.5
	var sky_mat2: ProceduralSkyMaterial = null
	if env.sky != null:
		sky_mat2 = env.sky.sky_material as ProceduralSkyMaterial
	if sky_mat2 != null:
		sky_mat2.sky_top_color = (_base["top"] as Color).lerp(Color(0.3, 0.33, 0.38), g)
		sky_mat2.sky_horizon_color = (_base["hor"] as Color).lerp(Color(0.52, 0.55, 0.58), g)
		sky_mat2.ground_horizon_color = _base["ground"]
	sun.light_color = _base["sun_col"]
	env.ambient_light_color = _base["amb_col"]
	if _dusk > 0.0:
		_draw_in_evening(env, sun, sky_mat2)
	if scenery.has_method("set_mud_param"):
		scenery.set_mud_param("wetness", lerpf(0.6, 1.4, k))


## Last light: deep blue overhead, the sun's glow along the sea, windows and
## fireworks standing out against it.
func _draw_in_evening(env: Environment, sun: DirectionalLight3D, sky: ProceduralSkyMaterial) -> void:
	var d := smoothstep(0.0, 1.0, _dusk)
	sun.light_color = sun.light_color.lerp(Color(1.0, 0.68, 0.48), d)
	sun.light_energy = lerpf(sun.light_energy, 0.45, d)
	env.ambient_light_color = env.ambient_light_color.lerp(Color(0.5, 0.52, 0.68), d)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, 0.85, d)
	env.fog_light_color = env.fog_light_color.lerp(Color(0.42, 0.37, 0.46), d)
	if sky != null:
		sky.sky_top_color = sky.sky_top_color.lerp(Color(0.03, 0.07, 0.2), d)
		sky.sky_horizon_color = sky.sky_horizon_color.lerp(Color(0.72, 0.46, 0.38), d)
		sky.ground_horizon_color = sky.ground_horizon_color.lerp(Color(0.3, 0.26, 0.32), d)


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.top_level = true
	_rain.amount = 4000
	_rain.lifetime = 1.1
	_rain.emitting = false
	_rain.visibility_aabb = AABB(Vector3(-20, -14, -20), Vector3(40, 18, 40))
	_rain_mat = ParticleProcessMaterial.new()
	_rain_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_rain_mat.emission_box_extents = Vector3(16, 1, 16)
	_rain_mat.direction = Vector3(0.08, -1, 0.1)
	_rain_mat.spread = 2.0
	_rain_mat.initial_velocity_min = 16.0
	_rain_mat.initial_velocity_max = 20.0
	_rain_mat.gravity = Vector3.ZERO
	_rain.process_material = _rain_mat
	var streak := QuadMesh.new()
	streak.size = Vector2(0.018, 0.55)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.82, 0.88, 0.95, 0.35)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	streak.material = mat
	_rain.draw_pass_1 = streak
	add_child(_rain)
