extends Node
## Takes a set of screenshots from fixed camera spots, for checking how the
## game looks without sitting at a PC. Run with a real renderer:
##
##   godot --path . --resolution 1600x900 -- --shots=shots
##
## Writes PNGs into the given folder (relative to the project, or absolute).

const PlayerScript := preload("res://scripts/player.gd")

## name, camera position, look-at target
const SPOTS := [
	["overview", Vector3(24, 13, 16), Vector3(0, 1.5, -4)],
	["dig_site", Vector3(7.5, 2.6, -8.5), Vector3(1.5, 0.6, -14)],
	["deck", Vector3(-3.5, 4.6, 9.5), Vector3(0, 3.5, -6)],
	["crane_cab", Vector3(1.3, 4.3, -4.6), Vector3(1.5, 1.0, -14)],
	["harbor", Vector3(6, 5, 14), Vector3(-30, 6, 60)],
	["low_angle", Vector3(-9, 0.6, -18), Vector3(0, 3.5, -4)],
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

	main.call("_start_host")
	await _wait(2.0)
	var world: Node = main.get("world")
	if world == null:
		print("screenshot: world never started")
		get_tree().quit(1)
		return
	_stage(world)
	await _wait(2.0)
	await _capture("01_first_person")

	var cam := Camera3D.new()
	cam.fov = 60
	world.add_child(cam)
	var i := 2
	for spot in SPOTS:
		cam.global_position = spot[1]
		cam.look_at(spot[2], Vector3.UP)
		cam.make_current()
		await _wait(0.8)
		await _capture("%02d_%s" % [i, spot[0]])
		i += 1
	get_tree().quit(0)


## Sets up something worth looking at: a half-dug car, the hook nearby,
## and a few stand-in sailors around the dig site.
func _stage(world: Node) -> void:
	var car = world.car
	car.add_dig(0.45)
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
