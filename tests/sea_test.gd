extends Node
## Headless check of the open sea: the land the boat can hit is the land you
## can see, every spot's anchorage is clear water, and buoys and the quay stop
## the hull.
##
## Run with:  godot --headless --path . -- --host --with-barge --seatest

const TIMEOUT_S := 330.0

const SceneryScript := preload("res://scripts/art/scenery.gd")

var world: Node
var _t := 0.0
var _phase := "wait"
var _phase_t := 0.0


func _log(msg: String) -> void:
	print("[sea %5.1fs] %s" % [_t, msg])


func _finish(ok: bool, msg: String) -> void:
	_log(("PASS: " if ok else "FAIL: ") + msg)
	set_physics_process(false)
	get_tree().quit(0 if ok else 1)


func _goto(phase: String) -> void:
	_phase = phase
	_phase_t = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	_phase_t += delta
	if _t > TIMEOUT_S:
		_finish(false, "timed out in phase '%s'" % _phase)
		return
	if world == null:
		world = get_tree().root.get_node_or_null("Main/World")
		return
	match _phase:
		"wait":
			if _phase_t > 2.0:
				_check_land()
				if not _check_curios():
					return
				world.hull_impact.connect(_on_impact)
				world.sail_speed_mult = 8.0
				_next_leg()
		"tour":
			if not world.sailing() and world.site == _tour[0]:
				_log("arrived at %s (%d obstacles standing up)" % [Sites.site_name(world.site), world.scenery.obstacles.size()])
				_tour.pop_front()
				if _tour.is_empty():
					_start_buoy()
				else:
					_next_leg()
			elif _phase_t > 60.0:
				_finish(false, "autopilot never got to %s: stuck at %s" % [Sites.site_name(_tour[0]), world.boat_pos - Sites.sea_pos(_tour[0])])
		"buoy":
			_hold_course()
			var buoy: Vector2 = Sites.sea_pos(0) + SceneryScript.MARK_OFFSET
			if world.boat_pos.y > buoy.y:
				_finish(false, "sailed straight through the Mudlark Bay buoy")
			elif _phase_t > 14.0:
				if _impacts.is_empty():
					_finish(false, "never hit the buoy")
					return
				_log("stopped by the buoy %.1f m short, hit at %.1f m/s" % [buoy.y - world.boat_pos.y, _impacts[-1]])
				_start_quay()
		"quay":
			_hold_course()
			var bow_x: float = world.boat_pos.x - Sites.sea_pos(Sites.DOCK).x + world.scenery.hull_box().z
			if bow_x > SceneryScript.QUAY_EDGE + 0.6:
				_finish(false, "drove into the quay: bow at %.1f, quay edge %.1f" % [bow_x, SceneryScript.QUAY_EDGE])
			elif _phase_t > 14.0:
				if _impacts.is_empty():
					_finish(false, "never hit the quay")
					return
				_log("stopped by the quay, bow %.1f m off it" % [SceneryScript.QUAY_EDGE - bow_x])
				_start_island()
		"island":
			_hold_course()
			var isle := Sites.site_name(ISLE)
			if Sites.on_land(ISLE, world.boat_pos, 0.0):
				_finish(false, "sailed onto %s" % isle)
			elif _phase_t > 14.0:
				if _impacts.is_empty():
					_finish(false, "never hit %s" % isle)
					return
				var box := Sites.land_box(ISLE)
				_log("ran up on %s, her middle %.1f m off its land" % [isle, Sites.sea_pos(ISLE).y + box.position.y - world.boat_pos.y])
				_start_engine()
		"engine":
			_hold_course()
			if _phase_t > 22.0:
				var want: float = float(world.THROTTLE_SPEEDS[-1]) * 2.1
				_log("top speed with the engine maxed: %.1f m/s (standard %.1f)" % [world.boat_speed, world.THROTTLE_SPEEDS[-1]])
				if world.boat_speed < want - 0.5:
					_finish(false, "engine tuning didn't raise top speed")
					return
				world.upgrades["engine"] = 0
				_goto("done")
		"done":
			_finish(true, "the sea checks out")


var _tour: Array = [1, 2, 3, 6, 5, Sites.DOCK]
var _impacts: Array = []
var _heading := 0.0


func _on_impact(lost: float, at: Vector3) -> void:
	_impacts.append(lost)
	if _impacts.size() < 6 or _impacts.size() % 10 == 0:
		_log("  bump %.1f m/s at %s, pos %s (near %s)" % [lost, at, world.boat_pos - Sites.sea_pos(Sites.nearest(world.boat_pos)), Sites.site_name(Sites.nearest(world.boat_pos))])


func _next_leg() -> void:
	_log("autopilot to %s" % Sites.site_name(_tour[0]))
	world.fuel = world.fuel_max()
	world.start_sail(_tour[0], "Autotest")
	_goto("tour")


## Puts her out at sea at a spot (sea coords), heading `yaw`, full ahead.
func _set_off(at: Vector2, yaw: float) -> void:
	world.start_sail(Sites.nearest(at), "Autotest")
	world._autopilot = -1
	world.fuel = world.fuel_max()
	world.sail_speed_mult = 1.0
	world.boat_pos = at
	world.boat_yaw = yaw
	world.boat_speed = 0.0
	_heading = yaw
	_impacts.clear()


func _hold_course() -> void:
	world._autopilot = -1
	world.rudder = 0.0
	world.boat_yaw = _heading
	if _impacts.is_empty():
		world.throttle = world.THROTTLE_SPEEDS.size() - 2


func _start_buoy() -> void:
	var buoy: Vector2 = Sites.sea_pos(0) + SceneryScript.MARK_OFFSET
	_set_off(buoy + Vector2(0.0, -40.0), 0.0)
	_goto("buoy")


func _start_quay() -> void:
	_set_off(Sites.sea_pos(Sites.DOCK) + Vector2(-14.0, -8.0), PI / 2.0)
	_goto("quay")


## the island she's sailed at (Palm Key)
const ISLE := 7


func _start_island() -> void:
	# head south at the middle of the island from well north of it
	var box := Sites.land_box(ISLE)
	var mid := Sites.sea_pos(ISLE) + box.get_center()
	_set_off(Vector2(mid.x, Sites.sea_pos(ISLE).y + box.position.y - 40.0), 0.0)
	_goto("island")


func _start_engine() -> void:
	world.upgrades["engine"] = 4
	_set_off(Sites.sea_pos(0) + Vector2(0.0, -260.0), PI)
	_goto("engine")


## One of each curio, each at a spot of its own on some spot's soft mud, and
## the everyday finds never throw up a curio.
func _check_curios() -> bool:
	var FindsScript := load("res://scripts/finds.gd")
	world.curio_spots = {}
	world._plan_curio_spots()
	var kinds: Array = FindsScript.curio_kinds()
	if world.curio_spots.size() != kinds.size() or kinds.size() < 8:
		_finish(false, "curios planned %d of %d" % [world.curio_spots.size(), kinds.size()])
		return false
	var field: Rect2 = DigField.rect()
	for k in kinds:
		var d: Dictionary = world.curio_spots[k]
		if not int(d["site"]) in world.CURIO_SITES or not field.has_point(Vector2(float(d["x"]), float(d["z"]))):
			_finish(false, "curio %s placed off the mud: %s" % [k, d])
			return false
	var again: Dictionary = world.curio_spots.duplicate(true)
	world._plan_curio_spots()
	if world.curio_spots != again:
		_finish(false, "curio spots moved on a second look")
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 3000:
		var ki: int = FindsScript.pick_kind(rng, FindsScript.CURIO_VALUE - 1)
		if FindsScript.is_curio(str(FindsScript.KINDS[ki][3])):
			_finish(false, "an everyday find came up a curio")
			return false
	_log("%d curios, one each, spread over spots %s" % [kinds.size(), str(world.curio_spots.values().map(func(d: Dictionary) -> int: return int(d["site"])))])
	return true


func _check_land() -> void:
	for id in Sites.count():
		var rects := Sites.land_rects(id)
		_log("%s: %d land pieces, box %s" % [Sites.site_name(id), rects.size(), Sites.land_box(id)])
		for r in rects:
			if r.grow(12.0).has_point(Vector2.ZERO) or r.position.y < 60.0:
				_log("  piece near the anchorage: %s" % r)
