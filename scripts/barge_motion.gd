class_name BargeMotion
extends RefCounted
## How the barge sits in the water: heave, pitch and roll worked out from
## buoyancy at eight points round the hull against the swell (see Waves), her
## own weight, and whatever is hanging off the crane or stood on the deck.
##
## The barge never actually moves in the scene (the crew, the crane and every
## collider aboard stay exactly where they are); the sea, the seabed, the sky
## and gravity are leaned the other way instead (see Scenery.set_attitude and
## World._apply_attitude), which from the deck is the same thing.
##
## Angles are small and in radians: `roll` lifts the +x side, `pitch` lifts
## the bow (+z), `heave` is metres up at the middle of the original deck.

const RHO := 1025.0          # sea water, kg per cubic metre
const GRAVITY := 9.81
const BEAM := 10.0
const STERN_Z := -8.0
const DRAFT := 1.7           # keel to waterline, floating light at high water
const FREEBOARD := 0.65      # waterline to deck edge
const HULL_DEPTH := 2.35
const BLOCK := 0.9           # how much of the length x beam box is waterplane
## Her weight sits this far above the centre of buoyancy (crane, wheelhouse,
## deck cargo), which is what makes her tender: the bigger this is, the
## further a load over the side leans her.
const CG_ABOVE_CB := 3.0
const ADDED_MASS := 1.4      # water dragged along as she heaves
const ADDED_INERTIA := 1.5   # and as she rolls and pitches
const DAMP_HEAVE := 0.6      # damping ratios
const DAMP_ROLL := 0.8
const DAMP_PITCH := 0.8
## what she's allowed to show, however hard she's pushed (soft limits)
const ROLL_LIMIT := deg_to_rad(6.0)
const PITCH_LIMIT := deg_to_rad(4.5)
const HEAVE_LIMIT := 0.6
## list (degrees) the crane dash starts to grumble at, and shouts at
const LIST_CAUTION := 2.5
const LIST_WARN := 4.0
## bow comes up with way on, and when the engine's pushing her along
const BOW_LIFT_PER_MS := 0.0024
const BOW_LIFT_PER_ACCEL := 0.011
## she leans out of a turn
const TURN_HEEL := 0.0045

var heave := 0.0
var pitch := 0.0
var roll := 0.0
var heave_v := 0.0
var pitch_v := 0.0
var roll_v := 0.0
## the list (roll, radians) the loads alone would settle her at
var static_list := 0.0


func reset() -> void:
	heave = 0.0
	pitch = 0.0
	roll = 0.0
	heave_v = 0.0
	pitch_v = 0.0
	roll_v = 0.0
	static_list = 0.0


static func mass(length: float) -> float:
	return RHO * length * BEAM * BLOCK * DRAFT


static func roll_stiffness(length: float) -> float:
	# waterplane stiffness less the weight standing above the buoyancy
	var plane := length * BEAM * BLOCK
	return RHO * GRAVITY * plane * BEAM * BEAM / 12.0 - mass(length) * GRAVITY * CG_ABOVE_CB


static func pitch_stiffness(length: float) -> float:
	var plane := length * BEAM * BLOCK
	return RHO * GRAVITY * plane * length * length / 12.0 - mass(length) * GRAVITY * CG_ABOVE_CB


## One physics tick.
## `length` is the deck's length (it grows with the barge upgrades, bow-ward).
## `loads` are weights aboard or hanging from her: [kg, x, z] each, in the
## barge's own axes. `speed`, `accel` and `yaw_rate` are how she's sailing.
func step(delta: float, length: float, boat_pos: Vector2, boat_yaw: float, sea_time: float, amp: float,
		loads: Array, speed: float = 0.0, accel: float = 0.0, yaw_rate: float = 0.0) -> void:
	if delta <= 0.0:
		return
	var plane := length * BEAM * BLOCK
	var m := mass(length)
	var centre_z := STERN_Z + length * 0.5
	# eight points whose spread gives the same stiffness as the whole waterplane
	var px := BEAM / 3.0
	var pz := length / 3.0
	var k_point := RHO * GRAVITY * plane / 8.0
	var k_roll := roll_stiffness(length)
	var k_pitch := pitch_stiffness(length)
	var i_roll := m * (BEAM * BEAM + HULL_DEPTH * HULL_DEPTH) / 12.0 * ADDED_INERTIA
	var i_pitch := m * (length * length + HULL_DEPTH * HULL_DEPTH) / 12.0 * ADDED_INERTIA
	var m_heave := m * ADDED_MASS

	var force := -m * GRAVITY
	var m_roll := m * GRAVITY * CG_ABOVE_CB * roll
	var m_pitch := m * GRAVITY * CG_ABOVE_CB * pitch
	for ix in [-1, 0, 1]:
		for iz in [-1, 0, 1]:
			if ix == 0 and iz == 0:
				continue
			var x: float = px * ix
			var z: float = pz * iz
			var sea := Waves.to_sea(Vector2(x, centre_z + z), boat_pos, boat_yaw)
			var eta := Waves.height(sea, sea_time, amp)
			var sunk := clampf(DRAFT + eta - (heave + roll * x + pitch * z), 0.0, DRAFT + FREEBOARD)
			var lift := k_point * sunk
			force += lift
			m_roll += lift * x
			m_pitch += lift * z
	var load_roll := 0.0
	for l: Array in loads:
		var w := float(l[0]) * GRAVITY
		force -= w
		load_roll -= w * float(l[1])
		m_pitch -= w * (float(l[2]) - centre_z)
	m_roll += load_roll
	static_list = load_roll / maxf(k_roll, 1.0)
	# under way: bow up with speed and thrust, and a lean out of the turn
	m_pitch += k_pitch * (BOW_LIFT_PER_MS * absf(speed) + BOW_LIFT_PER_ACCEL * accel)
	m_roll += k_roll * TURN_HEEL * yaw_rate * speed

	force -= 2.0 * DAMP_HEAVE * sqrt(RHO * GRAVITY * plane * m_heave) * heave_v
	m_roll -= 2.0 * DAMP_ROLL * sqrt(maxf(k_roll, 1.0) * i_roll) * roll_v
	m_pitch -= 2.0 * DAMP_PITCH * sqrt(maxf(k_pitch, 1.0) * i_pitch) * pitch_v

	heave_v += force / m_heave * delta
	roll_v += m_roll / i_roll * delta
	pitch_v += m_pitch / i_pitch * delta
	heave += heave_v * delta
	roll += roll_v * delta
	pitch += pitch_v * delta
	# never let a silly load run away with her
	if absf(roll) > ROLL_LIMIT * 3.0:
		roll = clampf(roll, -ROLL_LIMIT * 3.0, ROLL_LIMIT * 3.0)
		roll_v = 0.0
	if absf(pitch) > PITCH_LIMIT * 3.0:
		pitch = clampf(pitch, -PITCH_LIMIT * 3.0, PITCH_LIMIT * 3.0)
		pitch_v = 0.0
	if absf(heave) > HEAVE_LIMIT * 3.0:
		heave = clampf(heave, -HEAVE_LIMIT * 3.0, HEAVE_LIMIT * 3.0)
		heave_v = 0.0


## What she shows: [heave at the scene origin, pitch, roll], eased off toward
## the soft limits so a big push still looks like a barge and not a seesaw.
func shown(length: float) -> Vector3:
	var p := PITCH_LIMIT * tanh(pitch / PITCH_LIMIT)
	var r := ROLL_LIMIT * tanh(roll / ROLL_LIMIT)
	var h := HEAVE_LIMIT * tanh(heave / HEAVE_LIMIT)
	# heave is worked out at the middle of the hull; the scene's origin is the
	# middle of the original deck, which a longer barge leaves astern of that
	var centre_z := STERN_Z + length * 0.5
	return Vector3(h - p * centre_z, p, r)


## The barge's attitude as a transform, from what `shown` returns scaled by
## how much she's afloat.
static func attitude(hpr: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, hpr.z) * Basis(Vector3.RIGHT, -hpr.y), Vector3(0.0, hpr.x, 0.0))


## Degrees of list for a roll angle, with its sign (+ lifts the +x side).
static func list_degrees(roll_rad: float) -> float:
	return rad_to_deg(roll_rad)
