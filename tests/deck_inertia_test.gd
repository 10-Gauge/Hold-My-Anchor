extends Node
## Headless check of what the barge's motion does to cargo on deck, run on
## the host: a piano and a trawler wheelhouse are landed, she's driven about
## hard (nothing may shift), nudged (the piano shuffles toward the bow and is
## made fast again) and then run into the shore at speed: the piano has to go
## over the bow rail, stop counting as cargo and end up back in the mud at
## the nearest spot, while the wheelhouse is too heavy to leave the deck.
##
## Run with:  godot --headless --path . -- --host --with-barge --inertiatest

const TIMEOUT_S := 70.0
const PIANO := 0
const HOUSE := 1

var world: Node
var inertia: Node
var _t := 0.0
var _phase_t := 0.0
var _phase := "wait"
var _piano_at := Vector3.ZERO
var _house_at := Vector3.ZERO
var _me_at := Vector3.ZERO
var _most_push := 0.0
var _fired := false
var _cleared_rail := false
var _left_deck := false


func _log(msg: String) -> void:
	print("[inertia %5.1fs] %s" % [_t, msg])


func _finish(ok: bool, msg: String) -> void:
	_log(("PASS: " if ok else "FAIL: ") + msg)
	set_physics_process(false)
	get_tree().quit(0 if ok else 1)


func _goto(phase: String) -> void:
	_log("-> " + phase)
	_phase = phase
	_phase_t = 0.0
	_fired = false


func _land(i: int, kind: String, x: float) -> void:
	var s = world.salvage[i]
	s.set_kind(kind)
	s.set_active(true)
	s.buried = false
	s.dig = 1.0
	s.freeze = false
	s.global_transform = Transform3D(Basis(), Vector3(x, world.DECK_Y + s.bottom_offset() + 0.05, world.DROP_Z))
	s.linear_velocity = Vector3.ZERO
	s.angular_velocity = Vector3.ZERO
	s.refresh_visuals()


func _hit(speed_lost: float) -> void:
	var at := Vector3(0.0, world.DECK_Y, 8.0)
	if world.has_signal("hull_impact"):
		world.emit_signal("hull_impact", speed_lost, at)
	else:
		inertia._on_hull_impact(speed_lost, at)


func _physics_process(delta: float) -> void:
	_t += delta
	_phase_t += delta
	if _t > TIMEOUT_S:
		_finish(false, "timed out in phase '%s'" % _phase)
		return
	if world == null:
		world = get_tree().root.get_node_or_null("Main/World")
		return
	var piano = world.salvage[PIANO]
	var house = world.salvage[HOUSE]
	var me: Node3D = world.player_node(1)

	match _phase:
		"wait":
			if _phase_t < 1.0 or me == null:
				return
			inertia = world.get_node_or_null("DeckInertia")
			if inertia == null:
				_finish(false, "no DeckInertia under the world")
				return
			if world.vessel != world.VESSEL_BARGE:
				_finish(false, "needs the barge: run with --with-barge")
				return
			for s in world.salvage:
				s.freeze = true
				s.set_active(false)
				s.global_position = Vector3(0, -30, 0)
			_land(PIANO, "piano", -2.4)
			_land(HOUSE, "wheelhouse", 1.8)
			_goto("land")

		"land":
			if world._cargo.has(PIANO) and world._cargo.has(HOUSE):
				if not (piano.freeze and house.freeze):
					_finish(false, "landed cargo isn't made fast to the deck")
					return
				_piano_at = piano.global_position
				_house_at = house.global_position
				# under way, heading out to sea from Mudlark Bay
				world._cast_off("Tester")
				world.boat_yaw = PI
				world.fuel = 5000.0
				world.throttle = world.THROTTLE_SPEEDS.size() - 2
				_goto("drive")
			elif _phase_t > 8.0:
				_finish(false, "pieces never counted as cargo (%s)" % str(world._cargo))

		"drive":
			# full ahead with the wheel hard over each way, then full astern
			world._autopilot = -1
			world.rudder = 1.0 if _phase_t < 5.0 else (-1.0 if _phase_t < 10.0 else 0.0)
			if _phase_t > 10.0:
				world.throttle = -1
			_most_push = maxf(_most_push, inertia.deck_push().length())
			if not world.sailing():
				_finish(false, "she stopped sailing by herself")
				return
			if _phase_t < 13.0:
				return
			if _most_push < 1.0:
				_finish(false, "driving her hard never pushed on the cargo (%.2f m/s2)" % _most_push)
				return
			if _most_push > inertia.GRIP * inertia.GRAVITY:
				_finish(false, "ordinary driving is enough to break the deck's grip (%.2f m/s2)" % _most_push)
				return
			var slid: float = maxf(piano.global_position.distance_to(_piano_at), house.global_position.distance_to(_house_at))
			if slid > 0.02 or not piano.freeze or not house.freeze:
				_finish(false, "cargo shifted %.2f m in ordinary driving" % slid)
				return
			if not (world._cargo.has(PIANO) and world._cargo.has(HOUSE)):
				_finish(false, "cargo stopped counting in ordinary driving")
				return
			_log("turns and telegraph orders pushed up to %.2f m/s2: nothing moved" % _most_push)
			_goto("bump")

		"bump":
			world.throttle = 0
			if not _fired:
				_fired = true
				_hit(1.2)
				return
			if _phase_t < 3.5:
				return
			var dz: float = piano.global_position.z - _piano_at.z
			if dz < 0.01 or dz > 3.0:
				_finish(false, "a 1.2 m/s bump moved the piano %.2f m toward the bow" % dz)
				return
			if not world.on_deck(piano.global_position) or not world._cargo.has(PIANO):
				_finish(false, "a gentle bump lost the piano")
				return
			if not piano.freeze:
				_finish(false, "the piano wasn't made fast again after it stopped (v %.2f)" % piano.linear_velocity.length())
				return
			_log("a 1.2 m/s bump shuffled the piano %.2f m forward and the wheelhouse %.2f m" % [dz, house.global_position.z - _house_at.z])
			_piano_at = piano.global_position
			_house_at = house.global_position
			_goto("crash")

		"crash":
			if not _fired:
				_fired = true
				me.global_position = Vector3(0.0, world.DECK_Y + 0.1, -1.5)
				me.velocity = Vector3.ZERO
				_me_at = me.global_position
				if world.has_signal("hull_impact"):
					_hit(5.0)
				else:
					# straight at the shore behind Mudlark Bay, nearly on it
					var shore: float = Sites.land_rects(0)[0].position.y - world.hull_reach()
					world.boat_pos = Sites.sea_pos(0) + Vector2(0.0, shore - 5.0)
					world.boat_yaw = 0.0
					world.rudder = 0.0
					world._yaw_rate = 0.0
					world.boat_speed = 5.0
					inertia._speed_was = 5.0
					world.throttle = 2
				return
			if piano.active:
				var p: Vector3 = piano.global_position
				if not _left_deck and not world.on_deck(p):
					_left_deck = true
					_cleared_rail = p.z > _piano_at.z and p.y > world.DECK_Y + 0.5
					_log("piano left the deck at %s" % str(p))
				if _phase_t > 12.0:
					_finish(false, "the piano never went in the sea (at %s, speed %.1f)" % [str(p), world.boat_speed])
				return
			if not _left_deck or not _cleared_rail:
				_finish(false, "the piano didn't go over the bow rail")
				return
			if world._cargo.has(PIANO):
				_finish(false, "a piano on the seabed still counts as cargo")
				return
			var waiting := false
			for d: Dictionary in world._site_salvage.get("0", []):
				if str(d.get("kind", "")) == "piano" and d.has("spot"):
					waiting = true
			if not waiting:
				_finish(false, "the lost piano isn't in the mud at Mudlark Bay: %s" % str(world._site_salvage.get("0", [])))
				return
			if not house.active or not world.on_deck(house.global_position) or not world._cargo.has(HOUSE):
				_finish(false, "the wheelhouse didn't stay aboard (at %s)" % str(house.global_position))
				return
			if house.global_position.z - _house_at.z < 0.0:
				_finish(false, "the wheelhouse went aft in a head-on crash")
				return
			if me.global_position.z - _me_at.z < 0.2:
				_finish(false, "the crash didn't throw the sailor forward (%.2f m)" % (me.global_position.z - _me_at.z))
				return
			_log("wheelhouse still aboard, %.2f m further forward; sailor thrown %.2f m" % [
				house.global_position.z - _house_at.z, me.global_position.z - _me_at.z])
			_finish(true, "hard stop threw the piano over the bow and it's back in the mud to be dug out")
