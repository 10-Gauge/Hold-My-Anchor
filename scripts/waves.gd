class_name Waves
## The swell: a handful of long sine waves crossing the sea, the same on every
## machine for the same clock. Everything that floats asks here how high the
## water is, and the water shader draws the very same sum (see `apply`), so
## what the hull feels is what the crew sees.
##
## Positions are sea coordinates (metres on the chart, see Sites.sea_pos), not
## scene coordinates: the barge stays put in the scene and the sea slides
## past, so use `to_sea` to get from a spot near the barge to the chart.

const GRAVITY := 9.81
## Each swell: heading it travels on (radians, 0 = toward +z), wavelength in
## metres, its share of the sea's amplitude, and a phase to stop them all
## peaking together. Exactly four: the shader takes them as four vec4s.
const SWELLS := [
	[0.35, 52.0, 0.5, 0.0],
	[-0.6, 33.0, 0.28, 1.7],
	[1.25, 21.0, 0.14, 3.9],
	[-1.9, 14.0, 0.08, 5.2],
]
## Amplitude of the whole sea (metres, crest above still water at the very
## most) by weather: fair, rain, storm.
const AMP_BY_WEATHER := [0.2, 0.34, 0.58]
## a fair-weather sea is never quite the same twice: it breathes this much
const CALM_WANDER := 0.05
## a sea builds this fast under a blow (m of amplitude per second)...
const BUILD_RATE := 0.02
## ...and takes minutes to lie down again afterwards
const DECAY_RATE := 0.0025
## water this shallow over the flats is too thin to carry a swell
const SHOAL_FROM := 0.1
const SHOAL_TO := 1.2

static var _kx := PackedFloat32Array()
static var _kz := PackedFloat32Array()
static var _omega := PackedFloat32Array()
static var _phase := PackedFloat32Array()
static var _share := PackedFloat32Array()


static func _setup() -> void:
	if _kx.size() == SWELLS.size():
		return
	_kx.resize(SWELLS.size())
	_kz.resize(SWELLS.size())
	_omega.resize(SWELLS.size())
	_phase.resize(SWELLS.size())
	_share.resize(SWELLS.size())
	for i in SWELLS.size():
		var s: Array = SWELLS[i]
		var heading := float(s[0])
		var k := TAU / float(s[1])
		_kx[i] = sin(heading) * k
		_kz[i] = cos(heading) * k
		# deep water: long swells run faster than short ones
		_omega[i] = sqrt(GRAVITY * k)
		_share[i] = float(s[2])
		_phase[i] = float(s[3])


## Height of the water above its still level at a spot on the chart.
## `amp` is the sea's amplitude just now (see `amplitude`).
static func height(sea: Vector2, t: float, amp: float) -> float:
	if amp <= 0.0:
		return 0.0
	_setup()
	var h := 0.0
	for i in _kx.size():
		h += _share[i] * sin(_kx[i] * sea.x + _kz[i] * sea.y - _omega[i] * t + _phase[i])
	return h * amp


## Slope of the surface there: x is the rise per metre along sea x, y along sea z.
static func slope(sea: Vector2, t: float, amp: float) -> Vector2:
	if amp <= 0.0:
		return Vector2.ZERO
	_setup()
	var g := Vector2.ZERO
	for i in _kx.size():
		var c := _share[i] * cos(_kx[i] * sea.x + _kz[i] * sea.y - _omega[i] * t + _phase[i])
		g.x += c * _kx[i]
		g.y += c * _kz[i]
	return g * amp


## Which way the surface faces there, in sea axes (y up).
static func normal(sea: Vector2, t: float, amp: float) -> Vector3:
	var g := slope(sea, t, amp)
	return Vector3(-g.x, 1.0, -g.y).normalized()


## How fast the water there is rising (m/s).
static func rise(sea: Vector2, t: float, amp: float) -> float:
	if amp <= 0.0:
		return 0.0
	_setup()
	var v := 0.0
	for i in _kx.size():
		v -= _share[i] * _omega[i] * cos(_kx[i] * sea.x + _kz[i] * sea.y - _omega[i] * t + _phase[i])
	return v * amp


## A spot in the scene (x, z near the barge) as a spot on the chart, given
## where the barge is and which way she points. Matches the water shader.
static func to_sea(scene_xz: Vector2, boat_pos: Vector2, boat_yaw: float) -> Vector2:
	var c := cos(boat_yaw)
	var s := sin(boat_yaw)
	return Vector2(scene_xz.x * c + scene_xz.y * s, -scene_xz.x * s + scene_xz.y * c) + boat_pos


## A slope in sea axes turned into the barge's scene axes.
static func slope_to_scene(g: Vector2, boat_yaw: float) -> Vector2:
	var c := cos(boat_yaw)
	var s := sin(boat_yaw)
	return Vector2(g.x * c - g.y * s, g.x * s + g.y * c)


## The amplitude the weather is working the sea up to: `kind` and `k` are the
## weather and how hard it's blowing (see Weather), `t` the sea clock.
static func wanted_amplitude(kind: int, k: float, t: float) -> float:
	var calm: float = AMP_BY_WEATHER[0] + sin(t * 0.011) * CALM_WANDER
	var blown: float = AMP_BY_WEATHER[clampi(kind, 0, AMP_BY_WEATHER.size() - 1)]
	return lerpf(calm, maxf(blown, calm), clampf(k, 0.0, 1.0))


## Moves the sea state on by `delta` toward what the weather wants: quick to
## get up, slow to go down.
static func step_state(state: float, want: float, delta: float) -> float:
	if want > state:
		return minf(state + BUILD_RATE * delta, want)
	return maxf(state - DECAY_RATE * delta, want)


## How much of the swell reaches water this deep over the flats (0 on the
## mud, 1 with the tide in). `water_y` is the tide's level in the scene.
static func shoaling(water_y: float) -> float:
	return smoothstep(SHOAL_FROM, SHOAL_TO, water_y)


## Hands a water material the swell, so it draws what `height` returns.
static func apply(mat: ShaderMaterial, t: float, amp: float) -> void:
	_setup()
	if not mat.has_meta("swell_set"):
		mat.set_meta("swell_set", true)
		mat.set_shader_parameter("swell_kx", Vector4(_kx[0], _kx[1], _kx[2], _kx[3]))
		mat.set_shader_parameter("swell_kz", Vector4(_kz[0], _kz[1], _kz[2], _kz[3]))
		mat.set_shader_parameter("swell_omega", Vector4(_omega[0], _omega[1], _omega[2], _omega[3]))
		mat.set_shader_parameter("swell_phase", Vector4(_phase[0], _phase[1], _phase[2], _phase[3]))
		mat.set_shader_parameter("swell_share", Vector4(_share[0], _share[1], _share[2], _share[3]))
	mat.set_shader_parameter("sea_time", t)
	mat.set_shader_parameter("swell_amp", amp)
