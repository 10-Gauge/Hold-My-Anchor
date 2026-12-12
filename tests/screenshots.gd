extends Node
## Takes a set of screenshots from fixed camera spots, for checking how the
## game looks without sitting at a PC. Run with a real renderer:
##
##   godot --path . --resolution 1600x900 -- --shots=shots
##
## Writes PNGs into the given folder (relative to the project, or absolute).

const PlayerScript := preload("res://scripts/player.gd")
const FindsScript := preload("res://scripts/finds.gd")

## name, camera position, look-at target
const SPOTS := [
	["overview", Vector3(24, 13, 16), Vector3(0, 1.5, -4)],
	["dig_site", Vector3(7.5, 2.6, -8.5), Vector3(1.5, 0.6, -14)],
	["deck", Vector3(-3.5, 4.6, 9.5), Vector3(0, 3.5, -6)],
	["crane_cab", Vector3(1.3, 4.3, -4.6), Vector3(1.5, 1.0, -14)],
	["harbor", Vector3(6, 5, 14), Vector3(-30, 6, 60)],
	["low_angle", Vector3(-9, 0.6, -18), Vector3(0, 3.5, -4)],
	["sea_chest", Vector3(1.5, 3.4, 2.0), Vector3(3.95, 2.45, 3.5)],
]

var out_dir := "shots"
var main: Node


func _ready() -> void:
	main = get_parent()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			out_dir = arg.trim_prefix("--shots=")
	if not out_dir.is_absolute_path():
		out_dir = ProjectSettings.globalize_path("res://").path_join(out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _capture(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join(shot_name + ".png")
	var err := img.save_png(path)
	print("screenshot %s -> %s (%s)" % [shot_name, path, "ok" if err == OK else "error %d" % err])


func _run() -> void:
	await _wait(1.5)
	await _capture("00_title")
	if "--title-status" in OS.get_cmdline_user_args():
		(main.get("title") as Control).call("set_status", "Back on dry land.")
		await _wait(0.5)
		await _capture("00_title_status")
		get_tree().quit(0)
		return
	for arg in OS.get_cmdline_user_args():
		if arg == "--clips" or arg.begins_with("--clips="):
			var clips: Node = load("res://tests/clips.gd").new()
			add_child(clips)
			await clips.run(self)
			return
	if "--walk" in OS.get_cmdline_user_args():
		await _walk_only()
		return
	if "--strain" in OS.get_cmdline_user_args():
		await _strain_only()
		return
	if "--city" in OS.get_cmdline_user_args():
		await _city_only()
		return
	if "--payday" in OS.get_cmdline_user_args():
		await _payday_only()
		return
	if "--crew" in OS.get_cmdline_user_args():
		await _crew_only()
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sea"):
			await _sea_only(arg.trim_prefix("--sea").trim_prefix("="))
			return
	var loading: Control = load("res://scripts/ui/loading_screen.gd").new()
	main.get("ui_layer").add_child(loading)
	loading.set("progress", 0.6)
	await _wait(1.2)
	await _capture("00c_loading")
	loading.queue_free()
	var title_ui: Control = main.get("title")
	title_ui.visible = false
	main.get("title_scene").call("play_intro")
	await _wait(2.2)
	await _capture("00d_intro_sea")
	await _wait(3.8)
	await _capture("00e_intro_lowering")
	await _wait(2.6)
	await _capture("00f_intro_landed")
	await _wait(4.0)
	title_ui.visible = true

	main.call("_start_host")
	await _wait(2.0)
	var world: Node = main.get("world")
	if world == null:
		print("screenshot: world never started")
		get_tree().quit(1)
		return

	await _crew_lobby(world)
	await _finds_sheet()

	# high tide first: the barge afloat, waiting for someone to ring the bell
	var cam0 := Camera3D.new()
	cam0.fov = 60
	world.add_child(cam0)
	cam0.global_position = Vector3(24, 13, 16)
	cam0.look_at(Vector3(0, 1.5, -4), Vector3.UP)
	cam0.make_current()
	await _wait(1.0)
	await _capture("00b_high_tide")
	cam0.queue_free()
	await _rope_over_side_shot(world)
	await _edge_buoys_shot(world)

	_stage(world)
	await _wait(2.0)
	await _capture("01_first_person")
	# the local sailor is drawn for first person only (no head), so keep it
	# out of the third-person shots
	var me_hide = world.local_player()
	if me_hide != null:
		me_hide.visible = false

	var cam := Camera3D.new()
	cam.fov = 60
	world.add_child(cam)
	var i := 2
	# first person with the spade: a trench dug down the car's side by hand,
	# then the swing itself (raised, blade biting, clod flung)
	var digger = world.local_player()
	if digger != null and digger.camera != null:
		var dcar = world.salvage[0]
		digger.visible = true
		world.gun_holder = 0
		for n in 60:
			var along := -1.6 + float(n % 12) * 0.3
			var out := 1.15 + float(n / 12) * 0.12
			var spot: Vector3 = dcar.to_global(Vector3(out, 0, along)) * Vector3(1, 0, 1)
			digger.global_position = spot + Vector3(1.4, 0.4, 0)
			world.request_dig(spot)
			world._last_dig_ms.clear()
		await _wait(0.3)
		cam.global_position = dcar.to_global(Vector3(5.5, 3.2, 3.5))
		cam.look_at(dcar.to_global(Vector3(0.6, -0.4, 0.0)), Vector3.UP)
		cam.make_current()
		await _wait(0.4)
		await _capture("01b_hand_dug_trench")
		var stand: Vector3 = dcar.to_global(Vector3(2.4, 0.0, -2.6))
		stand.y = world.dig_field().height_at(stand) + 0.05
		digger.global_position = stand
		digger.velocity = Vector3.ZERO
		var target: Vector3 = dcar.to_global(Vector3(1.2, 0.0, -1.2))
		digger.look_at(Vector3(target.x, digger.global_position.y, target.z), Vector3.UP)
		digger.camera.rotation.x = -0.55
		digger.camera.make_current()
		await _wait(0.5)
		await _capture("01c_fp_spade_rest")
		var aim: Vector3 = digger._dig_target()
		digger._dig_aim = aim
		digger._view.swing(aim)
		await _wait(ShovelView.SWING_TIME * 0.17)
		await _capture("01d_fp_spade_raised")
		await _wait(ShovelView.SWING_TIME * 0.14)
		await _capture("01e_fp_spade_bite")
		await _wait(ShovelView.SWING_TIME * 0.3)
		await _capture("01f_fp_spade_lift")
		await _wait(0.5)
		digger.visible = false
		cam.make_current()

	for spot in SPOTS:
		cam.global_position = spot[1]
		cam.look_at(spot[2], Vector3.UP)
		cam.make_current()
		await _wait(0.8)
		await _capture("%02d_%s" % [i, spot[0]])
		i += 1

	# every playable sailor lined up on deck, for checking faces
	for k in Crew.count():
		var p = PlayerScript.new()
		p.name = "LineUp%d" % k
		p.peer_id = 910 + k * 3
		p.display_name = Crew.display(k)
		p.character = k
		# every other sailor dressed from the sea chest
		p.look = [{"hat": 0}, {"hat": 3}, {"hat": 2}, {"hat": 3, "pet": 1}, {"hat": 7}, {"hat": 8, "pet": 2}, {"hat": 0}, {"hat": 1, "face": 2}][k]
		p.world = world
		p.set_multiplayer_authority(910 + k * 3)
		p.position = Vector3(-3.3 + k * 0.95, 2.0, 3.0)
		p.rotation.y = (k - 3.5) * -0.08
		world.players_root.add_child(p)
	cam.fov = 50
	cam.global_position = Vector3(0.0, 3.45, -2.4)
	cam.look_at(Vector3(0.0, 2.95, 3.0), Vector3.UP)
	await _wait(1.0)
	await _capture("%02d_crew" % i)
	i += 1
	cam.global_position = Vector3(3.4, 3.2, -0.6)
	cam.look_at(Vector3(-0.6, 2.9, 3.0), Vector3.UP)
	await _wait(0.6)
	await _capture("%02d_crew_side" % i)
	i += 1
	cam.global_position = Vector3(0.0, 3.4, 6.6)
	cam.look_at(Vector3(0.0, 2.85, 3.0), Vector3.UP)
	await _wait(0.6)
	await _capture("%02d_crew_back" % i)
	i += 1

	# the stern: junk heap and finds crate, with drones out working
	world.hauls = 9
	world.finds_stashed = 90
	world.stash_crate.set_total(90)
	world.upgrades["drone"] = 4
	world._apply_upgrades()
	await _wait(3.0)
	cam.global_position = Vector3(7.5, 6.5, 11.0)
	cam.look_at(Vector3(1.0, 2.5, 3.0), Vector3.UP)
	await _wait(0.6)
	await _capture("%02d_stern_heap" % i)
	i += 1
	cam.global_position = Vector3(6.5, 3.6, -0.5)
	cam.look_at(Vector3(3.9, 2.4, -2.5), Vector3.UP)
	await _wait(0.4)
	await _capture("%02d_finds_crate" % i)
	i += 1
	var d0 = world.drones._drones[0]["node"]
	for d in world.drones._drones:
		var n: Node3D = d["node"]
		if Vector2(n.global_position.x, n.global_position.z).length() > Vector2(d0.global_position.x, d0.global_position.z).length():
			d0 = n
	var away: Vector3 = d0.global_position - Vector3(0, d0.global_position.y, 0)
	away = away.normalized() if away.length() > 0.1 else Vector3(1, 0, 0)
	cam.global_position = d0.global_position + away * 2.6 + Vector3(0, 2.4, 0)
	cam.look_at(d0.global_position, Vector3.UP)
	await _wait(0.1)
	await _capture("%02d_drone" % i)
	i += 1

	# a stranded whale with the crew shoving it
	world.whale.spawn(Vector3(-14.0, 0, -30.0))
	world.whale.rotation.y = 0.3
	world.whale.wetness = 0.4
	for k in 3:
		var w = PlayerScript.new()
		w.name = "Pusher%d" % k
		w.peer_id = 950 + k * 5
		w.display_name = ["Gus", "Mags", "Old Pete"][k]
		w.crew_color = [Color(0.85, 0.2, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.65, 0.15)][k]
		w.world = world
		w.character = [4, 3, 0][k]
		w.set_multiplayer_authority(950 + k * 5)
		world.players_root.add_child(w)
		var spot: Vector3 = world.whale.to_global([Vector3(1.05, 0, 1.0), Vector3(0.8, 0, 2.2), Vector3(0.0, 0, 5.5)][k])
		w.global_position = Vector3(spot.x, 0.0, spot.z)
		w.look_at(Vector3(world.whale.global_position.x, 0.0, world.whale.global_position.z), Vector3.UP)
	cam.global_position = world.whale.to_global(Vector3(8.5, 3.2, -1.5))
	cam.look_at(world.whale.to_global(Vector3(0, 0.9, 0.3)), Vector3.UP)
	await _wait(1.0)
	await _capture("%02d_whale" % i)
	i += 1

	# gulls on the attack, critters underfoot, and a fresh splat on the "lens"
	world.gulls._attack_cd = 999.0
	world.gulls._poop_cd = 999.0
	var victim: Node3D = world.players_root.get_node("Pusher1")
	for k in mini(3, world.gulls._gulls.size()):
		var g: Dictionary = world.gulls._gulls[k]
		g["mode"] = 99  # parked for the photo
		g["pos"] = world.whale.to_global(Vector3(1.2 + k * 1.3, 3.3 + k * 0.6, 2.0 + k * 1.1))
		g["net_pos"] = g["pos"]
		var gn: Node3D = g["node"]
		gn.position = g["pos"]
		gn.look_at(victim.global_position + Vector3(0, 1.6, 0), Vector3.UP)
	var critters: Node = world.get_node("Critters")
	for k in 4:
		var crab: Node3D = critters._crabs[k][0]
		crab.position = world.whale.to_global(Vector3(4.2 + k * 0.7, 0, 3.6 + (k % 2) * 0.9))
		crab.position.y = 0.0
		critters._crabs[k][2] = 30.0
		critters._crabs[k][1] = Vector3.ZERO
	for k in 2:
		var star: Node3D = critters._stars[k][0]
		star.position = world.whale.to_global(Vector3(4.6 + k * 0.7, 0, 4.2 - k * 0.5))
		star.position.y = 0.02
	var clam: Node3D = critters._clams[0][0]
	clam.position = world.whale.to_global(Vector3(3.9, 0, 4.4))
	clam.position.y = 0.0
	world.health[1] = 45
	world.health[955] = 35  # Mags has had a rough tide
	world.health[960] = 80
	world.hud.splat()
	cam.global_position = world.whale.to_global(Vector3(8.6, 1.7, 7.4))
	cam.look_at(world.whale.to_global(Vector3(1.8, 1.6, 2.2)), Vector3.UP)
	await _wait(0.5)
	await _capture("%02d_gulls" % i)
	i += 1

	# the shotgun on its rack and the first-aid box on the wheelhouse
	world.hud._splats._blobs.clear()
	world.has_shotgun = true
	world.gun_holder = 0
	world.health[1] = 100
	cam.global_position = Vector3(-2.6, world.DECK_Y + 1.5, 2.9)
	cam.look_at(Vector3(-2.8, world.DECK_Y + 0.85, 0.0), Vector3.UP)
	await _wait(0.5)
	await _capture("%02d_rack_and_medkit" % i)
	i += 1

	# first person with the shotgun, out on the flats
	var me = world.local_player()
	if me != null and me.camera != null:
		world.gun_holder = 1
		me.visible = true
		world.hud.splat()
		me.global_position = world.whale.to_global(Vector3(7.0, 0.2, 6.5))
		me.look_at(Vector3(world.whale.global_position.x, me.global_position.y, world.whale.global_position.z), Vector3.UP)
		me.camera.rotation.x = 0.25
		me.camera.make_current()
		await _wait(0.6)
		await _capture("%02d_shotgun" % i)
		i += 1
		world.gun_holder = 0
		cam.make_current()

	# rigging: the car hung off one tow ring, then rigged properly with the
	# four-leg bridle and spreader bar
	world.hud._splats._blobs.clear()
	var crane = world.crane
	var car = world.salvage[0]
	car.preset_dig(1.0)
	car.rigged = [2]
	world.rig_slip = false
	crane.attach(car)
	car.break_free()
	crane.rope_length = crane.tip_global().y - car.hook_position_global().y - 2.2
	await _wait(4.5)
	var look: Vector3 = car.global_position
	# the car sits down in its hole, so look from up on the mud, not from under it
	cam.global_position = look + Vector3(7.5, 2.8, 2.5)
	cam.look_at(look + Vector3(0, 0.6, 0), Vector3.UP)
	await _wait(0.2)
	await _capture("%02d_rig_one_end" % i)
	i += 1
	world.upgrades["rig"] = 3
	world._apply_upgrades()
	car.rigged = [0, 1, 2, 3]
	car.refresh_visuals()
	crane.rope_length = crane.tip_global().y - car.hook_position_global().y - 1.6
	await _wait(4.5)
	look = car.global_position
	cam.global_position = look + Vector3(7.0, 1.6, 3.0)
	cam.look_at(look + Vector3(0, 1.0, 0), Vector3.UP)
	await _wait(0.2)
	await _capture("%02d_rig_spreader" % i)
	i += 1

	# bigger barge: the heavy-lift stern deck with a bus parked on it, and a
	# wheelhouse half dug out off the bow
	crane.detach()
	world.rig_slip = true
	car.set_active(false)
	world.upgrades["barge"] = 2
	world._apply_upgrades()
	var bus = world.salvage[1]
	bus.set_kind("bus")
	bus.bury_at(Vector3(0, 0, -30), 0.0)
	bus.buried = false
	bus.freeze = false
	bus.global_transform = Transform3D(Basis(), Vector3(0.0, world.DECK_Y + 1.6, world.BARGE_SIZE.z * 0.5 + world.deck_extra() * 0.5))
	bus.linear_velocity = Vector3.ZERO
	bus.freeze = true
	bus.buried = true  # parked for the photo, so the delivery check leaves it be
	bus.dig = 1.0
	bus.refresh_visuals()
	var wh = world.salvage[2]
	wh.set_kind("wheelhouse")
	wh.bury_at(Vector3(-3.0, 0, -13.0), 0.25)
	wh.preset_dig(0.55)
	await _wait(2.5)
	cam.global_position = Vector3(11.0, 9.0, 24.0)
	cam.look_at(Vector3(0.0, 2.0, 8.0), Vector3.UP)
	await _wait(0.2)
	await _capture("%02d_big_deck" % i)
	i += 1
	# the mini excavator off the bow ramp, scooping at the half-dug wheelhouse
	world.upgrades["excavator"] = 1
	world._apply_upgrades()
	var ex = world.excavator
	ex.ramp_k = 1.0
	var foot: float = ex.deck_max_z + ex.RAMP_LEN + 2.2
	ex.position = Vector3(ex.RAMP_X, 0.0, foot)
	ex.yaw = 0.0
	ex.rotation.y = 0.0
	ex.scoop_t = 0.55
	await _wait(0.5)
	cam.global_position = Vector3(ex.RAMP_X + 11.0, 2.6, foot - 3.5)
	cam.look_at(Vector3(ex.RAMP_X, 1.0, foot - 2.5), Vector3.UP)
	await _wait(0.2)
	ex.scoop_t = 0.55
	await _capture("%02d_excavator" % i)
	i += 1
	ex.park()
	ex.scoop_t = 0.0
	cam.global_position = Vector3(9.5, 5.5, 26.0)
	cam.look_at(Vector3(2.0, 2.0, 15.0), Vector3.UP)
	await _wait(0.3)
	await _capture("%02d_excavator_parked" % i)
	i += 1
	# a thunderstorm rolling over the dig site
	world.weather.force(world.weather.STORM, 1.0)
	cam.global_position = Vector3(6.0, 5.0, -2.0)
	cam.look_at(Vector3(-2.0, 0.5, -18.0), Vector3.UP)
	await _wait(1.5)
	await _capture("%02d_thunderstorm" % i)
	i += 1
	world.weather.force(world.weather.CLEAR, 0.0)
	await _wait(0.3)
	cam.global_position = Vector3(6.0, 6.5, -4.0)
	cam.look_at(wh.global_position, Vector3.UP)
	await _wait(0.2)
	await _capture("%02d_wheelhouse_dig" % i)
	i += 1

	# the other salvage spots, and the sea chart at the wheel
	world.hauls = 20
	for spot in [1, 2, 3]:
		world.scenery.build_site(spot)
		cam.global_position = Vector3(-22, 15, 26)
		cam.look_at(Vector3(-4, 0, -26), Vector3.UP)
		await _wait(0.8)
		await _capture("%02d_spot_%s" % [i, Sites.site_name(spot).to_lower().replace(" ", "_")])
		i += 1
	world.scenery.build_site(0)
	cam.global_position = world.WHEEL_POS + Vector3(0.5, 1.6, 1.1)
	cam.look_at(world.wheel_hub(), Vector3.UP)
	await _wait(0.5)
	await _capture("%02d_wheel" % i)
	i += 1
	world.hauls = 9
	world.open_chart()
	await _wait(0.8)
	await _capture("%02d_chart" % i)
	i += 1
	world._chart.close()

	# tied up at the harbour dock: ramp down onto the quay, and the shop
	world.money = 48250
	world.tide_state = "high"
	world.gulls.clear()
	world._arrive_at(Sites.DOCK)
	world.ramp_down = true
	await _wait(3.5)
	cam.global_position = Vector3(2.0, 7.5, -14.0)
	cam.look_at(Vector3(17.0, 3.0, 0.0), Vector3.UP)
	await _wait(0.5)
	await _capture("%02d_dock" % i)
	i += 1
	var shopper = world.local_player()
	if shopper != null and shopper.camera != null:
		shopper.visible = true
		var stand_spot: Vector3 = world.STAND_SPOTS[5]
		shopper.global_position = stand_spot + Vector3(-1.9, 0.05, 0.3)
		shopper.look_at(Vector3(stand_spot.x, shopper.global_position.y, stand_spot.z), Vector3.UP)
		shopper.camera.rotation.x = -0.3
		shopper.camera.make_current()
		await _wait(0.8)
		await _capture("%02d_shop_inside" % i)
		i += 1

	# under way: out on the open sea with the wake streaming astern
	world.tide_state = "high"
	world._water_level = world.HIGH_WATER
	for sv in world.salvage:
		sv.set_active(false)
	world.ramp_down = false
	world.sail_to = world.site
	world.boat_pos = Sites.sea_pos(world.site) + Vector2(-140.0, -260.0)
	world.boat_yaw = 2.4
	world.boat_speed = 9.0
	world.throttle = 3
	world.fuel = world.fuel_max() * 0.62
	var sea_cam := Camera3D.new()
	sea_cam.fov = 62
	world.add_child(sea_cam)
	sea_cam.global_position = Vector3(9.0, 9.0, -22.0)
	sea_cam.look_at(Vector3(0.0, 2.0, 2.0), Vector3.UP)
	sea_cam.make_current()
	await _wait(4.0)
	await _capture("%02d_under_way" % i)
	i += 1
	sea_cam.global_position = Vector3(-2.9, world.DECK_Y + 1.75, -1.75)
	sea_cam.look_at(Vector3(-2.6, world.DECK_Y + 1.2, 6.0), Vector3.UP)
	await _wait(1.0)
	await _capture("%02d_helm_view" % i)
	i += 1
	sea_cam.global_position = Vector3(1.4, world.DECK_Y + 1.7, -2.0)
	sea_cam.look_at(Vector3(-1.12, world.DECK_Y + 1.6, -2.35), Vector3.UP)
	await _wait(0.5)
	await _capture("%02d_fuel_gauge" % i)
	i += 1
	world.open_chart()
	await _wait(0.5)
	await _capture("%02d_chart_under_way" % i)
	i += 1
	if world.get("_chart") != null:
		world.get("_chart").queue_free()
		world.set("_chart", null)
	await _walkaround(world, sea_cam)
	get_tree().quit(0)


## The late game: both Saltmere sites, every landmark out of the mud, the
## harbour town before and after it's rebuilt, and frames from the ending.
## The crane's instrument cluster and the glow on overworked gear, with the
## pull and the strain meter set by hand: from the operator's seat, close up
## on chain and on wire, and the pocket gauge a deckhand sees.
func _strain_only() -> void:
	main.call("_start_host")
	await _wait(2.0)
	var world: Node = main.get("world")
	if world == null:
		print("screenshot: world never started")
		get_tree().quit(1)
		return
	_stage(world)
	await _wait(1.0)
	var crane = world.crane
	var car = world.salvage[0]
	var me = world.local_player()
	var my_id: int = me.peer_id
	world.upgrades["rig"] = 1
	world.upgrades["crane"] = 2
	world._apply_upgrades()
	car.preset_dig(0.9)
	car.rigged = [2, 3]
	crane.attach(car)
	var ring: Vector3 = car.hook_position_global()
	var base: Vector3 = crane.global_position
	var flat := Vector3(ring.x - base.x, 0, ring.z - base.z)
	crane.yaw = atan2(-flat.x, -flat.z)
	crane.boom_length = clampf(flat.length(), 4.0, crane.boom_max)
	crane.rope_length = crane.tip_global().y - ring.y - 0.3
	crane.reset_hook()
	crane.hook.global_position = ring
	await _wait(0.5)
	# from here the numbers are ours: nothing steps the crane
	world.set_physics_process(false)
	car.freeze = true
	crane.hook.freeze = true
	crane.operator_id = my_id
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	var limit: float = car.sling_limit_kg(car.rigged.size())
	var set_pull := func(kg: float, strain: float, stalled: bool, list: float) -> void:
		crane.tension_kg = kg
		crane.strain = strain
		crane.stalled = stalled
		world.load_list = list
		crane.list_deg = list
	var close_up := func(shot: String) -> void:
		var hook_at: Vector3 = crane.hook.global_position
		var side := Vector3(cos(crane.yaw), 0, -sin(crane.yaw))
		me.visible = false
		world.hud.visible = false
		cam.global_position = hook_at + side * 3.4 + Vector3(0, 0.5, 0) + Vector3(-side.z, 0, side.x) * 1.2
		cam.look_at(hook_at + Vector3(0, -0.45, 0), Vector3.UP)
		cam.make_current()
		await _wait(0.8)
		await _capture(shot)
		cam.global_position = hook_at + side * 9.0 + Vector3(0, 3.0, 0) + Vector3(-side.z, 0, side.x) * 4.0
		cam.look_at(hook_at + Vector3(0, 2.0, 0), Vector3.UP)
		await _wait(0.5)
		await _capture(shot + "_cable")
		world.hud.visible = true
		me.visible = true
		me.camera.make_current()

	car.slop_kg = 0.0
	# a steady lift, well inside everything
	set_pull.call(limit * 0.55, 0.0, false, 0.6)
	await _wait(1.0)
	await _capture("01_gauge_steady")
	# over the slings' working load, winch stalled, barge leaning
	set_pull.call(limit * 1.35, 0.42, true, 3.1)
	await _wait(1.5)
	await _capture("02_gauge_strained")
	await close_up.call("03_chain_strained")
	# the same on the dash in the cab
	var screen: Node3D = crane._screen
	var seat: Basis = crane.turret.global_transform.basis
	world.hud.visible = false
	cam.fov = 55
	cam.global_position = screen.global_position + seat * Vector3(0.0, 0.2, 0.75)
	cam.look_at(screen.global_position + seat * Vector3(0, -0.12, 0), Vector3.UP)
	cam.make_current()
	await _wait(0.6)
	await _capture("03b_cab_dash_strained")
	cam.fov = 40
	world.hud.visible = true
	me.camera.make_current()
	# and right at the end of it
	set_pull.call(limit * 1.85, 0.9, true, 4.4)
	await _wait(1.5)
	await _capture("04_gauge_about_to_go")
	await close_up.call("05_chain_about_to_go")
	# what a deckhand by the load sees
	crane.operator_id = 901
	await _wait(0.3)
	me.global_position = Vector3(5.5, 0.1, -10.0)
	me.look_at(Vector3(car.global_position.x, 2.0, car.global_position.z), Vector3.UP)
	me.rotation.x = 0
	me.rotation.z = 0
	me.camera.make_current()
	await _wait(1.5)
	await _capture("06_pocket_gauge_on_deck")
	# four wire legs, and a crane big enough that they're the weak link
	world.upgrades["rig"] = 2
	world.upgrades["crane"] = 3
	world._apply_upgrades()
	car.rigged = [2, 3, 0, 1]
	car.refresh_visuals()
	crane.operator_id = my_id
	limit = car.sling_limit_kg(4)
	set_pull.call(limit * 1.8, 0.85, true, 1.0)
	await _wait(1.5)
	await _capture("07_gauge_four_slings")
	await close_up.call("08_wire_about_to_go")
	# off the load chart, a sling lost
	world.broken_slings = 1
	crane.boom_length = crane.boom_max
	set_pull.call(crane.rated_kg() * 1.1, 0.0, true, 2.8)
	await _wait(1.5)
	await _capture("09_gauge_too_far_out")
	get_tree().quit(0)


## A big sale and a small one, caught mid-flight in slow motion: coins
## bursting out of the deck, arcing over and piling into the counter.
func _payday_only() -> void:
	main.call("_start_host")
	await _wait(4.0)
	var world: Node = main.get("world")
	if world == null:
		print("screenshot: world never started")
		get_tree().quit(1)
		return
	world.money = 1250
	await _wait(1.0)
	var hud: Node = world.get("hud")
	var me = world.local_player()
	var spot: Vector3 = (me.global_position if me != null else Vector3.ZERO) + Vector3(1.5, 1.2, -4.0)
	for pay in [[4800, "big"], [12, "small"]]:
		Engine.time_scale = 0.2
		world.call("_cash_pop", spot, int(pay[0]))
		world.money += int(pay[0])
		for k in 9:
			await _wait(0.18)
			await _capture("pay_%s_%d" % [pay[1], k])
		Engine.time_scale = 1.0
		await _wait(2.5)
	await _capture("pay_after")
	print("payday: shown %s" % hud.get("_shown_money"))
	get_tree().quit(0)


func _city_only() -> void:
	main.call("_start_host")
	await _wait(2.0)
	var world: Node = main.get("world")
	if world == null:
		print("screenshot: world never started")
		get_tree().quit(1)
		return
	var me = world.local_player()
	if me != null:
		me.visible = false
	var cam := Camera3D.new()
	cam.fov = 66
	world.add_child(cam)
	cam.make_current()
	world.upgrades["barge"] = 2
	world._apply_upgrades()
	world._arrive_at(5)
	world.start_draining()
	world._begin_low_tide()
	world.gulls.clear()
	await _wait(4.0)
	var shots := [
		["city_01_high_street_air", Vector3(0, 24, 22), Vector3(0, 0, -32)],
		["city_02_town_hall", Vector3(5, 1.8, -24), Vector3(8, 7, -60)],
		["city_03_side_street", Vector3(-20, 1.8, -12), Vector3(-41, 3, 10)],
	]
	for sh in shots:
		cam.global_position = sh[1]
		cam.look_at(sh[2], Vector3.UP)
		await _wait(0.6)
		await _capture(sh[0])
	# every landmark laid out on the mud
	var kinds := ["clock", "statue", "vault", "bandstand", "bell"]
	var shown: Array = []
	for k in kinds.size():
		var sv = load("res://scripts/salvage.gd").new()
		world.add_child(sv)
		shown.append(sv)
		sv.set_kind(kinds[k])
		sv.set_active(true)
		sv.buried = false
		sv.freeze = true
		sv.rotation = Vector3.ZERO
		sv.global_position = Vector3(-12.0 + k * 6.0, sv.size.y * 0.5 + 0.05, -20.0)
	await _wait(0.5)
	cam.global_position = Vector3(0, 6.5, -6)
	cam.look_at(Vector3(0, 0.8, -20), Vector3.UP)
	await _wait(0.5)
	await _capture("city_04_landmarks")
	for k in kinds.size():
		var at: Vector3 = shown[k].global_position
		cam.global_position = at + Vector3(2.6, 2.4, 3.6)
		cam.look_at(at, Vector3.UP)
		await _wait(0.4)
		await _capture("city_05_%s" % kinds[k])
	for sv in shown:
		sv.queue_free()
	world._arrive_at(6)
	await _wait(3.0)
	cam.global_position = Vector3(8, 16, 18)
	cam.look_at(Vector3(-6, 10, -40), Vector3.UP)
	await _wait(0.6)
	await _capture("city_06_bell_tower_air")
	cam.global_position = Vector3(-2, 1.8, -24)
	cam.look_at(Vector3(-6, 14, -40), Vector3.UP)
	await _wait(0.4)
	await _capture("city_07_bell_tower_foot")
	# the harbour town, half way there, then finished
	world.tide_state = "high"
	world._water_level = world.HIGH_WATER
	world.money = 64500
	world.town_funds = {"chandlery": 5000, "pub": 4000, "museum": 18000, "office": 15000}
	world.landmarks_landed = ["clock"]
	world._apply_town()
	world._arrive_at(Sites.DOCK)
	await _wait(3.5)
	var dock_shots := [
		["city_08_board_partway", Vector3(11.4, 3.9, 11.5), Vector3(14.6, 3.6, 11.5)],
		["city_09_town_partway", Vector3(4.0, 10.0, -30.0), Vector3(28.0, 2.0, 2.0)],
	]
	for sh in dock_shots:
		cam.global_position = sh[1]
		cam.look_at(sh[2], Vector3.UP)
		await _wait(0.6)
		await _capture(sh[0])
	var full := {}
	for p in Town.PROJECTS:
		full[p["id"]] = int(p["cost"])
	world.town_funds = full
	world.landmarks_landed = ["clock", "statue", "vault", "bandstand", "bell"]
	world.saltmere_rung = true
	world.ledger = range(1, Story.PAGE_COUNT + 1)
	world._apply_town()
	await _wait(2.0)
	var done_shots := [
		["city_10_town_done", Vector3(4.0, 10.0, -30.0), Vector3(28.0, 2.0, 2.0)],
		["city_11_board_done", Vector3(11.4, 3.9, 11.5), Vector3(14.6, 3.6, 11.5)],
		["city_12_bell_tower", Vector3(7.0, 4.0, -12.0), Vector3(16.5, 11.0, -24.5)],
		["city_13_bandstand", Vector3(12.0, 4.5, -8.0), Vector3(24.0, 2.8, -17.0)],
		["city_14_square_pub_bank", Vector3(24.0, 5.5, 26.0), Vector3(40.0, 3.2, 13.0)],
		["city_15_captains_log", Vector3(12.3, 3.6, 6.4), Vector3(14.6, 3.4, 6.4)],
	]
	for sh in done_shots:
		cam.global_position = sh[1]
		cam.look_at(sh[2], Vector3.UP)
		await _wait(1.2)
		await _capture(sh[0])
	# the ending
	world._finale_play([14, 71, 182500, 21, 3], ["Gus", "Mags", "Old Pete"])
	for t in [[2.5, "a"], [5.5, "b"], [5.0, "c"], [4.0, "d"], [6.0, "e"]]:
		await _wait(t[0])
		await _capture("city_16_finale_%s" % t[1])
	get_tree().quit(0)


## High water, boom over the starboard deck and the hook let down off the
## side: the rope should bend over the gunwale, not go through the planks.
func _rope_over_side_shot(world: Node) -> void:
	var crane = world.crane
	crane.yaw = -PI / 2.0
	crane.boom_length = clampf(4.0 - crane.global_position.x, crane.BOOM_MIN, crane.boom_max)
	crane._apply_turret()
	var tip: Vector3 = crane.tip_global()
	# hanging deep, pressed out against her side: the straight line from the
	# tip would cut through the deck edge
	var hung := Vector3(world.BARGE_SIZE.x * 0.5 + 0.5, world.DECK_Y - 4.5, tip.z)
	crane.hook.global_position = hung
	crane.hook.linear_velocity = Vector3.ZERO
	crane.rope_length = crane._rope_reach(tip, hung) - 0.2
	var cam := Camera3D.new()
	cam.fov = 60
	world.add_child(cam)
	cam.global_position = Vector3(13, 4.5, tip.z + 9.0)
	cam.look_at(Vector3(4.5, 2.2, tip.z), Vector3.UP)
	cam.make_current()
	await _wait(3.0)
	var edge: Vector3 = crane._env.gunwale(tip, crane.hook_top())
	print("screenshot: hook off the side at %s, rope over the edge at %s" % [crane.hook.global_position, edge])
	await _capture("00c_rope_over_gunwale")
	cam.queue_free()
	crane.reset_hook()


## High water from up high: the buoys round the edge of the soft mud.
func _edge_buoys_shot(world: Node) -> void:
	var cam := Camera3D.new()
	cam.fov = 60
	world.add_child(cam)
	cam.global_position = Vector3(30, 38, 70)
	cam.look_at(Vector3(0, 0, -12), Vector3.UP)
	cam.make_current()
	await _wait(1.0)
	await _capture("00b_high_tide_buoys")
	cam.queue_free()


## Just the walkaround, at low tide with the dig site staged.
## Just the crew: all of them lined up on deck in their own hats, then each
## face up close, for checking the sailor models quickly.
func _crew_only() -> void:
	main.call("_start_host")
	await _wait(2.0)
	var world: Node = main.get("world")
	if world == null:
		print("screenshot: world never started")
		get_tree().quit(1)
		return
	var me = world.local_player()
	if me != null:
		me.visible = false
	var row := []
	for k in Crew.count():
		var p = PlayerScript.new()
		p.name = "LineUp%d" % k
		p.peer_id = 910 + k * 3
		p.display_name = Crew.display(k)
		p.character = k
		p.world = world
		p.set_multiplayer_authority(910 + k * 3)
		p.position = Vector3(-3.3 + k * 0.95, 2.0, 3.0)
		world.players_root.add_child(p)
		row.append(p)
	var cam := Camera3D.new()
	cam.fov = 50
	world.add_child(cam)
	cam.make_current()
	cam.global_position = Vector3(0.0, 3.2, -2.4)
	cam.look_at(Vector3(0.0, 2.75, 3.0), Vector3.UP)
	await _wait(2.0)
	await _capture("crew_front")
	cam.global_position = Vector3(3.4, 3.0, -0.6)
	cam.look_at(Vector3(-0.6, 2.7, 3.0), Vector3.UP)
	await _wait(0.6)
	await _capture("crew_side")
	cam.global_position = Vector3(0.0, 3.2, 6.6)
	cam.look_at(Vector3(0.0, 2.7, 3.0), Vector3.UP)
	await _wait(0.6)
	await _capture("crew_back")
	cam.fov = 30
	for k in row.size():
		var at: Vector3 = row[k].global_position + Vector3(0.0, 1.05, 0.0)
		cam.global_position = at + Vector3(0.35, 0.1, -1.9)
		cam.look_at(at, Vector3.UP)
		await _wait(0.4)
		await _capture("crew_face_%d" % k)
	get_tree().quit(0)


func _walk_only() -> void:
	main.call("_start_host")
	await _wait(2.0)
	var world: Node = main.get("world")
	if world == null:
		print("screenshot: world never started")
		get_tree().quit(1)
		return
	await _edge_buoys_shot(world)
	_stage(world)
	await _wait(2.0)
	var me = world.local_player()
	if me != null:
		me.visible = false
	var cam := Camera3D.new()
	cam.fov = 70
	world.add_child(cam)
	cam.make_current()
	await _walkaround(world, cam)
	get_tree().quit(0)


## Eye-height looks all over the deck, inside the wheelhouse and from the
## crane seat, four ways from each spot, for hunting rendering faults.
func _walkaround(world: Node, cam: Camera3D) -> void:
	world.boat_speed = 0.0
	world.throttle = 0
	var eye: float = world.DECK_Y + 1.6
	var spots := [
		["stern_port", Vector3(-2.4, eye, -6.0)], ["stern_stbd", Vector3(2.4, eye, -6.0)],
		["crane_side", Vector3(2.5, eye, -3.0)], ["house_door", Vector3(0.2, eye, -0.9)],
		["mid_port", Vector3(-3.6, eye, 2.0)], ["mid_stbd", Vector3(3.6, eye, 2.0)],
		["drop_zone", Vector3(0.0, eye, 3.5)], ["bow_port", Vector3(-3.4, eye, 7.2)],
		["bow_stbd", Vector3(3.4, eye, 7.2)], ["big_deck", Vector3(0.0, eye, 12.0)],
		["house_inside", Vector3(-2.4, eye, -1.9)],
	]
	var dirs := [["fwd", Vector3(0, 0, 1)], ["stbd", Vector3(1, 0, 0)], ["aft", Vector3(0, 0, -1)], ["port", Vector3(-1, 0, 0)]]
	var n := 0
	for sp in spots:
		for d in dirs:
			cam.global_position = sp[1]
			cam.look_at(cam.global_position + (d[1] as Vector3) + Vector3(0, -0.25, 0), Vector3.UP)
			await _wait(0.25)
			await _capture("w%02d_%s_%s" % [n, sp[0], d[0]])
			n += 1
	# from the crane seat, and looking up at the cab from the deck
	var seat: Vector3 = world.crane.cab_seat_global() + Vector3(0, 1.2, 0)
	for k in 3:
		cam.global_position = seat
		cam.look_at(seat + Vector3(sin(world.crane.yaw + PI + (k - 1) * 0.9), -0.35, cos(world.crane.yaw + PI + (k - 1) * 0.9)), Vector3.UP)
		await _wait(0.25)
		await _capture("w%02d_crane_seat_%d" % [n, k])
		n += 1
	cam.global_position = world.crane.cab_seat_global() + Vector3(2.5, 0.8, 2.5)
	cam.look_at(world.crane.cab_seat_global() + Vector3(0, 0.8, 0), Vector3.UP)
	await _wait(0.25)
	await _capture("w%02d_crane_cab_outside" % n)


## Sets up something worth looking at: low tide, a half-dug car, a piano and
## a safe in the mud, finds scattered about, the hook nearby, and a few
## stand-in sailors around the dig site.
func _stage(world: Node) -> void:
	world.start_draining()
	world._begin_low_tide()
	world.tide_time_left = 431.0
	var car = world.salvage[0]
	car.set_kind("car")
	car.bury_at(Vector3(1.5, 0, -14), 0.3)
	world.salvage[1].set_kind("piano")
	world.salvage[1].bury_at(Vector3(-9.0, 0, -3.5), 1.1)
	world.salvage[1].preset_dig(0.6)
	world.salvage[2].set_kind("safe")
	world.salvage[2].bury_at(Vector3(9.0, 0, -7.5), 0.5)
	world.salvage[2].preset_dig(0.3)
	car.preset_dig(0.45)
	var crane = world.crane
	crane.yaw = atan2(-(car.global_position.x - crane.global_position.x), -(car.global_position.z - crane.global_position.z))
	crane.boom_length = 9.0
	crane.rope_length = 6.0
	crane.reset_hook()

	var me = world.local_player()
	if me != null:
		me.global_position = Vector3(4.0, 0.1, -9.0)
		me.look_at(Vector3(car.global_position.x, 0.1, car.global_position.z), Vector3.UP)
		me.rotation.x = 0
		me.rotation.z = 0

	var dummies := [
		["Mags", Color(0.25, 0.55, 0.85), Vector3(-0.6, 0.0, -11.2)],
		["Old Pete", Color(0.95, 0.75, 0.2), Vector3(3.8, 0.0, -12.5)],
		["Dot", Color(0.35, 0.7, 0.35), Vector3(1.0, 2.1, 2.0)],
	]
	var n := 900
	for d in dummies:
		var p = PlayerScript.new()
		p.name = "Dummy%d" % n
		p.peer_id = n
		p.display_name = d[0]
		p.crew_color = d[1]
		p.world = world
		p.set_multiplayer_authority(n)
		p.position = d[2]
		world.players_root.add_child(p)
		p.look_at(Vector3(car.global_position.x, p.global_position.y, car.global_position.z), Vector3.UP)
		n += 1


## Every kind of find laid out on a plank table high above the barge, with
## its name, so the models can be checked up close in one go.
## The crew lobby, first with nobody on a peg leg (Start stays shut), then
## with the law satisfied.
func _crew_lobby(world: Node) -> void:
	var was_char: int = Net.roster[1]["char"]
	Net.roster[1]["char"] = 1
	Net.crew_ready = false
	world.open_crew_lobby()
	await _wait(2.0)
	await _capture("00a_crew_lobby_law")
	Net.roster[1]["char"] = was_char
	world._lobby._refresh()
	await _wait(1.0)
	await _capture("00a_crew_lobby_ready")
	world._lobby.close()
	Net.crew_ready = true
	await _wait(0.3)
	# the wardrobe, with a well-travelled crew's worth of unlocks
	var keep := [world.hauls, world.tide_number, world.curios, world.whales_saved]
	world.hauls = 12
	world.tide_number = 6
	world.curios = ["a", "b", "c", "d", "e", "f", "g"]
	world.whales_saved = 0
	Net.roster[1]["look"] = {"hat": 7, "pet": 1, "face": 1}
	world.open_crew_lobby(true)
	await _wait(2.0)
	await _capture("00a_sea_chest_wardrobe")
	world._lobby.close()
	Net.roster[1]["look"] = {}
	world.hauls = keep[0]
	world.tide_number = keep[1]
	world.curios = keep[2]
	world.whales_saved = keep[3]
	await _wait(0.3)


func _finds_sheet() -> void:
	var root := Node3D.new()
	root.position = Vector3(0, 60, 0)
	add_child(root)
	var cols := 7
	var gap := 0.48
	var count: int = FindsScript.KINDS.size()
	var rows := int(ceil(float(count) / cols))
	var table := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(cols * gap + 0.3, 0.05, rows * gap + 0.3)
	table.mesh = tm
	table.material_override = Build.mat(Color(0.5, 0.4, 0.3), 0.85, 0.0, Build.Pattern.WOOD)
	table.position.y = -0.025
	root.add_child(table)
	for i in count:
		var k: Array = FindsScript.KINDS[i]
		var holder := Node3D.new()
		holder.scale = Vector3.ONE * 1.5
		holder.position = Vector3((i % cols - (cols - 1) * 0.5) * gap, 0.0, (i / cols - (rows - 1) * 0.5) * gap)
		holder.rotation.y = 0.5
		holder.add_child(FindsScript.model(str(k[3])))
		root.add_child(holder)
		var label := Label3D.new()
		label.text = str(k[0])
		label.pixel_size = 0.0011
		label.font_size = 40
		label.outline_size = 10
		label.rotation.x = -PI / 2
		label.position = holder.position + Vector3(0, 0.005, 0.19)
		root.add_child(label)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.2, 1.0)
	lamp.omni_range = 6.0
	lamp.light_energy = 1.2
	root.add_child(lamp)
	var cam := Camera3D.new()
	cam.fov = 50
	root.add_child(cam)
	cam.position = Vector3(0, 2.9, 2.0)
	cam.look_at(root.global_position, Vector3.UP)
	cam.make_current()
	await _wait(0.6)
	await _capture("finds_sheet")
	# then two closer looks at each half of the table
	for half in 2:
		var x := (-0.9 if half == 0 else 0.9)
		cam.position = Vector3(x, 1.35, 1.0)
		cam.look_at(root.global_position + Vector3(x, 0, 0.05), Vector3.UP)
		await _wait(0.4)
		await _capture("finds_close_%d" % half)
	root.queue_free()
	await _wait(0.2)


## The islands and dive spots: from the air, from the deck, ashore and under
## the water. `only` picks one spot by id ("" for all of them).
const SEA_SHOTS := {
	7: [["jetty_walk", Vector3(14, 3.4, 0.5), Vector3(50, 3.0, 0.5)], ["jetty_side", Vector3(30, 1.2, -9), Vector3(30, 1.5, 0)], ["air", Vector3(-50, 70, -95), Vector3(100, 2, 40)], ["deck", Vector3(-1.5, 4.2, -7), Vector3(60, 4, 25)],
		["oasis", Vector3(78, 11, 14), Vector3(106, 3, 44)], ["beach", Vector3(34, 3.0, -16), Vector3(70, 3.5, 25)],
		["shallows", Vector3(20, -0.6, -18), Vector3(40, -2.2, 10)]],
	8: [["air", Vector3(-30, 60, -60), Vector3(150, 30, 40)], ["deck", Vector3(-1.5, 4.2, -7), Vector3(80, 20, 30)],
		["village", Vector3(42, 7, -4), Vector3(88, 8, 30)], ["stair", Vector3(84, 8, 4), Vector3(116, 26, 36)],
		["crater", Vector3(150, 105, -10), Vector3(190, 66, 40)]],
	9: [["jetty_walk", Vector3(14, 3.4, 0.5), Vector3(50, 3.0, 0.5)], ["jetty_side", Vector3(30, 1.2, -9), Vector3(30, 1.5, 0)], ["air", Vector3(-70, 70, -90), Vector3(118, 8, 34)], ["deck", Vector3(-1.5, 4.2, -7), Vector3(60, 8, 20)],
		["store", Vector3(36, 4.2, -6), Vector3(54, 4, 9)], ["bunker", Vector3(108, 22, 26), Vector3(132, 18, 40)],
		["store_inside", Vector3(54, 4.4, 9), Vector3(60, 3.6, 9)]],
	10: [["from_deck", Vector3(-1.5, 4.2, -7), Vector3(4, -8, 52)], ["dive", Vector3(-6, -6, 26), Vector3(4, -12, 52)],
		["hull_hole", Vector3(14, -12, 34), Vector3(16, -14, 50)], ["hold", Vector3(0, 0, 0), Vector3(0, 0, 0)],
		["ship_deck", Vector3(-10, 9.7, -2), Vector3(10, 9.0, 1)],
		["ship_tween", Vector3(4, 6.1, 0), Vector3(16, 5.6, 0)], ["ship_bridge", Vector3(-15, 15.3, 0), Vector3(-5, 14, 0)],
		["bridge", Vector3(-30, -3, 40), Vector3(-12, -5, 46)]],
	11: [["trawler", Vector3.ZERO, Vector3.ZERO], ["rim", Vector3(-4, -7, 22), Vector3(6, -24, 52)], ["down", Vector3(10, -24, 46), Vector3(40, -44, 54)],
		["floor", Vector3(30, -40, 50), Vector3(70, -42, 56)], ["air", Vector3(-30, 40, -40), Vector3(20, -30, 52)]],
	12: [["galleon_close", Vector3(-19, -10, 114), Vector3(-30, -12, 124)], ["galleon_deck", Vector3(-34, -8.5, 119), Vector3(-26, -11, 128)], ["from_deck", Vector3(-1.5, 4.2, -7), Vector3(0, -3, 50)], ["reef", Vector3(4, -2.2, 30), Vector3(6, -4.5, 70)],
		["coral", Vector3(-20, -3.0, 60), Vector3(-6, -4.5, 80)], ["galleon", Vector3(-8, -8, 108), Vector3(-30, -13, 124)],
		["dropoff", Vector3(20, -10, 130), Vector3(20, -22, 165)]],
}


## A new crew's dock: the boat on its stand, the quay ladder, the odd jobs board.
func _dock_start(world: Node, cam: Camera3D) -> void:
	world.dev_set_boat(0)
	await _wait(2.0)
	var stand := Vector3.ZERO
	for st in world._stands:
		if st[0] == "boat":
			stand = world.scenery.world_root.transform * st[1]
	var shots := [
		["boat_stand", stand + Vector3(-1.2, 2.0, 1.0), stand + Vector3(0, 1.1, 0)],
		["quay_ladder", world.QUAY_LADDER + Vector3(-5.0, 1.0, -4.0), world.QUAY_LADDER + Vector3(0, -1.0, 0)],
		["jobs_board", world.JOBS_BOARD_POS + Vector3(-3.0, 1.7, 0.5), world.JOBS_BOARD_POS + Vector3(0, 1.4, 0)],
	]
	for sh in shots:
		cam.global_position = sh[1]
		cam.look_at(sh[2], Vector3.UP)
		await _wait(0.8)
		await _capture("dock_%s" % sh[0])
	# out in the dinghy: the same view from the boat as she pulls away
	world.dev_set_boat(1)
	await _wait(2.0)
	var start: Vector2 = world.boat_pos
	for k in 3:
		world.start_sail(Sites.DOCK, "Shots")
		world._autopilot = -1
		world.boat_speed = 0.0
		world.boat_yaw = PI
		world.boat_pos = start + Vector2(-8.0 - k * 15.0, 0.0)
		await _wait(2.0)
		cam.global_position = Vector3(0, 3.5, 3.0)
		cam.look_at(Vector3(-6, 0, -14), Vector3.UP)
		await _wait(0.5)
		await _capture("dinghy_out_%d" % k)


## The islands as you sail up to them: from well out, then closer in.
func _far_islands(world: Node, cam: Camera3D, only: Array = [7, 8, 9]) -> void:
	for id in only:
		var box: Rect2 = Sites.land_box(id)
		var mid: Vector2 = Sites.sea_pos(id) + box.get_center()
		for dist in [600.0, 260.0]:
			world.start_sail(Sites.nearest(mid + Vector2(0, -dist)), "Shots")
			world._autopilot = -1
			world.boat_speed = 0.0
			world.boat_pos = mid + Vector2(0.0, -box.size.y * 0.5 - dist)
			world.boat_yaw = 0.0
			await _wait(3.0)
			cam.global_position = Vector3(0, 7, -4)
			cam.look_at(Vector3(0, 6, 200), Vector3.UP)
			await _wait(0.8)
			await _capture("far_%d_%d" % [id, int(dist)])


func _sea_only(only: String) -> void:
	main.call("_start_host")
	await _wait(2.0)
	var world: Node = main.get("world")
	if world == null:
		print("screenshot: world never started")
		get_tree().quit(1)
		return
	var me = world.local_player()
	if me != null:
		me.visible = false
	var cam := Camera3D.new()
	cam.fov = 66
	cam.far = 3000.0
	world.add_child(cam)
	cam.make_current()
	if only == "harbour":
		world._arrive_at(0)
		await _wait(3.0)
		var lift: float = world.scenery.world_root.global_position.y
		for sh in [["east", Vector3(120, 6, 30), Vector3(80, 2, 80)], ["west", Vector3(-150, 6, 30), Vector3(-110, 2, 80)]]:
			cam.global_position = world.scenery.world_root.global_transform * (sh[1] as Vector3)
			cam.look_at(world.scenery.world_root.global_transform * (sh[2] as Vector3), Vector3.UP)
			await _wait(0.8)
			await _capture("harbour_%s" % sh[0])
		get_tree().quit(0)
		return
	if only == "seeps":
		world._arrive_at(0)
		await _wait(4.0)
		var n := 0
		for sv in world.salvage:
			if n >= 2 or not sv.buried:
				continue
			var at: Vector3 = sv.global_position
			cam.global_position = Vector3(at.x + 5.0, world.water_level() + 3.0, at.z + 5.0)
			cam.look_at(Vector3(at.x, world.water_level(), at.z), Vector3.UP)
			await _wait(1.2)
			await _capture("seep_%d" % n)
			n += 1
		get_tree().quit(0)
		return
	if only.begins_with("aerial"):
		var aid := int(only.trim_prefix("aerial")) if only != "aerial" else 7
		var box: Rect2 = Sites.land_box(aid)
		var mid: Vector2 = Sites.sea_pos(aid) + box.get_center()
		world.start_sail(aid, "Shots")
		world._autopilot = -1
		world.boat_speed = 0.0
		world.boat_pos = mid + Vector2(0.0, -box.size.y * 0.5 - 350.0)
		world.boat_yaw = 0.0
		await _wait(3.0)
		for v in [[Vector3(0, 160, -40), Vector3(0, 0, 400)], [Vector3(-150, 380, -100), Vector3(0, 0, 420)]]:
			cam.global_position = v[0]
			cam.look_at(v[1], Vector3.UP)
			await _wait(0.8)
			await _capture("aerial_%d_%d" % [aid, int(v[0].y)])
		get_tree().quit(0)
		return
	if only == "openbed":
		for at in [Vector2(0, -450), Sites.sea_pos(0) + Vector2(0, -700), Sites.sea_pos(8) + Vector2(0, -420)]:
			world.boat_pos = at
			world._vis_pos = at
			world.sail_to = 0
			await _wait(2.0)
			cam.global_position = Vector3(6.0, 4.0, -6.0)
			cam.look_at(Vector3(10.0, -5.0, -14.0), Vector3.UP)
			await _wait(0.8)
			print("openbed %s: site %d" % [at, world.scenery.site])
			await _capture("openbed_%d_%d" % [int(at.x), int(at.y)])
		get_tree().quit(0)
		return
	if only == "stern":
		for id in [0, Sites.DOCK]:
			world._arrive_at(id)
			await _wait(2.0)
			cam.global_position = Vector3(3.0, 3.2, -22.0)
			cam.look_at(Vector3(0.0, 1.0, -8.0), Vector3.UP)
			await _wait(0.6)
			print("stern %d: water %.2f lift %.2f" % [id, world.water_level(), world.tide_lift()])
			await _capture("stern_%d" % id)
		get_tree().quit(0)
		return
	if only == "shelf":
		world._arrive_at(0)
		await _wait(2.0)
		world._begin_low_tide()
		await _wait(2.0)
		var root: Transform3D = world.scenery.world_root.global_transform
		for sh in [["edge", Vector3(6, 1.0, -70), Vector3(0, -0.5, -120)], ["under", Vector3(6, -0.9, -95), Vector3(0, -1.2, -140)], ["up", Vector3(6, -1.2, -95), Vector3(0, 3.0, -110)]]:
			cam.global_position = root * (sh[1] as Vector3)
			cam.look_at(root * (sh[2] as Vector3), Vector3.UP)
			await _wait(0.8)
			print("shelf %s: water_at %.2f cam %.2f" % [sh[0], world.water_surface_at(cam.global_position), cam.global_position.y])
			await _capture("shelf_%s" % sh[0])
		get_tree().quit(0)
		return
	if only == "dock":
		world._arrive_at(Sites.DOCK)
		await _wait(3.0)
		await _dock_start(world, cam)
		get_tree().quit(0)
		return
	if only.begins_with("far"):
		await _far_islands(world, cam, [int(only.trim_prefix("far"))] if only != "far" else [7, 8, 9])
		get_tree().quit(0)
		return
	var ids := SEA_SHOTS.keys()
	if only != "":
		ids = [int(only)]
	for id in ids:
		world._arrive_at(id)
		await _wait(3.0)
		for sh in SEA_SHOTS[id]:
			var at: Vector3 = sh[1]
			var look: Vector3 = sh[2]
			if id == 10 and sh[0] == "hold":
				at = SeaAreas.ship_to_site(Vector3(13.0, 3.0, -2.5))
				look = SeaAreas.ship_to_site(Vector3(20.0, 2.0, 2.0))
			elif id == 10 and sh[0].begins_with("ship_"):
				# given in the Calloway's own space (x along her, y up from the keel)
				at = SeaAreas.ship_to_site(at)
				look = SeaAreas.ship_to_site(look)
			elif id == 11 and sh[0] == "trawler":
				var tx := -96.0
				var tz := SeaAreas.trench_line(tx) - 30.0
				var ty := SeaAreas.height(id, tx, tz) + 1.2
				look = Vector3(tx, ty + 1.5, tz)
				at = look + Vector3(9.0, 3.5, 8.0)
			cam.global_position = at
			cam.look_at(look, Vector3.UP)
			await _wait(0.8)
			await _capture("sea_%d_%s" % [id, sh[0]])
	get_tree().quit(0)

