extends Node3D
## The 3D backdrop behind the title screen: the barge at golden hour, a car
## that's just been landed on deck, a few sailors admiring it, and a camera
## drifting slowly round.

const SceneryScript := preload("res://scripts/art/scenery.gd")
const CraneScript := preload("res://scripts/crane.gd")
const SalvageScript := preload("res://scripts/salvage.gd")
const PlayerScript := preload("res://scripts/player.gd")

var _cam: Camera3D
var _t := 0.0


func _ready() -> void:
	add_child(SceneryScript.new())

	var crane: Node3D = CraneScript.new()
	crane.position = Vector3(0, 2.0, -5.0)
	add_child(crane)
	crane.hook.freeze = true
	crane.yaw = PI * 0.92
	crane.boom_length = 8.5
	crane.rope_length = 3.0
	crane.reset_hook()
	crane.set_process(true)

	var car: RigidBody3D = SalvageScript.new()
	add_child(car)
	car.freeze = true
	car.buried = false
	car.dig = 1.0
	car.global_transform = Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.04), Vector3(0.3, 2.62, 3.4))
	car.refresh_visuals()

	var crew := [
		[901, Color(0.85, 0.33, 0.25), Vector3(2.6, 2.06, 1.2), 2.6],
		[902, Color(0.25, 0.55, 0.85), Vector3(-2.2, 2.06, 5.8), -2.2],
		[903, Color(0.95, 0.75, 0.2), Vector3(2.9, 2.06, 5.4), 2.2],
	]
	for c in crew:
		var p: CharacterBody3D = PlayerScript.new()
		p.peer_id = c[0]
		p.crew_color = c[1]
		p.display_name = ""
		p.set("peg_leg", 1 if c[0] == 902 else 0)
		p.set_multiplayer_authority(c[0])
		p.position = c[2]
		p.rotation.y = c[3]
		add_child(p)

	_cam = Camera3D.new()
	_cam.fov = 55
	add_child(_cam)
	_cam.make_current()


func _process(delta: float) -> void:
	_t += delta
	var a := 0.9 + _t * 0.035
	var r := 21.0
	_cam.position = Vector3(cos(a) * r, 7.5 + sin(_t * 0.2) * 0.6, sin(a) * r + 2.0)
	_cam.look_at(Vector3(0, 3.2, 0), Vector3.UP)
