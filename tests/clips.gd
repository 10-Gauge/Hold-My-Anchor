extends Node
## Short camera clips for checking flicker: shimmering shadows, z-fighting,
## things popping in and out, seams in the water and mud. Each clip holds
## still for a moment (anything that changes then is suspect) and then moves
## slowly (pops and swaps show up there). Every frame is saved as a JPG.
##
##   godot --path . --resolution 1600x900 --fixed-fps 30 -- --shots=clips --clips
##   ... --clips=dig,dock          only the named clips
##
## --fixed-fps keeps the game clock in step with the frames however long the
## saving takes, so the clips play back at the right speed.

const HOLD := 50
const MOVE := 100

var out_dir := ""
var main: Node
var world: Node
var cam: Camera3D
var only: PackedStringArray = []


func run(shots: Node) -> void:
	main = shots.get_parent()
	out_dir = shots.get("out_dir")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--clips="):
			only = arg.trim_prefix("--clips=").split(",")
	main.call("_start_host")
	await _wait(2.0)
	world = main.get("world")
	if world == null:
		print("clips: world never started")
		get_tree().quit(1)
		return
	var me = world.local_player()
	if me != null:
		me.visible = false
	_hide_hud()
	cam = Camera3D.new()
	cam.fov = 60
	cam.far = 3000.0
	world.add_child(cam)
	cam.make_current()
	print("clips: starting at site %d, tide %s" % [world.site, world.tide_state])

	# high water at the dig spot: the marker buoys, the far shores, under the surface
	await _arrive(0)
	await _clip("buoys", Vector3(30, 38, 70), Vector3(0, 0, -12), Vector3(-30, 30, 70), Vector3(0, 0, -12))
	await _clip("far_shore", Vector3(-3, 5.5, -6), Vector3(-80, 3, -200), Vector3(-3, 5.5, -6), Vector3(80, 3, -200))
	await _clip("sea_ring", Vector3(0, 30, 40), Vector3(0, 0, -300), Vector3(0, 45, 80), Vector3(150, 0, -300))
	await _clip("pools_high", Vector3(-40, 14, -20), Vector3(-55, 0, -40), Vector3(-30, 14, -10), Vector3(-55, 0, -40))
	await _clip("underwater", Vector3(7, 0.5, -10), Vector3(0, -0.5, -20), Vector3(-6, 0.5, -16), Vector3(4, -0.5, -24))

	# low water, the dig staged: deck, crane, mud, the chunk edges further out
	_stage()
	await _wait(3.0)
	await _clip("deck", Vector3(-3.5, 4.6, 9.5), Vector3(0, 3.5, -6), Vector3(3.5, 4.6, 9.5), Vector3(0, 3.5, -6))
	await _clip("crane", Vector3(6, 6, 2), Vector3(1.5, 3, -6), Vector3(-6, 7, -2), Vector3(1.5, 3, -6))
	await _clip("dig_mud", Vector3(7.5, 2.6, -8.5), Vector3(1.5, 0.6, -14), Vector3(10, 4.5, -4), Vector3(1.5, 0.6, -14))
	await _clip("mud_low", Vector3(-9, 0.6, -18), Vector3(0, 3.5, -4), Vector3(-9, 0.6, -18), Vector3(30, 0.5, -30))
	await _clip("chunk_edges", Vector3(24, 13, 16), Vector3(0, 1.5, -4), Vector3(60, 32, 50), Vector3(0, 0, -10))
	await _clip("sea_edge_low", Vector3(250, 12, -120), Vector3(380, -0.4, -260), Vector3(260, 12, -100), Vector3(320, -0.4, -280))
	if _wanted("tide_cross"):
		await _tide_cross()
	# the whole flood, low water to high, for anything that pops as it rises
	if _wanted("tide_full"):
		await _tide_rise("tide_full", Vector3(-20, 14, 30), Vector3(0, 0, -40))
		_stage()
		await _wait(1.0)
	if _wanted("tide_pools"):
		await _tide_rise("tide_pools", Vector3(-40, 9, -15), Vector3(-55, 0, -40))
		_stage()
		await _wait(1.0)
	if _wanted("rope_edge"):
		await _rope_edge()
	await _clip("flats_far", Vector3(0, 5, -20), Vector3(-60, 0, -70), Vector3(0, 5, -20), Vector3(60, 0, -70))

	# the harbour town
	if _wanted("dock") or _wanted("town"):
		world.tide_state = "high"
		world._water_level = world.HIGH_WATER
		world.gulls.clear()
		await _arrive(Sites.DOCK)
		world.ramp_down = true
		await _wait(2.0)
		await _clip("dock", Vector3(2, 7.5, -14), Vector3(17, 3, 0), Vector3(-4, 9, -18), Vector3(17, 3, 0))
		var root: Node3D = world.scenery.world_root
		await _clip("town", root.global_transform * Vector3(120, 6, 30), root.global_transform * Vector3(80, 2, 80),
			root.global_transform * Vector3(-150, 6, 30), root.global_transform * Vector3(-110, 2, 80))

	# sailing up to an island from well out
	if _wanted("island"):
		await _island_approach(7)

	# under way at high tide: the bottom should slide past, not ride along
	if _wanted("sailing"):
		await _sailing("sailing", Vector3(2.5, 4.5, 2.0), Vector3(9, -2, 10), Vector2(0.0, -450.0), 0)
	if _wanted("sailing_under"):
		await _sailing("sailing_under", Vector3(6, -2.5, 0), Vector3(7, -6, 3), Vector2(0.0, -450.0), 0)
	# running in towards an island: the open bed meets the island's own slopes
	if _wanted("sailing_isle"):
		await _sailing("sailing_isle", Vector3(6, -2.5, 0), Vector3(7, -6, 3), Sites.sea_pos(7) + Vector2(0.0, -260.0), 7)
	if _wanted("sailing_isle_deck"):
		await _sailing("sailing_isle_deck", Vector3(2.5, 4.5, 2.0), Vector3(14, -4, 16), Sites.sea_pos(7) + Vector2(0.0, -260.0), 7)
	# off the end of the home flats, over the mud
	if _wanted("sailing_flats"):
		await _sailing("sailing_flats", Vector3(6, -2.5, 0), Vector3(7, -6, 3), Sites.sea_pos(7) + Vector2(0.0, -400.0), 0)

	print("clips: done")
	get_tree().quit(0)


func _hide_hud() -> void:
	var hud: Node = world.get("hud")
	if hud != null:
		for n in [hud] + hud.find_children("*", "CanvasLayer", true, false):
			if n is CanvasLayer:
				(n as CanvasLayer).visible = false
			elif n is CanvasItem:
				(n as CanvasItem).visible = false


func _wanted(clip_name: String) -> bool:
	return only.is_empty() or clip_name in only


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _arrive(id: int) -> void:
	if world.site != id:
		world._arrive_at(id)
		await _wait(3.0)


## Holds at a, then eases across to b, saving every frame.
func _clip(clip_name: String, a: Vector3, a_look: Vector3, b: Vector3, b_look: Vector3) -> void:
	if not _wanted(clip_name):
		return
	await _place(a, a_look)
	await _wait(0.6)
	var dir := out_dir.path_join(clip_name)
	DirAccess.make_dir_recursive_absolute(dir)
	for f in HOLD + MOVE:
		var k := smoothstep(0.0, 1.0, clampf(float(f - HOLD) / MOVE, 0.0, 1.0))
		await _place(a.lerp(b, k), a_look.lerp(b_look, k), false)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir.path_join("%04d.jpg" % f), 0.92)
	print("clips: %s -> %s" % [clip_name, dir])


func _place(at: Vector3, look: Vector3, settle := true) -> void:
	cam.make_current()
	cam.global_position = at
	cam.look_at(look, Vector3.UP)
	if settle:
		await get_tree().process_frame


## The tide coming in past the open-sea plane's height off the end of the flats.
func _tide_cross() -> void:
	await _place(Vector3(0, 8, -60), Vector3(-30, -0.4, -160))
	var dir := out_dir.path_join("tide_cross")
	DirAccess.make_dir_recursive_absolute(dir)
	world.tide_state = "flooding"
	for f in HOLD + MOVE:
		var level := lerpf(-0.6, -0.1, float(f) / (HOLD + MOVE))
		# flooding runs from high water at the start of the timer down to low at the end
		world.tide_time_left = world.FLOOD_SECONDS * inverse_lerp(world._high_water, world.LOW_WATER, level)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir.path_join("%04d.jpg" % f), 0.92)
	print("clips: tide_cross -> %s (water %.2f)" % [dir, world._water_level])
	world.tide_state = "low"
	world.tide_time_left = 400.0


## Boom over the deck and the hook down off the side: the rope should bend
## over the gunwale, not run through the deck.
func _rope_edge() -> void:
	var crane = world.crane
	var hull: Vector4 = crane._env.hull
	# point the boom out to starboard, then pull it in till the tip is over the deck
	var best_yaw := 0.0
	var best_x := -INF
	for k in 36:
		crane.yaw = TAU * k / 36.0
		crane.boom_length = 9.0
		await get_tree().physics_frame
		var x: float = crane.tip_global().x
		if x > best_x:
			best_x = x
			best_yaw = crane.yaw
	crane.yaw = best_yaw
	for k in 40:
		crane.boom_length = 9.0 - k * 0.15
		await get_tree().physics_frame
		if crane.tip_global().x < hull.x - 3.0:
			break
	crane.rope_length = 12.0
	var tip: Vector3 = crane.tip_global()
	var hang := Vector3(hull.x + 2.2, hull.w - 3.0, tip.z)
	var edge := Vector3(hull.x, hull.w, tip.z)
	print("clips: rope_edge hull %s tip %s hook at %s" % [hull, tip, hang])
	var a := edge + Vector3(7.0, 2.5, 7.0)
	var b := edge + Vector3(7.0, 2.5, -7.0)
	edge = edge.lerp(tip, 0.3)
	var dir := out_dir.path_join("rope_edge")
	DirAccess.make_dir_recursive_absolute(dir)
	for f in HOLD + MOVE:
		var k := smoothstep(0.0, 1.0, clampf(float(f - HOLD) / MOVE, 0.0, 1.0))
		# sway the hook out and back a little so the bend point moves
		crane.hook.global_position = hang + Vector3(sin(f * 0.05) * 0.8, 0.0, 0.0)
		crane.hook.linear_velocity = Vector3.ZERO
		await _place(a.lerp(b, k), edge, false)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir.path_join("%04d.jpg" % f), 0.92)
	print("clips: rope_edge -> %s" % dir)


## Holds at low water, then floods all the way to high water.
func _tide_rise(clip_name: String, at: Vector3, look: Vector3) -> void:
	await _place(at, look)
	var dir := out_dir.path_join(clip_name)
	DirAccess.make_dir_recursive_absolute(dir)
	world.tide_state = "flooding"
	var frames := HOLD + MOVE * 2
	for f in frames:
		var k := clampf(float(f - HOLD) / (MOVE * 2), 0.0, 1.0)
		var level := lerpf(world.LOW_WATER + 0.01, world._high_water - 0.01, k)
		world.tide_time_left = world.FLOOD_SECONDS * inverse_lerp(world._high_water, world.LOW_WATER, level)
		await _place(at, look, false)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir.path_join("%04d.jpg" % f), 0.92)
	print("clips: %s -> %s (water %.2f)" % [clip_name, dir, world._water_level])


## The barge sits still and the island slides in towards her.
func _island_approach(id: int) -> void:
	var box: Rect2 = Sites.land_box(id)
	var mid: Vector2 = Sites.sea_pos(id) + box.get_center()
	var far_pos := mid + Vector2(0.0, -box.size.y * 0.5 - 700.0)
	var near_pos := mid + Vector2(0.0, -box.size.y * 0.5 - 150.0)
	world.start_sail(Sites.nearest(far_pos), "Clips")
	world._autopilot = -1
	world.boat_speed = 0.0
	world.boat_pos = far_pos
	world.boat_yaw = 0.0
	await _wait(3.0)
	await _place(Vector3(0, 7, -4), Vector3(0, 6, 200))
	var dir := out_dir.path_join("island")
	DirAccess.make_dir_recursive_absolute(dir)
	for f in HOLD + MOVE * 2:
		var k := clampf(float(f - HOLD) / (MOVE * 2), 0.0, 1.0)
		world.boat_pos = far_pos.lerp(near_pos, k)
		world.boat_speed = 0.0
		await _place(Vector3(0, 7, -4), Vector3(0, 6, 200), false)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir.path_join("%04d.jpg" % f), 0.92)
	print("clips: island -> %s" % dir)


## High tide with the barge making way: the boat stays put and the sea and
## the spot move round her, so the bottom has to go by under her.
func _sailing(clip_name: String, at: Vector3, look: Vector3, start: Vector2, dest: int) -> void:
	world.tide_state = "high"
	world._water_level = world.HIGH_WATER
	world.start_sail(dest, "Clips")
	world._autopilot = -1
	world.boat_speed = 0.0
	world.boat_yaw = 0.0
	world.boat_pos = start
	await _wait(2.0)
	await _place(at, look)
	var dir := out_dir.path_join(clip_name)
	DirAccess.make_dir_recursive_absolute(dir)
	for f in HOLD + MOVE:
		# 6 m/s at 30 frames a second
		world.boat_pos = start + Vector2(0.0, 0.2 * f)
		world.boat_speed = 0.0
		await _place(at, look, false)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir.path_join("%04d.jpg" % f), 0.92)
	print("clips: %s -> %s (spot %d)" % [clip_name, dir, world.scenery.site])


func _stage() -> void:
	world.start_draining()
	world._begin_low_tide()
	world.tide_time_left = 431.0
	var car = world.salvage[0]
	car.set_kind("car")
	car.bury_at(Vector3(1.5, 0, -14), 0.3)
	car.preset_dig(0.45)
	var crane = world.crane
	crane.yaw = atan2(-(car.global_position.x - crane.global_position.x), -(car.global_position.z - crane.global_position.z))
	crane.boom_length = 9.0
	crane.rope_length = 6.0
	crane.reset_hook()
