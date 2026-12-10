extends Node
## Headless end-to-end check of the core loop, run on the host:
## dig the car out, clip on, haul it free, swing it over the deck, lower it,
## unclip, and confirm the haul pays out.
##
## Run with:  godot --headless --path . -- --host --autotest

const TIMEOUT_S := 90.0

var world: Node
var _t := 0.0
var _phase_t := 0.0
var _phase := "wait"
var _rest_t := 0.0
var _money_before := 0


func _log(msg: String) -> void:
	print("[autotest %5.1fs] %s" % [_t, msg])


func _finish(ok: bool, msg: String) -> void:
	_log(("PASS: " if ok else "FAIL: ") + msg)
	set_physics_process(false)
	get_tree().quit(0 if ok else 1)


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
	var car = world.car

	match _phase:
		"wait":
			if _phase_t > 0.5:
				# stand the host's sailor next to the car so the dig range check passes
				world.player_node(1).global_position = car.global_position + Vector3(2.6, 0.6, 0)
				_goto("dig")

		"dig":
			# two sailors' worth of shovelling
			world.request_dig()
			if not car.buried:
				_finish(false, "car came loose from digging alone")
			elif car.dig >= 0.9:
				if not car.tow_ring_exposed():
					_finish(false, "tow ring still hidden at 90% dug")
					return
				_goto("clip")
			# bypass the per-player cooldown so the test doesn't take forever
			world._last_dig_ms.clear()

		"clip":
			# swing the boom and pay out rope so the hook hangs right over
			# the ring, then "walk" it the last bit like a spotter would
			var ring: Vector3 = car.attach_point_global()
			var base: Vector3 = crane.global_position
			var flat := Vector3(ring.x - base.x, 0, ring.z - base.z)
			crane.yaw = atan2(-flat.x, -flat.z)
			crane.boom_length = clampf(flat.length(), 4.0, 12.0)
			crane.rope_length = crane.tip_global().y - ring.y - 0.3
			crane.hook.global_position = ring
			crane.hook.linear_velocity = Vector3.ZERO
			crane.attach(car)
			crane.operator_id = 1
			_goto("haul")

		"haul":
			crane.set_operator_input(Vector3(0, 0, 1))
			if car.buried and _phase_t > 15.0:
				_finish(false, "winch never broke the suction (tension %.0f kg, needs %.0f kg)" % [crane.tension_kg, car.required_pull_kg()])
			elif not car.buried and car.global_position.y > 4.0:
				_log("car is up, %.1f m in the air" % car.global_position.y)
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
			if world.money - _money_before >= 600:
				_log("car hauled aboard, money = $%d" % world.money)
				_check_saving_and_settings()
			elif _phase_t > 10.0:
				_finish(false, "no payout; car at %s, buried=%s" % [str(car.global_position), car.buried])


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
	_finish(true, "lift, payout, save and settings all good")
