extends Node3D
## The ending: someone pulls the bell rope on the quay and the Saltmere Bell
## rings again. Everyone aboard gets the same little film: the bell swinging,
## the town turning out to cheer, Agnes waving from the tower, fireworks over
## the bay, then a credits card with the crew's numbers. Purely visual; the
## host has already marked the save.

signal finished

const SECONDS := 36.0
const CREDITS_AT := 17.0
## townsfolk hurry out at this pace, metres a second
const WALK_SPEED := 4.0
## the open front of the chandlery shop, on the quay
const SHOP_DOOR := Vector3(17.5, 0, 0)

var world: Node3D
var stats: Array = []
var crew: Array = []
var _t := 0.0
var _cam: Camera3D
var _pivot: Node3D
var _next_ring := 0.0
var _rings := 0
var _next_firework := 9.0
var _folk: Array[Node3D] = []
var _agnes_arm: Node3D
var _credits: Control
var _hidden_hud: Array = []
var _shots: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1923
	_cam = Camera3D.new()
	_cam.fov = 62.0
	add_child(_cam)
	_cam.make_current()
	_pivot = world.scenery.town_bell_pivot()
	var tower := TownScene.TOWER_POS
	# where the camera goes, and what it looks at, in the quay's own space
	_shots = [
		[0.0, Vector3(8.0, 2.6, -16.0), tower + Vector3(0, 12.0, 0)],
		[5.0, Vector3(5.0, 5.0, -33.0), tower + Vector3(0, 13.0, 0)],
		[7.0, Vector3(12.0, 3.2, 21.0), Vector3(24.0, 1.5, 0.0)],
		[11.5, Vector3(9.0, 7.5, 26.0), Vector3(30.0, 2.0, -10.0)],
		# credits: from the quay edge, the tower on the right and the
		# fireworks out over the sea, the shop behind the camera
		[13.0, Vector3(9.0, 4.5, 18.0), Vector3(-5.0, 22.0, -20.0)],
		[SECONDS, Vector3(5.0, 7.0, 24.0), Vector3(-8.0, 24.0, -18.0)],
	]
	_spawn_townsfolk()
	_spawn_agnes()
	_place_camera(0.0)
	# clear the money, health, tide sign and bag counter off the screen while
	# the ending plays; the credits card goes on the same layer afterwards
	for c in world.hud.get_children():
		if c is CanvasItem and (c as CanvasItem).visible:
			(c as CanvasItem).visible = false
			_hidden_hud.append(c)
	tree_exiting.connect(func() -> void:
		for c in _hidden_hud:
			if is_instance_valid(c):
				(c as CanvasItem).visible = true)


func _process(delta: float) -> void:
	_t += delta
	_place_camera(_t)
	# the bell swings harder for a while, then settles
	if _pivot != null and is_instance_valid(_pivot):
		var swing := 0.55 * clampf(_t / 1.5, 0.0, 1.0) * clampf((SECONDS - 6.0 - _t) / 8.0, 0.15, 1.0)
		_pivot.rotation.z = sin(_t * TAU / 3.2) * swing
	if _t >= _next_ring and _rings < 14:
		_rings += 1
		_next_ring = _t + 1.6
		var at := _to_world(TownScene.TOWER_POS + Vector3(0, TownScene.BELL_Y, 0))
		Sfx.play("bell", at, 6.0, 0.0, "SFX", 0.62)
		Sfx.play("bell", null, -4.0, 0.0, "SFX", 0.6)
	# townsfolk out of the doors at five seconds, then hopping about
	for i in _folk.size():
		var f := _folk[i]
		var path: PackedVector3Array = f.get_meta("path")
		var walked := maxf(_t - 5.0 - i * 0.15, 0.0) * WALK_SPEED
		var p := path[path.size() - 1]
		var heading := Vector3(-1, 0, 0)
		var arrived := true
		for j in path.size() - 1:
			var leg := path[j].distance_to(path[j + 1])
			if walked < leg:
				p = path[j].lerp(path[j + 1], walked / maxf(leg, 0.01))
				heading = path[j + 1] - path[j]
				arrived = false
				break
			walked -= leg
		if arrived:
			p.y += absf(sin(_t * 6.0 + i)) * 0.35
		f.position = p
		if heading.length() > 0.01:
			f.look_at(f.position + heading, Vector3.UP)
	if _agnes_arm != null:
		_agnes_arm.rotation.z = 2.4 + sin(_t * 7.0) * 0.5
	if _t >= _next_firework and _t < SECONDS - 3.0:
		_next_firework = _t + _rng.randf_range(0.35, 0.8)
		var colors := [Color(1.0, 0.3, 0.25), Color(1.0, 0.85, 0.3), Color(0.35, 0.8, 1.0), Color(0.5, 1.0, 0.5), Color(1.0, 0.5, 0.95)]
		var at := Vector3(_rng.randf_range(-45.0, -5.0), _rng.randf_range(22.0, 40.0), _rng.randf_range(-35.0, 35.0))
		Fx.firework(self, _to_world(at), colors[_rng.randi() % colors.size()])
		get_tree().create_timer(0.25).timeout.connect(func() -> void:
			Sfx.play("bang", null, -10.0, 0.25, "SFX", 0.55))
	if _t >= CREDITS_AT and _credits == null:
		_show_credits()
	if _t >= SECONDS:
		_end()


func _input(event: InputEvent) -> void:
	if _t > CREDITS_AT + 4.0 and (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		_end()


func _end() -> void:
	set_process(false)
	set_process_input(false)
	if _pivot != null and is_instance_valid(_pivot):
		_pivot.rotation.z = 0.0
	finished.emit()
	queue_free()


func _to_world(p: Vector3) -> Vector3:
	return world.scenery.world_root.global_transform * p


func _place_camera(t: float) -> void:
	var a: Array = _shots[0]
	var b: Array = _shots[_shots.size() - 1]
	for i in _shots.size() - 1:
		if t >= float(_shots[i][0]) and t < float(_shots[i + 1][0]):
			a = _shots[i]
			b = _shots[i + 1]
			break
	var span := maxf(float(b[0]) - float(a[0]), 0.01)
	var k := clampf((t - float(a[0])) / span, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var pos := _to_world((a[1] as Vector3).lerp(b[1], k))
	var look := _to_world((a[2] as Vector3).lerp(b[2], k))
	_cam.global_position = pos
	if pos.distance_to(look) > 0.1:
		_cam.look_at(look, Vector3.UP)


## Little townsfolk who pour out of the rebuilt buildings onto the quay.
func _spawn_townsfolk() -> void:
	# pub, museum, bank, harbour office
	var doors := [Vector3(31.8, 0, 15), Vector3(31.4, 0, -15), Vector3(42.4, 0, 15), Vector3(42.9, 0, -1)]
	var coats := [Color(0.7, 0.2, 0.15), Color(0.2, 0.35, 0.6), Color(0.85, 0.7, 0.3), Color(0.3, 0.5, 0.3), Color(0.55, 0.3, 0.5), Color(0.9, 0.9, 0.85)]
	for i in 18:
		var f := Node3D.new()
		var coat: Color = coats[i % coats.size()]
		var body := Build.capsule_mesh(0.24, 1.05, coat)
		body.position.y = 0.55
		f.add_child(body)
		var head := Build.sphere_mesh(0.17, Color(0.92, 0.74, 0.62).darkened(_rng.randf_range(0.0, 0.35)), 10)
		head.position.y = 1.25
		f.add_child(head)
		if i % 3 == 0:
			var hat := Build.cylinder_mesh(0.2, 0.14, Color(0.15, 0.15, 0.18), 10)
			hat.position.y = 1.42
			f.add_child(hat)
		for sx in [-1, 1]:
			var arm := Build.capsule_mesh(0.06, 0.5, coat.darkened(0.2))
			arm.position = Vector3(sx * 0.27, 1.1, 0)
			arm.rotation.z = sx * 2.6
			f.add_child(arm)
		# half come out of the shop onto the quay front; the rest gather in the
		# lane behind it, walking round the buildings rather than through them
		var y := Vector3(0, TownScene.DECK_Y, 0)
		var path := PackedVector3Array()
		if i % 2 == 0:
			path.append(SHOP_DOOR + y + Vector3(0, 0, _rng.randf_range(-1.5, 1.5)))
			path.append(Vector3(_rng.randf_range(12.4, 16.0), 0, _rng.randf_range(-20.0, 3.5)) + y)
		else:
			var door: Vector3 = doors[(i / 2) % doors.size()]
			path.append(door + y + Vector3(0, 0, _rng.randf_range(-0.6, 0.6)))
			if door.x > 40.0 and door.z > 10.0:
				# the bank's round the corner from the pub
				path.append(Vector3(41.8, 0, 10.4) + y)
			path.append(Vector3(_rng.randf_range(29.8, 31.6), 0, _rng.randf_range(-11.0, 11.0)) + y)
		f.set_meta("path", path)
		var from := path[0]
		f.position = from
		world.scenery.world_root.add_child(f)
		_folk.append(f)
	tree_exiting.connect(func() -> void:
		for f in _folk:
			if is_instance_valid(f):
				f.queue_free())


## Agnes Pike, very old now, in her harbourmaster's cap, waving from the belfry.
func _spawn_agnes() -> void:
	var a := Node3D.new()
	a.position = TownScene.TOWER_POS + Vector3(-2.0, 10.2, 0.9)
	a.rotation.y = -PI / 2
	world.scenery.world_root.add_child(a)
	tree_exiting.connect(a.queue_free)
	var body := Build.capsule_mesh(0.22, 0.95, Color(0.2, 0.25, 0.4))
	body.position.y = 0.5
	a.add_child(body)
	var head := Build.sphere_mesh(0.16, Color(0.93, 0.8, 0.72), 10)
	head.position.y = 1.15
	a.add_child(head)
	var hair := Build.sphere_mesh(0.17, Color(0.92, 0.92, 0.95), 10)
	hair.position = Vector3(0, 1.2, 0.04)
	hair.scale = Vector3(1, 0.8, 1)
	a.add_child(hair)
	var cap := Build.cylinder_mesh(0.18, 0.12, Color(0.12, 0.14, 0.25), 12, 0.2)
	cap.position.y = 1.32
	a.add_child(cap)
	var peak := Build.box_mesh(Vector3(0.22, 0.02, 0.12), Color(0.05, 0.05, 0.05))
	peak.position = Vector3(0, 1.27, -0.18)
	a.add_child(peak)
	_agnes_arm = Node3D.new()
	_agnes_arm.position = Vector3(0.24, 1.0, 0)
	a.add_child(_agnes_arm)
	var arm := Build.capsule_mesh(0.055, 0.5, Color(0.2, 0.25, 0.4))
	arm.position.y = -0.22
	_agnes_arm.add_child(arm)


func _show_credits() -> void:
	_credits = Control.new()
	_credits.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.hud.add_child(_credits)
	tree_exiting.connect(_credits.queue_free)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits.add_child(shade)
	var box := UIKit.vbox(10)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits.add_child(box)
	var lines: Array = [
		[UIKit.title("HOLD MY ANCHOR", 64), true],
		[UIKit.label("The Saltmere Bell rings again. Saltmere is home.", 26, UIKit.ACCENT), true],
		[UIKit.label(" ", 12), true],
		[UIKit.label("THE CREW", 20, UIKit.MUTED), true],
		[UIKit.label("   ·   ".join(PackedStringArray(crew)), 24), true],
		[UIKit.label(" ", 12), true],
		[UIKit.label("%d tides worked   ·   %d big lifts landed   ·   %s in the kitty" % [int(stats[0]), int(stats[1]), UIKit.cash(int(stats[2]))], 20), true],
		[UIKit.label("%d curios on the shelves   ·   %d whales put back   ·   12 of 12 Ledger pages" % [int(stats[3]), int(stats[4])], 20), true],
		[UIKit.label(" ", 12), true],
		[UIKit.label("A game by 10 Gauge", 20), true],
		[UIKit.label("Models: KayKit, Quaternius and Poly Haven (CC0)   ·   Sounds: BigSoundBank, Kenney and OpenGameArt (CC0)   ·   Music: Kevin MacLeod (CC BY 4.0)", 14, UIKit.MUTED), true],
		[UIKit.label(" ", 12), true],
		[UIKit.label("The tides keep coming. Storm season is on the Town Projects board, and the captain's log has more to do.", 18, UIKit.MUTED), true],
	]
	for row in lines:
		var c: Control = row[0]
		if c is Label:
			(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.modulate.a = 0.0
		box.add_child(c)
	for i in box.get_child_count():
		var c := box.get_child(i) as Control
		var tw := c.create_tween()
		tw.tween_interval(0.25 * i)
		tw.tween_property(c, "modulate:a", 1.0, 0.8)
