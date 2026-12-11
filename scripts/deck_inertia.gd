extends Node
## What the boat's own motion does to everything loose aboard her.
##
## Sailing is a treadmill: the boat sits still in the scene and the sea slides
## round her (see Scenery.set_boat), so nothing on deck would ever feel her
## speed up, turn or stop. This puts that back in, on the host: each physics
## tick loose salvage, the hook and whatever hangs off it get the push they'd
## feel aboard a boat doing what she's doing, and when the hull fetches up
## against something the deck cargo carries on toward the bow. Hit hard enough
## and the lighter pieces clear the rail and go in the sea.
##
## Cargo that's been landed rides frozen to the deck (World._server_check_delivery).
## That stands in for the grip of the deck: it only lets go when the push gets
## past GRIP, which ordinary helm and telegraph orders never do, and it's
## made fast again once it has come to rest.

const GRAVITY := 9.8
## sideways g a load sat on the deck takes before it starts to slide: more
## than a full-rudder turn at full ahead, a lot less than running aground
const GRIP := 0.35
## a bump gentler than this (m/s lost) doesn't shift anything
const MIN_IMPACT := 0.5
## up to here a piece gets the whole of the launch, from here up none of it
const LIGHT_KG := 500.0
const HEAVY_KG := 2400.0
## how hard the deck throws things up when she stops dead, and the speeds
## that goes from nothing to all of it between
const LAUNCH_UP := 5.8
const LAUNCH_FROM := 1.5
const LAUNCH_FULL := 4.0
## shaken-loose cargo is made fast again after this long lying still
const SETTLE_SECONDS := 0.8
## under way whatever goes in the sea is left astern: this long to watch it
## go down, and then it's gone
const SINK_SECONDS := 2.0
## the crew get thrown about by a stop harder than this
const STAGGER_FROM := 1.5

var world: Node

## salvage index -> seconds it has lain still, for landed cargo knocked loose
var _loose: Dictionary = {}
## salvage index -> seconds since it hit the water
var _wet: Dictionary = {}
var _speed_was := 0.0
## the sailing step says when she hits something; until it does, a sudden
## stop is spotted here from her speed
var _told_of_impacts := false


func _init() -> void:
	name = "DeckInertia"


func _ready() -> void:
	if world == null:
		world = get_parent()
	if world.has_signal("hull_impact"):
		world.connect("hull_impact", _on_hull_impact)
		_told_of_impacts = true


func _physics_process(delta: float) -> void:
	if world == null or not multiplayer.is_server() or world.crane == null:
		return
	if not _told_of_impacts:
		_watch_for_stops(delta)
	var push := deck_push()
	var slipping := push.length() > GRIP * GRAVITY
	var crane: Node = world.crane
	for i in world.salvage.size():
		var s: RigidBody3D = world.salvage[i]
		if not s.active or s.buried or world._delivering.has(i):
			_loose.erase(i)
			_wet.erase(i)
			continue
		if s == crane.attached:
			_loose.erase(i)
			if not s.freeze and push != Vector3.ZERO:
				s.apply_central_force(push * s.mass)
			continue
		if not world.on_deck(s.global_position):
			_loose.erase(i)
			_overboard(i, s, delta)
			continue
		_wet.erase(i)
		if s.freeze:
			# landed cargo holds until the deck's grip gives
			if slipping and world._cargo.has(i):
				_break_loose(i, s)
			continue
		var still := s.linear_velocity.length() < 0.15 and s.angular_velocity.length() < 0.3
		if not still or slipping:
			if push != Vector3.ZERO:
				s.apply_central_force(push * s.mass)
		if _loose.has(i):
			_loose[i] = float(_loose[i]) + delta if still and not slipping else 0.0
			if float(_loose[i]) >= SETTLE_SECONDS:
				_make_fast(i, s)
	var hook: RigidBody3D = crane.hook
	if hook != null and not hook.freeze and crane.can_process() and push != Vector3.ZERO:
		hook.apply_central_force(push * hook.mass)


## The acceleration (scene space, bow is +z) everything aboard feels from the
## boat's own: thrown aft as she gathers way, forward as she slows, and out
## of the turn when the helm's over.
func deck_push() -> Vector3:
	if not world.sailing():
		return Vector3.ZERO
	return Vector3(-world._yaw_rate * world.boat_speed, 0.0, -world._boat_accel)


## Host: she's hit something and lost `speed_lost` m/s of headway on the spot
## (sternway if it's negative). `at_local` is where on the hull, in the scene.
func _on_hull_impact(speed_lost: float, at_local: Vector3 = Vector3.ZERO) -> void:
	if world == null or not multiplayer.is_server() or absf(speed_lost) < MIN_IMPACT:
		return
	var hit := absf(speed_lost)
	var way := signf(speed_lost)
	var launch := LAUNCH_UP * smoothstep(LAUNCH_FROM, LAUNCH_FULL, hit)
	var crane: Node = world.crane
	for i in world.salvage.size():
		var s: RigidBody3D = world.salvage[i]
		if not s.active or s.buried or world._delivering.has(i):
			continue
		if s == crane.attached:
			# it's on the rope: it just swings
			if not s.freeze:
				s.linear_velocity.z += speed_lost
			continue
		if not world.on_deck(s.global_position):
			continue
		if s.freeze:
			if not world._cargo.has(i):
				continue
			_break_loose(i, s)
		var light := clampf(inverse_lerp(HEAVY_KG, LIGHT_KG, s.mass), 0.0, 1.0)
		# off-centre knocks send things a little across the deck as well
		var across := clampf(-at_local.x / 5.0, -1.0, 1.0) * hit * 0.15 + randf_range(-0.12, 0.12) * hit
		s.linear_velocity += Vector3(across, launch * light, speed_lost * lerpf(0.8, 1.15, light))
		# top-heavy things go over the way she was heading
		var tumble := hit * smoothstep(1.0, LAUNCH_FULL, hit)
		s.angular_velocity += Vector3(way * tumble * lerpf(0.05, 0.45, light), randf_range(-0.2, 0.2) * tumble, 0.0)
		s.sleeping = false
	if crane.hook != null and not crane.hook.freeze and crane.can_process():
		crane.hook.linear_velocity.z += speed_lost
	if hit >= STAGGER_FROM:
		_lurch.rpc(speed_lost)


## Before the sailing step reports its own collisions: more way coming off in
## one tick than the engine or the anchor could ever take off is a collision.
func _watch_for_stops(delta: float) -> void:
	var speed: float = world.boat_speed
	var was := _speed_was
	_speed_was = speed
	if not world.sailing() or world.moor_t >= 0.0:
		_speed_was = 0.0
		return
	var steps := maxf(1.0, roundf(world.sail_speed_mult))
	var lost := absf(was) - absf(speed)
	if lost > 0.6 + world.BOAT_ACCEL * 2.0 * delta * steps:
		_on_hull_impact(lost * signf(was), Vector3(0.0, world.DECK_Y, world.hull_reach() * signf(was)))


func _break_loose(i: int, s: RigidBody3D) -> void:
	s.freeze = false
	s.sleeping = false
	_loose[i] = 0.0


## Still aboard and lying quiet: it rides the rest of the way like any other
## landed cargo.
func _make_fast(i: int, s: RigidBody3D) -> void:
	_loose.erase(i)
	if not world._cargo.has(i):
		return
	s.freeze = true
	s.linear_velocity = Vector3.ZERO
	s.angular_velocity = Vector3.ZERO


## Salvage that's off the deck. Moored, it lies on the bottom like anything
## else dropped over the side. Under way the barge can't stop for it and the
## bottom here isn't a spot she can work, so once it has gone down it's put
## back in the mud at the nearest spot to be dug out again.
func _overboard(i: int, s: RigidBody3D, delta: float) -> void:
	if not world.sailing():
		_wet.erase(i)
		return
	var level: float = world.water_level()
	if not _wet.has(i):
		if s.global_position.y > level:
			return
		_wet[i] = 0.0
		world._cargo.erase(i)
		world._fx.rpc("splash", Vector3(s.global_position.x, level, s.global_position.z))
	_wet[i] = float(_wet[i]) + delta
	if float(_wet[i]) < SINK_SECONDS:
		return
	_wet.erase(i)
	world._cargo.erase(i)
	var kind: String = s.kind
	var what: String = s.item_name
	s.freeze = true
	s.linear_velocity = Vector3.ZERO
	s.angular_velocity = Vector3.ZERO
	s.set_active(false)
	s.global_position = Vector3(0, -30, 0)
	if world._is_key_piece(kind):
		# the pieces of old Saltmere always turn up again where they lay
		world._toast.rpc("The %s went over the side! It'll have settled back where we found it." % what)
		return
	if kind == "whale":
		world._toast.rpc("The whale went over the side. The sea can have that one back.")
		return
	var spot := _sink_at_nearest_spot(kind)
	if spot < 0:
		world._toast.rpc("The %s went over the side and sank!" % what)
	else:
		world._toast.rpc("The %s went over the side! It's on the bottom off %s now." % [what, Sites.site_name(spot)])
	world.save_now(false)


## Adds a piece to what's lying in the mud at the nearest spot the crew can
## work, in that spot's own space. Returns the spot, or -1 if there's nowhere.
func _sink_at_nearest_spot(kind: String) -> int:
	var spot := -1
	var best := INF
	for id in Sites.count():
		if Sites.is_dock(id) or not Sites.unlocked(id, world.hauls):
			continue
		var d: float = Sites.sea_pos(id).distance_to(world.boat_pos)
		if d < best:
			best = d
			spot = id
	if spot < 0:
		return -1
	world._seed_site(spot)
	var list: Array = world._site_salvage.get(str(spot), [])
	var used: Array[Vector3] = []
	for d: Dictionary in list:
		if d.has("spot"):
			used.append(Vector3(float(d["spot"][0]), 0.0, float(d["spot"][1])))
		elif d.has("pos"):
			used.append(Vector3(float(d["pos"][0]), 0.0, float(d["pos"][2])))
	var at: Vector3 = world._pick_field_spot(used, kind, Transform3D(), false)
	if at == Vector3.INF:
		return -1
	var lost := {"kind": kind, "spot": [at.x, at.z], "yaw": randf_range(-PI, PI)}
	# a spot only ever has so much lying at it: ours goes in ahead of
	# something nobody's seen yet
	var swapped := false
	if list.size() >= world.SITE_PIECES:
		for k in range(list.size() - 1, -1, -1):
			var d: Dictionary = list[k]
			if d.get("fresh", false) and not world._is_key_piece(str(d.get("kind", ""))):
				list[k] = lost
				swapped = true
				break
	if not swapped:
		list.push_front(lost)
	world._site_salvage[str(spot)] = list
	world._send_site_tells()
	return spot


## Everyone stood on deck gets thrown the way she was going.
@rpc("authority", "call_local", "reliable")
func _lurch(speed_lost: float) -> void:
	var me: Node = world.local_player() if world != null else null
	if me == null:
		return
	me.add_shake(clampf(absf(speed_lost) / 6.0, 0.25, 1.0))
	if world.on_deck(me.global_position):
		me.shove(Vector3(0.0, 0.0, clampf(speed_lost, -6.0, 6.0) * 0.8))
