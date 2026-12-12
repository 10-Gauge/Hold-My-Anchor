extends Node
## Headless end-to-end check of the core loop, run on the host:
## ring in a low tide, dig a car out, clip on, haul it free, swing it over the
## deck, lower it, unclip and get paid; then grab a small find, stash it
## aboard, buy an upgrade, let the tide come back in, and check saving.
##
## Run with:  godot --headless --path . -- --host --autotest

const TIMEOUT_S := 220.0

var world: Node
var _t := 0.0
var _phase_t := 0.0
var _phase := "wait"
var _rest_t := 0.0
var _money_before := 0
var _find_index := -1
var _step := 0
var _digs := 0
var _sea_roll := 0.0
var _sea_pitch := 0.0
var _sea_heave := 0.0


func _log(msg: String) -> void:
	print("[autotest %5.1fs] %s" % [_t, msg])


func _finish(ok: bool, msg: String) -> void:
	_log(("PASS: " if ok else "FAIL: ") + msg)
	set_physics_process(false)
	get_tree().quit(0 if ok else 1)


## Works round a buried piece: first over its top, then laps of the trench
## round it, a little further out each lap.
func _next_dig_spot(s) -> Vector3:
	var hx: float = s.size.x * 0.5
	var hz: float = s.size.z * 0.5
	if _digs < 30:
		var u := float(_digs % 6) / 5.0 - 0.5
		var v := float(_digs / 6) / 4.0 - 0.5
		return s.to_global(Vector3(u * hx * 1.6, 0, v * hz * 1.6)) * Vector3(1, 0, 1)
	var lap := ((_digs - 30) / 40) % 3
	var out := 0.25 + lap * 0.35
	var k := float((_digs - 30) % 40) / 40.0
	var perim := 4.0 * (hx + hz + 2.0 * out)
	var d := k * perim
	var w := 2.0 * (hx + out)
	var h := 2.0 * (hz + out)
	var p := Vector3.ZERO
	if d < w:
		p = Vector3(-hx - out + d, 0, -hz - out)
	elif d < w + h:
		p = Vector3(hx + out, 0, -hz - out + (d - w))
	elif d < 2.0 * w + h:
		p = Vector3(hx + out - (d - w - h), 0, hz + out)
	else:
		p = Vector3(-hx - out, 0, hz + out - (d - 2.0 * w - h))
	return s.to_global(p) * Vector3(1, 0, 1)


## Where the untouched mud is in the scene, just off the barge's side.
func _mud_y() -> float:
	return (world.scenery.world_root.global_transform * Vector3(9.0, 0.0, 0.0)).y


## Top of the tide: proper swimming depth over the flats, the barge floating
## on top of it, and the buried salvage down on the bottom where the mud is.
func _check_deep_water() -> String:
	var water: float = world.water_level()
	var mud := _mud_y()
	if water - mud < 2.8:
		return "high water is only %.2f m over the mud beside the barge" % (water - mud)
	if world.DECK_Y < water + 0.3:
		return "deck (%.2f) isn't clear of the water (%.2f) at high tide" % [world.DECK_Y, water]
	if absf(world.water_depth() - (water - mud)) > 0.7:
		return "water_depth() says %.2f m but there's %.2f m over the mud" % [world.water_depth(), water - mud]
	for s in world.salvage:
		if s.active and s.buried and not world.on_deck(s.global_position) and absf(s.top_y() - mud) > 0.9:
			return "buried %s is at %.2f with the mud at %.2f: it's not on the bottom" % [s.kind, s.top_y(), mud]
	# a hook hanging off the side from a boom over the deck: the rope goes
	# over the gunwale, not through the planks
	var crane = world.crane
	crane._update_env()
	# (the crew may not have the barge yet this early: measure against her hull anyway)
	crane._env.hull = Vector4(world.BARGE_SIZE.x * 0.5, -world.BARGE_SIZE.z * 0.5, world.BARGE_SIZE.z * 0.5, world.DECK_Y)
	var tip := Vector3(4.0, world.DECK_Y + 5.0, 0.0)
	var hung := Vector3(5.5, world.DECK_Y - 4.0, 0.0)
	var edge: Vector3 = crane._env.gunwale(tip, hung)
	if not edge.is_finite() or absf(edge.y - world.DECK_Y) > 0.01 or absf(absf(edge.x) - world.BARGE_SIZE.x * 0.5) > 0.05:
		return "rope from over the deck to a hook off the side doesn't bend at the gunwale (%s)" % edge
	if crane._env.push_hull(Vector3(4.8, world.DECK_Y - 0.5, 0.0), 0.02).x < world.BARGE_SIZE.x * 0.5:
		return "a bit of rope inside the hull wasn't put back outside it"
	crane._update_env()
	if world.high_water_at(6) < world.high_water_at(0) + 1.5 or world.high_water_at(Sites.DOCK) > world.FLOAT_LEVEL:
		return "far spots should be deeper than home waters, and nothing should lift at the dock"
	_log("high water: %.2f m over the mud, deck %.2f m clear of it" % [water - mud, world.DECK_Y - water])
	return ""


## Tide out: she's back down on the mud, and so is everything that was under her.
func _check_on_the_mud() -> String:
	var mud := _mud_y()
	if absf(mud) > 0.05:
		return "mud is at %.2f beside the barge at low tide, should be 0" % mud
	for s in world.salvage:
		if s.active and s.buried and not world.on_deck(s.global_position) and absf(s.top_y()) > 0.9:
			return "buried %s was left at %.2f when the tide went out" % [s.kind, s.top_y()]
	return ""


func _goto(phase: String) -> void:
	_log("-> " + phase)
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

	var crane = world.crane
	var car = world.salvage[0]

	match _phase:
		"wait":
			if _phase_t > 0.5:
				if world.dig_allowed():
					_finish(false, "digging allowed at high tide")
					return
				var law := _check_crew_law()
				if not law.is_empty():
					_finish(false, law)
					return
				var deep := _check_deep_water()
				if not deep.is_empty():
					_finish(false, deep)
					return
				world.start_draining()
				_goto("draining")

		"draining":
			if world.tide_state == "low":
				_log("tide is out (%.0f s window)" % world.tide_time_left)
				var sat := _check_on_the_mud()
				if not sat.is_empty():
					_finish(false, sat)
					return
				# park the tide so the test can't run out of time, and put a
				# known car in a known spot with the other slots out of the way
				world.tide_time_left = 9999.0
				car.set_kind("car")
				car.bury_at(Vector3(0, 0, -13), 0.0)
				for i in range(1, world.salvage.size()):
					world.salvage[i].set_active(false)
					world.salvage[i].global_position = Vector3(0, -30, 0)
				# stand the host's sailor next to the car so the dig range check passes
				world.player_node(1).global_position = car.global_position + Vector3(2.6, 0.6, 0)
				_goto("dig")
			elif _phase_t > 12.0:
				_finish(false, "tide never went out (state %s)" % world.tide_state)

		"dig":
			# dig the car out for real: clear the mud off the top, then work
			# round it taking the trench down its sides
			var spot := _next_dig_spot(car)
			world.player_node(1).global_position = spot + (spot - car.global_position).normalized() * 1.2 + Vector3(0, 0.6, 0)
			world.request_dig(spot)
			_digs += 1
			# bypass the per-player cooldown so the test doesn't take forever
			world._last_dig_ms.clear()
			if not car.buried:
				_finish(false, "car came loose from digging alone")
			elif _digs == 1 and car.exposed_count() > 0:
				_finish(false, "hook points showing before anyone dug")
			elif car.dig >= 0.85:
				if not car.tow_ring_exposed():
					_finish(false, "tow ring still hidden at 85%% dug")
					return
				var f = world.dig_field()
				var beside: Vector3 = car.global_position + Vector3(car.size.x * 0.5 + 0.2, 0, 0)
				if f.height_at(beside) > car.top_y() - 0.3:
					_finish(false, "car counted as dug out but the mud beside it is still at %.2f" % f.height_at(beside))
					return
				_log("dug the car out in %d shovelfuls (%.0f%%, %d of %d hook points)" % [_digs, car.dig * 100.0, car.exposed_count(), car.points.size()])
				_goto("clip")
			elif _digs > 4000:
				_finish(false, "4000 shovelfuls and the car's only %.0f%% dug" % (car.dig * 100.0))

		"clip":
			# clip onto the front tow ring first: hung off one end, it's lopsided
			world.upgrades["rig"] = 3
			world._apply_upgrades()
			car.rigged = [2]
			crane.attach(car)
			crane.hook.global_position = car.point_global(2)
			if car.balance() > 0.4:
				_finish(false, "one tow ring on the end counted as balanced (%.2f)" % car.balance())
				return
			var one_sling: float = car.required_pull_kg()
			if car.ends_rigged():
				_finish(false, "one tow ring counted as hooking both ends of a long car")
				return
			if car.sling_limit_kg(1) > 1500.0 or car.sling_limit_kg(4) < 5000.0:
				_finish(false, "sling ratings off (%.0f / %.0f kg)" % [car.sling_limit_kg(1), car.sling_limit_kg(4)])
				return
			# then rig the other three points through the normal interact path
			for pt in [3, 0, 1]:
				if not world._try_rig(1, car.point_global(pt)):
					_finish(false, "couldn't rig point %d" % pt)
					return
			if car.rigged.size() != 4:
				_finish(false, "expected 4 slings, got %d" % car.rigged.size())
				return
			if not car.ends_rigged():
				_finish(false, "tow rings at both ends didn't count as hooking both ends")
				return
			if car.balance() < 0.85:
				_finish(false, "four slings still lopsided (%.2f)" % car.balance())
				return
			if car.required_pull_kg() >= one_sling:
				_finish(false, "more slings didn't make it easier to pull (%.0f vs %.0f kg)" % [car.required_pull_kg(), one_sling])
				return
			_log("rigged 4 slings, balance %.2f, pull %.0f kg (was %.0f on one)" % [car.balance(), car.required_pull_kg(), one_sling])
			# swing the boom and pay out rope so the hook hangs right over
			# where the slings meet
			var ring: Vector3 = car.hook_position_global()
			var base: Vector3 = crane.global_position
			var flat := Vector3(ring.x - base.x, 0, ring.z - base.z)
			crane.yaw = atan2(-flat.x, -flat.z)
			crane.boom_length = clampf(flat.length(), 4.0, world.crane.boom_max)
			crane.rope_length = crane.tip_global().y - ring.y - 0.3
			crane.operator_id = 1
			_goto("haul")

		"haul":
			crane.set_operator_input(Vector3(0, 0, 1))
			if car.buried and _phase_t > 15.0:
				_finish(false, "winch never broke the suction (tension %.0f kg, needs %.0f kg, capacity %.0f kg)" % [crane.tension_kg, car.required_pull_kg(), crane.capacity_kg])
			elif not car.buried and car.global_position.y > 4.0:
				_log("car is up, %.1f m in the air, %.0f kg of mud still in it, %.0f%% level" % [car.global_position.y, car.slop_kg, car.uprightness() * 100.0])
				_goto("swing")

		"swing":
			var target_yaw := PI
			var err := wrapf(target_yaw - crane.yaw, -PI, PI)
			var boom_err: float = 8.0 - crane.boom_length
			crane.set_operator_input(Vector3(clampf(err * 3.0, -1, 1), clampf(boom_err, -1, 1), 0.3))
			if absf(err) < 0.03 and absf(boom_err) < 0.1:
				_goto("settle")

		"settle":
			# let the swing die down before lowering
			crane.set_operator_input(Vector3.ZERO)
			if _phase_t > 4.0:
				_goto("lower")

		"lower":
			crane.set_operator_input(Vector3(0, 0, -1))
			if crane.tension_kg < 200.0:
				_rest_t += get_physics_process_delta_time()
			else:
				_rest_t = 0.0
			if _rest_t > 0.5:
				_log("car resting at %s" % str(car.global_position))
				_money_before = world.money
				world.request_let_go()
				_goto("deliver")
			elif _phase_t > 20.0:
				_finish(false, "car never came to rest (pos %s)" % str(car.global_position))

		"deliver":
			crane.set_operator_input(Vector3(0, 0, 1))
			if world.cargo_value() >= int(car.value * world.SALVAGE_PAY):
				if world.money != _money_before:
					_finish(false, "landed salvage paid out on the spot instead of riding home as cargo")
					return
				if world.cargo_value() < int(car.value * world.SALVAGE_PAY * (1.0 + world.LEVEL_BONUS)):
					_finish(false, "no level-landing bonus (worth $%d, %.0f%% level)" % [world.cargo_value(), car.uprightness() * 100.0])
					return
				# sold when she ties up at the harbour
				world._sell_cargo()
				if world.money - _money_before < int(car.value * world.SALVAGE_PAY) or world.cargo_value() != 0:
					_finish(false, "cargo didn't sell at the harbour (paid $%d)" % [world.money - _money_before])
					return
				if car.slop_kg > 0.0:
					_finish(false, "mud never drained out of the car (%.0f kg)" % car.slop_kg)
					return
				_log("car hauled aboard level, money = $%d" % world.money)
				crane.operator_id = 0
				_goto("find")
			elif _phase_t > 10.0:
				_finish(false, "car never counted as cargo; at %s, buried=%s" % [str(car.global_position), car.buried])

		"find":
			if world.finds.remaining() <= 0:
				_finish(false, "no small finds on the mud")
				return
			if _find_index < 0:
				_find_index = world.finds.nearest(Vector3(0, 0, -12), 100.0)
				var p: Vector3 = world.finds.position_of(_find_index)
				world.player_node(1).global_position = Vector3(p.x, 0.6, p.z)
				world.player_node(1).velocity = Vector3.ZERO
			world.request_pick(_find_index)
			var bag: Array = world._bags.get(1, [0, 0])
			if int(bag[0]) >= 1:
				_log("picked up %s ($%d)" % [world.finds.find_name(_find_index), bag[1]])
				_money_before = world.money
				world.player_node(1).global_position = world.STASH_POS + Vector3(-1.2, 0.2, 0)
				world.player_node(1).velocity = Vector3.ZERO
				_goto("stash")
			elif _phase_t > 3.0:
				_finish(false, "couldn't pick up find %d" % _find_index)

		"stash":
			var bag: Array = world._bags.get(1, [0, 0])
			if int(bag[0]) == 0 and world.money > _money_before and world.finds_stashed >= 1:
				_log("stashed in the crate, money = $%d" % world.money)
				_goto("shop")
			elif _phase_t > 3.0:
				_finish(false, "bag never stashed (bag %s, on deck %s)" % [str(bag), world.on_deck(world.player_node(1).global_position)])

		"shop":
			var cost: int = Upgrades.next_cost("bag", 0)
			world.money = maxi(world.money, cost)
			var before: int = world.money
			world.request_buy("bag")
			if int(world.upgrades.get("bag", 0)) != 0:
				_finish(false, "bought something away from the dock")
				return
			# the shop's on the dock: pretend we're tied up for this one purchase
			var home: int = world.site
			world.site = Sites.DOCK
			world.request_buy("bag")
			world.site = home
			if int(world.upgrades.get("bag", 0)) != 1 or world.money != before - cost:
				_finish(false, "buying the bag upgrade failed (%s, $%d)" % [str(world.upgrades), world.money])
				return
			if world.bag_capacity() != int(Upgrades.value("bag", 1)):
				_finish(false, "bag upgrade didn't change capacity")
				return
			_log("bought %s, bag holds %d" % [Upgrades.tier_name("bag", 1), world.bag_capacity()])
			# hand the crew a drone swarm and check they bring finds home
			world.upgrades["drone"] = 4
			world._apply_upgrades()
			world.player_node(1).global_position = world.spawn_point(1)
			_money_before = world.finds_stashed
			_goto("drones")

		"drones":
			if world.drones.count() != 4:
				_finish(false, "expected 4 drones, have %d" % world.drones.count())
				return
			if world.finds_stashed >= _money_before + 3:
				_log("drones stashed %d finds" % (world.finds_stashed - _money_before))
				# a whale right at the water's edge, with our sailor shoving its tail
				world.whale.spawn(Vector3(0, 0, -79.4))
				world.whale.rotation.y = 0.0
				var me = world.player_node(1)
				me.global_position = world.whale.global_position + Vector3(0, 0.2, world.whale.LENGTH * 0.45 + 1.3 + 0.45)
				me.rotation.y = 0.0
				me.velocity = Vector3.ZERO
				_money_before = world.money
				_goto("whale")
			elif _phase_t > 40.0:
				_finish(false, "drones only stashed %d finds" % (world.finds_stashed - _money_before))

		"whale":
			if world.whales_saved == 1 and world.money > _money_before:
				_log("whale saved, +$%d" % (world.money - _money_before))
				# keep the flock from doing anything random while we test
				world.gulls._attack_cd = 999.0
				world.gulls._poop_cd = 999.0
				# drones paying in would muddle the money checks below
				world.upgrades["drone"] = 0
				world._apply_upgrades()
				_step = 0
				_goto("gulls")
			elif _phase_t > 15.0:
				_finish(false, "whale never got back to sea (z %.1f, pushers %d)" % [world.whale.global_position.z, world.whale.pushers])

		"gulls":
			var me = world.player_node(1)
			match _step:
				0:
					if world.gulls.total() == 0:
						_finish(false, "no gulls at low tide")
						return
					me.global_position = Vector3(8.0, 0.2, -20.0)
					me.velocity = Vector3.ZERO
					world.gull_peck(1, me.global_position + Vector3(0, 1.6, 0))
					world.gull_peck(1, me.global_position + Vector3(0, 1.6, 0))
					if int(world.health.get(1, 0)) != 60:
						_finish(false, "two pecks should leave 60 health, got %s" % str(world.health.get(1)))
						return
					world.gulls._add_drop(me.global_position + Vector3(0, 5.0, 0), Vector3.ZERO, 1)
					_step = 1
					_phase_t = 0.0
				1:
					me.global_position = Vector3(8.0, 0.2, -20.0)
					if int(world.health.get(1, 0)) == 55:
						_log("pecked twice and pooped on, health 55")
						me.global_position = Vector3(world.MEDKIT_POS.x, world.DECK_Y + 0.1, 0.9)
						me.rotation.y = 0.0
						me.velocity = Vector3.ZERO
						_money_before = world.money
						_step = 2
						_phase_t = 0.0
					elif _phase_t > 4.0:
						_finish(false, "gull dropping never landed (health %s)" % str(world.health.get(1)))
				2:
					if _phase_t > 0.3:
						_money_before = world.money
						world.request_interact()
						if int(world.health.get(1, 0)) != 100 or world.money != _money_before - world.MEDKIT_COST:
							_finish(false, "med kit didn't heal (health %s, $%d -> $%d)" % [str(world.health.get(1)), _money_before, world.money])
							return
						_log("med kit patched us up for $%d" % world.MEDKIT_COST)
						me.global_position = Vector3(8.0, 0.2, -20.0)
						for k in 5:
							world.gull_peck(1, me.global_position + Vector3(0, 1.6, 0))
						if not world.knocked.has(1) or not me.knocked:
							_finish(false, "five pecks should knock a sailor out")
							return
						_step = 3
						_phase_t = 0.0
				3:
					if not world.knocked.has(1):
						if int(world.health.get(1, 0)) != 100 or not world.on_deck(me.global_position) or me.knocked:
							_finish(false, "revive went wrong (health %s, on deck %s)" % [str(world.health.get(1)), str(world.on_deck(me.global_position))])
							return
						_log("knocked out and back on deck after %.1f s" % _phase_t)
						world.has_shotgun = true
						world.shells = world.SHELLS_START
						me.global_position = Vector3(world.RACK_POS.x + 0.3, world.DECK_Y + 0.1, 0.9)
						me.rotation.y = 0.0
						me.velocity = Vector3.ZERO
						_step = 4
						_phase_t = 0.0
					elif _phase_t > 8.0:
						_finish(false, "never got revived")
				4:
					if _phase_t > 0.3:
						world.request_interact()
						if world.gun_holder != 1:
							_finish(false, "couldn't take the shotgun off the rack")
							return
						var g: Dictionary = world.gulls._gulls[0]
						var origin: Vector3 = me.global_position + Vector3(0, 1.55, 0)
						g["mode"] = 0
						g["pos"] = origin + Vector3(3.0, 6.0, -12.0)
						g["center"] = g["pos"]
						g["radius"] = 0.01
						var alive_before: int = world.gulls.alive_count()
						world.request_shoot(origin, (g["pos"] - origin).normalized())
						# a spread can take a second gull flying through the same patch
						if world.gulls.alive_count() >= alive_before:
							_finish(false, "shot missed a sitting gull (%d alive)" % world.gulls.alive_count())
							return
						_log("took the shotgun and dropped a gull (%d left)" % world.gulls.alive_count())
						world.tide_time_left = 0.05
						_goto("flood")

		"sail":
			_sail_phase()

		"flood":
			if world.tide_state == "high":
				if world.finds.remaining() != 0:
					_finish(false, "finds left on the mud after the tide came in")
					return
				_log("tide %d done, back to high water" % world.tide_number)
				_step = 0
				_goto("sail")
			elif _phase_t > 15.0:
				_finish(false, "tide never came back (state %s)" % world.tide_state)


## Sail to another spot and back. Half-dug salvage left behind should be
## waiting when the barge comes home.
func _sail_phase() -> void:
	if world.sailing():
		# she should be riding the swell the whole way
		_sea_heave = maxf(_sea_heave, absf(world.attitude.x))
		_sea_pitch = maxf(_sea_pitch, absf(world.attitude.y))
		_sea_roll = maxf(_sea_roll, absf(world.attitude.z))
	match _step:
		0:
			var s0 = world.salvage[0]
			s0.set_kind("piano")
			s0.bury_at(Vector3(-9.0, 0, -3.5), 0.4)
			s0.preset_dig(0.33)
			if world.sail_block_reason() != "":
				_finish(false, "can't sail at high tide: %s" % world.sail_block_reason())
				return
			world.start_sail(1, "Somebody")
			if world.sailing():
				_finish(false, "sailed somewhere still locked")
				return
			world.hauls = maxi(world.hauls, int(Sites.get_site(1)["unlock"]))
			# the autopilot steers the real course; run the sea at 8x so the test stays quick
			world.sail_speed_mult = 8.0
			world.fuel = 5000.0  # plenty for three trips; refuelling is checked at the dock
			world.start_sail(1, "Autotest")
			if not world.sailing():
				_finish(false, "couldn't set sail for spot 1")
				return
			world.start_draining()
			if world.tide_state != "high":
				_finish(false, "rang the bell while under way")
				return
			_step = 1
			_phase_t = 0.0
		1:
			if not world.sailing():
				if world.site != 1 or world.scenery.site != 1:
					_finish(false, "arrived at the wrong spot (%d, scenery %d)" % [world.site, world.scenery.site])
					return
				var left: Array = world._site_salvage.get("0", [])
				if left.is_empty():
					_finish(false, "didn't remember the half-dug piano")
					return
				if world.boat_pos.distance_to(Sites.sea_pos(1)) > 0.5 or absf(world.boat_yaw) > 0.01:
					_finish(false, "anchored but not lined up on the anchorage")
					return
				_log("steered to %s in %.1f s, left %d pieces at home" % [Sites.site_name(1), _phase_t, left.size()])
				world.start_sail(0, "Autotest")
				_step = 2
				_phase_t = 0.0
			elif _phase_t > 45.0:
				_finish(false, "trip never ended (at %s, %.1f m/s)" % [world.boat_pos, world.boat_speed])
		2:
			if not world.sailing():
				var found := false
				for sv in world.salvage:
					if sv.active and sv.kind == "piano" and absf(sv.dig - 0.33) < 0.01:
						found = true
				if world.site != 0 or not found:
					_finish(false, "half-dug piano wasn't waiting at home (site %d)" % world.site)
					return
				_log("back home, half-dug piano still waiting")
				world.start_sail(Sites.DOCK, "Autotest")
				_step = 3
				_phase_t = 0.0
			elif _phase_t > 45.0:
				_finish(false, "trip home never ended (at %s)" % world.boat_pos)
		3:
			if not world.sailing() and _phase_t > 0.5:
				if not world.docked():
					_finish(false, "didn't end up at the dock")
					return
				# upgrades, the spares and shells, then the Town Projects plaques and the storm season sign
				var dock_tracks := Upgrades.TRACKS.filter(func(t: Dictionary) -> bool: return Upgrades.store_of(str(t["id"])) == "").size()
				if world._stands.size() != dock_tracks + world.STAND_EXTRAS.size() + Town.count() + 1:
					_finish(false, "shop has %d stands for %d upgrades, spares, shells and the town board" % [world._stands.size(), dock_tracks])
					return
				var bin_err := _check_rig_bin()
				if not bin_err.is_empty():
					_finish(false, bin_err)
					return
				var sea_err := _check_sea()
				if not sea_err.is_empty():
					_finish(false, sea_err)
					return
				if world.ramp_down:
					_finish(false, "ramp should be up after sailing")
					return
				world.fuel = 40.0
				world.money = maxi(world.money, 20000)
				var cash_before: int = world.money
				world._refuel("Autotest")
				if absf(world.fuel - world.fuel_max()) > 0.01 or world.money >= cash_before:
					_finish(false, "refuelling didn't fill the tank (%.1f of %.1f L)" % [world.fuel, world.fuel_max()])
					return
				_log("refuelled at the dock: %.0f L for $%d" % [world.fuel_max() - 40.0, cash_before - world.money])
				var cost: int = Upgrades.next_cost("luck", int(world.upgrades.get("luck", 0)))
				world.money = maxi(world.money, cost)
				var before: int = world.money
				world.request_buy("luck")
				if world.money != before - cost:
					_finish(false, "couldn't buy at the dock shop")
					return
				_log("tied up at the dock, %d stands in the shop, bought %s" % [world._stands.size(), Upgrades.tier_name("luck", int(world.upgrades["luck"]))])
				world.money = maxi(world.money, 200000)
				world.request_buy("excavator")
				if int(world.upgrades.get("excavator", 0)) != 0:
					_finish(false, "sold an excavator to a barge too small to carry it")
					return
				for tier in 2:
					world.money = maxi(world.money, Upgrades.next_cost("barge", int(world.upgrades.get("barge", 0))))
					world.request_buy("barge")
				if int(world.upgrades.get("barge", 0)) != 2 or not is_equal_approx(world.crane.boom_max, world.BOOM_BY_BARGE[2]):
					_finish(false, "bigger barge didn't fit (level %d, boom %.1f)" % [int(world.upgrades.get("barge", 0)), world.crane.boom_max])
					return
				var stern_z: float = world.BARGE_SIZE.z * 0.5 + world.deck_extra()
				if not world.on_deck(Vector3(0, world.DECK_Y + 0.1, stern_z - 1.0)) or not world._in_drop_zone(Vector3(0, world.DECK_Y + 1.0, stern_z - 3.0)):
					_finish(false, "bow extension isn't walkable or isn't a drop zone")
					return
				_log("barge extended to %.0f m, boom reaches %.0f m" % [stern_z + world.BARGE_SIZE.z * 0.5, world.crane.boom_max])
				var weather_err := _check_weather()
				if not weather_err.is_empty():
					_finish(false, weather_err)
					return
				var digger_err := _check_excavator()
				if not digger_err.is_empty():
					_finish(false, digger_err)
					return
				var city_err := _check_city()
				if not city_err.is_empty():
					_finish(false, city_err)
					return
				var town_err := _check_town()
				if not town_err.is_empty():
					_finish(false, town_err)
					return
				var shells_before: int = world.shells
				world.money = maxi(world.money, world.SHELL_COST)
				world.request_buy("shells")
				if world.shells <= shells_before:
					_finish(false, "couldn't buy shotgun shells at the dock")
					return
				# the whale, the hard way
				world.whale.spawn(Vector3(0, 0, -22))
				world.whale.toughness = 1
				world._kill_whale()
				var carcass_ok := false
				for sv in world.salvage:
					if sv.active and sv.kind == "whale" and not sv.buried:
						carcass_ok = true
				if not carcass_ok or world.whale.active:
					_finish(false, "whale didn't turn into cargo")
					return
				_log("bought shells (%d), and the whale can be landed as cargo" % world.shells)
				_step = 0
				_check_saving_and_settings()
			elif _phase_t > 45.0:
				_finish(false, "trip to the dock never ended")


## A thunderstorm makes the mud slow going and buried salvage stickier, and
## it all clears up again afterwards.
func _check_weather() -> String:
	var w = world.weather
	var s = world.salvage[0]
	var was_buried: bool = s.buried
	s.buried = true
	var dry: float = s.suction_kg()
	w.force(w.STORM, 1.0)
	var wet: float = s.suction_kg()
	var walk: float = w.walk_mult()
	w.force(w.CLEAR, 0.0)
	var after: float = s.suction_kg()
	s.buried = was_buried
	if dry > 0.0 and wet < dry * 1.5:
		return "storm didn't make the mud grip harder (%.0f -> %.0f kg)" % [dry, wet]
	if walk > 0.75:
		return "storm didn't slow anyone down on the mud (x%.2f)" % walk
	if not is_equal_approx(after, dry):
		return "mud stayed sticky after the storm cleared"
	_log("thunderstorm: suction %.0f -> %.0f kg, walking x%.2f on the mud" % [dry, wet, walk])
	return ""


## The far Saltmere spots stay shut until the crew has the tank and the pages,
## and every one-off landmark builds, can be rigged and fits on the deck.
func _check_city() -> String:
	var pages_before: Array = world.ledger.duplicate()
	var tank_before := int(world.upgrades.get("tank", 0))
	world.upgrades["tank"] = 0
	world.ledger = []
	world._sync_site_progress()
	if Sites.unlocked(5, 99) or Sites.unlocked(6, 99):
		return "Saltmere High Street or Bell Tower Deeps open without the tank and pages"
	world.upgrades["tank"] = 3
	world.ledger = range(1, 12)
	world._sync_site_progress()
	if not Sites.unlocked(5, 99) or not Sites.unlocked(6, 99):
		return "Saltmere sites still shut with the Ocean bunker, Heavy-lift deck and 11 pages (%s)" % Sites.gate_reason(6, 99)
	world.upgrades["tank"] = tank_before
	world.ledger = pages_before
	world._sync_site_progress()
	var probe = load("res://scripts/salvage.gd").new()
	world.add_child(probe)
	for k in ["clock", "statue", "vault", "bandstand", "bell"]:
		probe.set_kind(k)
		if probe.get_node_or_null("Model") == null or probe.points.size() != 4:
			return "landmark %s didn't build" % k
		if probe.slings_needed() > 4:
			return "landmark %s is too heavy for four slings (%d)" % [k, probe.slings_needed()]
		if Story.haul_page(5 if k != "bell" else 6, k, []) <= 0:
			return "landmark %s carries no Ledger page" % k
	probe.queue_free()
	_log("Saltmere sites gated by tank, deck and pages; 5 landmarks build and rig")
	return ""


## The Town Projects board takes money bit by bit, perks kick in, landmark
## projects wait for their landmark, and the bell rope starts the ending.
func _check_town() -> String:
	var cash: int = world.money
	world.money = 200000
	var full := Upgrades.next_cost("winch", int(world.upgrades.get("winch", 0)))
	for k in 3:
		world._fund_project("chandlery", 1)
	if not world.town_done("chandlery"):
		return "chandlery not done after funding (%s)" % str(world.town_funds)
	if full > 0 and world.shop_cost("winch", int(world.upgrades.get("winch", 0))) >= full:
		return "chandlery didn't knock anything off shop prices"
	for k in 8:
		world._fund_project("tower", 1)
	if world.town_done("tower"):
		return "bell tower finished without the bell"
	world.landmarks_landed.append("bell")
	if not world.town_done("tower"):
		return "bell tower not done with the bell home and paid for"
	world._apply_town()
	if world.scenery.town_bell_pivot() == null:
		return "no bell hanging in the quay's tower"
	var pages: Array = world.ledger.duplicate()
	world.ledger = range(1, Story.PAGE_COUNT + 1)
	world._ring_bell(1)
	if not world.saltmere_rung or not world.finale_playing():
		return "pulling the bell rope didn't start the ending"
	if world.captains_log().find("[x] Ring the Saltmere Bell") < 0:
		return "captain's log didn't tick off the bell"
	world._finale.queue_free()
	world._finale = null
	world.ledger = pages
	world.saltmere_rung = false
	world.landmarks_landed.erase("bell")
	world.town_funds = {}
	world._apply_town()
	world.money = cash
	_log("town projects funded, chandlery discount on, bell tower waits for the bell, rope plays the ending")
	return ""


## The swell, the floating barge and the crane's load chart: she moved on the
## sea on the way here without being thrown about, a load over the side lists
## her, and more counterweight both takes the list off and carries the full
## load further out.
func _check_sea() -> String:
	if _sea_heave < 0.01 or _sea_roll < 0.001 or _sea_pitch < 0.001:
		return "barge never moved on the swell under way (heave %.3f m, pitch %.4f, roll %.4f rad)" % [_sea_heave, _sea_pitch, _sea_roll]
	if _sea_roll > BargeMotion.ROLL_LIMIT or _sea_pitch > BargeMotion.PITCH_LIMIT or _sea_heave > BargeMotion.HEAVE_LIMIT:
		return "barge thrown about under way (heave %.2f m, pitch %.1f°, roll %.1f°)" % [_sea_heave, rad_to_deg(_sea_pitch), rad_to_deg(_sea_roll)]
	var here := Vector2(12.0, -30.0)
	if Waves.height(here, 100.0, 0.0) != 0.0 or absf(Waves.height(here, 100.0, 0.3)) > 0.3 \
			or is_equal_approx(Waves.height(here, 100.0, 0.3), Waves.height(here, 101.5, 0.3)):
		return "swell isn't a moving sea of the amplitude asked for"
	if Waves.shoaling(world.LOW_WATER) != 0.0 or Waves.shoaling(world.HIGH_WATER) < 0.999:
		return "swell should die on the mud and run full at high water"
	if Upgrades.max_level("counterweight") != 3:
		return "counterweight should come in three tiers"
	var crane = world.crane
	var was := [crane.counterweight, crane.yaw, crane.boom_length, crane.tension_kg]
	var cap: float = crane.capacity_kg
	var err := ""
	crane.set_counterweight(0)
	if not is_equal_approx(crane.rated_at(11.0), cap) or crane.rated_at(16.0) > cap * 0.8:
		err = "load chart: full load at 11 m and well under it at 16 m, got %.0f and %.0f of %.0f kg" % [crane.rated_at(11.0), crane.rated_at(16.0), cap]
	crane.set_counterweight(3)
	if err.is_empty() and not is_equal_approx(crane.rated_at(12.0), cap):
		err = "heaviest counterweight should carry the full load at 12 m (%.0f of %.0f kg)" % [crane.rated_at(12.0), cap]
	# two tonnes hung nine metres out over the side, on a flat sea
	crane.yaw = PI / 2
	crane.boom_length = 9.0
	crane._apply_turret()
	crane.tension_kg = 2000.0
	var lists: Array[float] = []
	for tier in [0, 3]:
		crane.set_counterweight(tier)
		var m := BargeMotion.new()
		for i in 1800:
			m.step(1.0 / 60.0, 16.0, Vector2.ZERO, 0.0, 0.0, 0.0, crane.heel_loads())
		lists.append(absf(rad_to_deg(m.roll)))
	crane.set_counterweight(int(was[0]))
	crane.yaw = was[1]
	crane.boom_length = was[2]
	crane.tension_kg = was[3]
	crane._apply_turret()
	if not err.is_empty():
		return err
	if lists[0] < 1.0 or lists[0] > 4.0:
		return "2 t over the side should list her a visible couple of degrees, got %.2f°" % lists[0]
	if lists[1] > lists[0] - 0.5:
		return "heaviest counterweight should take the list off (%.2f° against %.2f°)" % [lists[1], lists[0]]
	_log("rode the swell under way (heave %.2f m, pitch %.1f°, roll %.1f°); 2 t over the side lists her %.1f°, %.1f° with the heaviest counterweight" % [
		_sea_heave, rad_to_deg(_sea_pitch), rad_to_deg(_sea_roll), lists[0], lists[1]])
	return ""


## Stocks the rigging bin at the dock, then fits a spare sling out of it as if
## one had snapped. Leaves the crew's gear and money as it found them.
func _check_rig_bin() -> String:
	var cash: int = world.money
	var rig_before: int = int(world.upgrades.get("rig", 0))
	var bin_before: int = int(world.upgrades.get("bin", 0))
	var crane_before: int = int(world.upgrades.get("crane", 0))
	world.upgrades["rig"] = 1
	world.upgrades["bin"] = 0
	world.upgrades["crane"] = 0
	world.broken_slings = 0
	world.spare_slings = 0
	world.spare_cables = 0
	world._apply_upgrades()
	var room: int = world.bin_capacity()
	var fits: int = room / world.spare_sling_size()
	var price: int = world.spare_cost("spare_sling")
	world.money = price * (fits + 1) + world.spare_cost("spare_cable")
	for i in fits + 1:
		world.request_buy("spare_sling")
	var why := ""
	if world.spare_slings != fits or world.money != price + world.spare_cost("spare_cable"):
		why = "bin with %d spaces took %d spare slings ($%d left)" % [room, world.spare_slings, world.money]
	world.request_buy("spare_cable")
	if why.is_empty() and world.spare_cables != 0:
		why = "a cable reel went into a full bin"
	world.spare_slings = 0
	world.request_buy("spare_cable")
	if why.is_empty() and (world.spare_cables != 1 or world.bin_load() != world.spare_cable_size()):
		why = "couldn't buy a spare cable reel for an empty bin"
	world.spare_cables = 0
	world.spare_slings = 1
	world.broken_slings = 1
	world._apply_upgrades()
	var short: int = world.crane.max_slings
	var fitted: bool = world.use_bin(1)
	if why.is_empty() and (not fitted or world.broken_slings != 0 or world.spare_slings != 0 or world.crane.max_slings != short + 1):
		why = "spare sling from the bin didn't go on (%d broken, %d spare, %d slings)" % [world.broken_slings, world.spare_slings, world.crane.max_slings]
	if why.is_empty() and world.use_bin(1):
		why = "an empty bin fitted something"
	world.upgrades["rig"] = rig_before
	world.upgrades["bin"] = bin_before
	world.upgrades["crane"] = crane_before
	world.broken_slings = 0
	world.spare_slings = 0
	world.spare_cables = 0
	world._apply_upgrades()
	world.money = cash
	if why.is_empty():
		_log("rigging bin: %d spaces, spares bought at $%d, spare sling fitted" % [room, price])
	return why


## Buys the mini excavator on the heavy-lift deck, drives it off the bow
## ramp onto the mud (as if at low tide) and runs one scoop.
func _check_excavator() -> String:
	world.money = maxi(world.money, Upgrades.next_cost("excavator", 0))
	world.request_buy("excavator")
	var ex = world.excavator
	if not ex.owned:
		return "couldn't buy the excavator once the heavy-lift deck was on"
	if not ex.on_deck(ex.position):
		return "excavator isn't parked on the deck (%s)" % str(ex.position)
	ex.operator_id = 1
	ex.set_operator_input(Vector2(0, 1))
	for i in 600:
		ex.server_step(1.0 / 60.0, true)
	var off_ramp: bool = ex.position.y < 0.2 and ex.position.z > ex.deck_max_z + ex.RAMP_LEN - 0.5
	var z_after: float = ex.position.z
	ex.set_operator_input(Vector2(0, 0))
	ex.start_scoop()
	var bit := false
	for i in 120:
		ex.server_step(1.0 / 60.0, true)
		if ex.scoop_bites():
			bit = true
	ex.operator_id = 0
	ex.park()
	if not off_ramp:
		return "excavator didn't make it down the bow ramp (ended at z %.1f)" % z_after
	if not bit:
		return "excavator scoop never bit"
	_log("mini excavator bought, drove off the bow ramp to z %.1f and scooped" % z_after)
	return ""


## The crew lobby rules: everyone picks, picks are unique, and nobody sails
## without a peg leg aboard. Pokes the roster directly (no syncing) and puts
## it back afterwards.
func _check_crew_law() -> String:
	if not Crew.has_peg(Net.my_character()):
		return "solo host wasn't handed a peg-legged sailor (got %d)" % Net.my_character()
	if not Net.crew_ready:
		return "command-line host didn't skip the crew lobby"
	if not Net.start_problem().is_empty():
		return "crew law complained about a legal crew: " + Net.start_problem()
	var saved: Dictionary = Net.roster.duplicate(true)
	Net.roster[99] = {"name": "Ghost", "color": Color.WHITE, "char": -1}
	var why := ""
	if not Net.start_problem().begins_with("Waiting on Ghost"):
		why = "unpicked sailor didn't hold up the voyage: " + Net.start_problem()
	Net.roster[1]["char"] = 1
	Net.roster[99]["char"] = 2
	if why.is_empty() and not Net.start_problem().begins_with("It's the law"):
		why = "a crew with no peg leg was allowed to sail: " + Net.start_problem()
	var next := Net._auto_char()
	if why.is_empty() and not Crew.has_peg(next):
		why = "auto-pick didn't hand out a peg leg to a crew without one (gave %d)" % next
	if why.is_empty() and Net.holder_of(2) != 99:
		why = "holder_of lost track of who's who"
	Net.roster = saved
	var bare := Cosmetics.clean({"hat": 8, "pet": 1, "face": 1}, {"hauls": 0})
	if why.is_empty() and (bare["hat"] != -1 or bare["pet"] != 0 or bare["face"] != 0):
		why = "unearned cosmetics got past the sea chest: %s" % str(bare)
	var dressed := Cosmetics.clean({"hat": 8, "pet": 1, "face": 1}, {"hauls": 25, "curios": 6, "tides": 2})
	if why.is_empty() and (dressed["hat"] != 8 or dressed["pet"] != 1 or dressed["face"] != 1):
		why = "earned cosmetics were taken off: %s" % str(dressed)
	if why.is_empty():
		_log("crew law holds: %s is the peg leg, no peg leg means no voyage" % Crew.display(Net.my_character()))
	return why


func _check_saving_and_settings() -> void:
	# save round trip
	var id: String = Saves.create("Autotest Barge")
	if id.is_empty():
		_finish(false, "couldn't create a save")
		return
	Saves.current_id = id
	world.save_now(false)
	var data: Dictionary = Saves.read(id)
	Saves.delete(id)
	if data.is_empty():
		_finish(false, "save file came back empty")
		return
	var w: Dictionary = data.get("world", {})
	var meta: Dictionary = data.get("meta", {})
	var saved_upgrades: Dictionary = w.get("upgrades", {})
	if int(w.get("whales_saved", -1)) != 1:
		_finish(false, "save lost the whale")
		return
	if int(w.get("finds_stashed", -1)) != world.finds_stashed:
		_finish(false, "save lost the finds crate count")
		return
	if int(saved_upgrades.get("bag", 0)) != 1 or int(w.get("tide_number", -1)) != world.tide_number:
		_finish(false, "save lost upgrades or tide count: %s" % str(w))
		return
	if int(w.get("money", -1)) != world.money or int(meta.get("hauls", -1)) != world.hauls:
		_finish(false, "save mismatch: %s" % str(data))
		return
	if str(meta.get("name", "")) != "Autotest Barge":
		_finish(false, "save lost its name")
		return
	_log("save round trip ok ($%d, %d hauls)" % [world.money, world.hauls])

	# language filter
	Settings.set_value("gameplay", "language", Settings.Language.CLEAN)
	var clean: String = Settings.filter_salty("Bloody hell, she's stuck!")
	Settings.set_value("gameplay", "language", Settings.Language.BLEEPED)
	var bleeped: String = Settings.filter_salty("Bloody hell, she's stuck!")
	Settings.set_value("gameplay", "language", Settings.Language.SALTY)
	if clean != "Flippin' heck, she's stuck!" or "Bloody" in bleeped or "hell" in bleeped:
		_finish(false, "language filter wrong: '%s' / '%s'" % [clean, bleeped])
		return
	_log("language filter ok: '%s' / '%s'" % [clean, bleeped])
	_finish(true, "tide, lift, payout, finds, shop, save and settings all good")
