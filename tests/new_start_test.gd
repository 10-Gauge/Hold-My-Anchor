extends Node
## Headless check of a brand-new crew's first steps: on foot on the quay with
## no boat, odd jobs pay for the dinghy, she sails to Mudlark Bay on her
## little tank, settles on the mud at low tide, and comes home.
##
## Run with:  godot --headless --path . -- --host --newstart

const TIMEOUT_S := 160.0

var world: Node
var _t := 0.0
var _phase_t := 0.0
var _phase := "wait"
var _job := 0
var _money := 0


func _log(msg: String) -> void:
	print("[newstart %5.1fs] %s" % [_t, msg])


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
	var me: Node3D = world.player_node(1)
	match _phase:
		"wait":
			if _phase_t < 3.0 or me == null:
				return
			if world.vessel != world.VESSEL_NONE or not world.docked():
				_finish(false, "new game didn't start on foot at the dock (boat %d, site %d)" % [world.vessel, world.site])
				return
			if world.money != 0:
				_finish(false, "new crew started with money ($%d)" % world.money)
				return
			if world.finds.remaining() < 10:
				_finish(false, "no odd jobs on the quay (%d)" % world.finds.remaining())
				return
			if absf(me.global_position.y - world.DECK_Y) > 0.4:
				_finish(false, "sailor isn't standing on the quay (y %.2f)" % me.global_position.y)
				return
			if world.on_deck(me.global_position):
				_finish(false, "on deck with no boat")
				return
			if Upgrades.locked_reason("crane", world.upgrades).is_empty():
				_finish(false, "crane upgrades on sale with no barge")
				return
			_log("on foot at the dock with %d jobs about" % world.finds.remaining())
			_goto("jobs")
		"jobs":
			# carry everything to the fish barrow, one armful at a time
			var bag: Array = world._bags.get(1, [0, 0])
			if int(bag[0]) >= world.bag_capacity() or (world.finds.remaining() == 0 and int(bag[0]) > 0):
				me.global_position = world.STASH_POS + Vector3(-1.0, 0.1, 0)
				me.velocity = Vector3.ZERO
				return
			if world.money >= world.DINGHY_GOAL:
				_log("odd jobs paid $%d" % world.money)
				_goto("buy")
				return
			if world.finds.remaining() == 0:
				if _phase_t > 40.0:
					_finish(false, "odd jobs only paid $%d" % world.money)
				return
			var i: int = world.finds.nearest(me.global_position, 200.0)
			if i < 0:
				return
			var p: Vector3 = world.finds.position_of(i)
			me.global_position = p + Vector3(0.3, 0.1, 0)
			me.velocity = Vector3.ZERO
			world.request_pick(i)
		"buy":
			world.request_buy("boat")
			if world.vessel != world.VESSEL_DINGHY:
				_finish(false, "couldn't buy the dinghy with $%d" % world.money)
				return
			if world.fuel < world.fuel_max() - 0.5:
				_finish(false, "dinghy wasn't fuelled (%.1f of %.1f L)" % [world.fuel, world.fuel_max()])
				return
			me.global_position = world.spawn_point(1)
			me.velocity = Vector3.ZERO
			_goto("aboard")
		"aboard":
			if _phase_t < 2.0:
				return
			if not world.on_deck(me.global_position):
				_finish(false, "sailor fell out of the dinghy at %s" % str(me.global_position))
				return
			if Sites.unlocked(1, 99):
				_finish(false, "Bonehulk Shoal open to a dinghy")
				return
			world.sail_speed_mult = 8.0
			world.start_sail(0, "Autotest")
			_log("cast off in the dinghy with %.0f L" % world.fuel)
			_goto("sail")
		"sail":
			if not world.sailing() and world.site == 0:
				_log("reached Mudlark Bay with %.1f L left" % world.fuel)
				if world.fuel <= 0.0:
					_finish(false, "ran dry on the way out")
					return
				me.global_position = world.spawn_point(1)
				me.velocity = Vector3.ZERO
				world.start_draining()
				_goto("drain")
			elif _phase_t > 60.0:
				_finish(false, "never got to Mudlark Bay (fuel %.1f)" % world.fuel)
		"drain":
			if world.tide_state == "low" and _phase_t > 2.0:
				var floor_y: float = world.seabed_frame().origin.y
				var keel: float = world._float_line() - float(world.VESSELS[1]["draft"])
				if absf(floor_y - keel) > 0.1:
					_finish(false, "mud isn't under her keel at low tide (mud %.2f, keel %.2f)" % [floor_y, keel])
					return
				if not world.on_deck(me.global_position):
					_finish(false, "sailor fell out when she grounded at %s" % str(me.global_position))
					return
				_log("aground on the mud, keel at %.2f" % keel)
				_goto("dev")
			elif _phase_t > 30.0:
				_finish(false, "tide never went out (%s)" % world.tide_state)
		"dev":
			# the playtest panel's buttons: every boat, every spot
			if _phase_t < 0.5:
				return
			match _job:
				0:
					world.dev_set_boat(world.VESSEL_FISHING)
				1:
					world.dev_go_to(1)
				2:
					if world.site != 1 or world.vessel != world.VESSEL_FISHING:
						_finish(false, "dev jump went wrong (site %d, boat %d)" % [world.site, world.vessel])
						return
					var crane = world.crane
					if crane.picker_tip == null or crane.process_mode == Node.PROCESS_MODE_DISABLED:
						_finish(false, "fishing boat has no working cherry picker")
						return
					var tip: Vector3 = crane.tip_global()
					if tip.z > float(world.VESSELS[2]["z0"]) - 0.3:
						_finish(false, "picker tip isn't out over the stern (z %.2f)" % tip.z)
						return
					# a bike on the hook, carried home dangling
					var s = world.salvage[world.salvage.size() - 1]
					s.set_active(true)
					s.set_kind("bike")
					s.buried = false
					s.freeze = false
					s.global_position = tip - Vector3(0, 2.0, 0)
					crane.attach(s)
					_money = world.money
					world.start_sail(Sites.DOCK, "Autotest")
				3:
					if world.sailing():
						_phase_t = 0.0
						return
					if _phase_t < 3.0:
						return
					if world.money <= _money:
						_finish(false, "bike on the picker wasn't sold at the dock ($%d)" % world.money)
						return
					_log("picker load sold at the dock: +$%d" % (world.money - _money))
					world.dev_set_track("barge", 2)
				4:
					if world.vessel != world.VESSEL_BARGE or int(world.upgrades.get("barge", 0)) != 2:
						_finish(false, "dev barge size didn't take (boat %d)" % world.vessel)
						return
					world.dev_max_upgrades()
				5:
					world.dev_set_boat(world.VESSEL_DINGHY)
					world.dev_go_to(Sites.DOCK)
				6:
					if not world.docked() or world.vessel != world.VESSEL_DINGHY:
						_finish(false, "dev trip home went wrong")
						return
					_finish(true, "on foot -> odd jobs -> dinghy -> Mudlark Bay -> low tide; dev panel boats and jumps")
					return
			_job += 1
			_phase_t = 0.0
