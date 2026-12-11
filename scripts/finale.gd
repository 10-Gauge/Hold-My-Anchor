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
## The ways out: each is the points somebody walks through, on the ground, from
## a doorway to where they stand. Laid out to miss the posts, benches, barrels
## and pub tables; check any change from above.
const ROUTES := [
	# out of the shop onto the quay front
	[Vector2(17.5, -0.6), Vector2(15.0, -2.4), Vector2(13.1, -4.0)],
	[Vector2(17.5, 0.6), Vector2(15.0, -2.4), Vector2(14.7, -5.2)],
	[Vector2(17.5, -1.2), Vector2(15.6, -2.6), Vector2(16.1, -6.4)],
	[Vector2(17.5, 1.2), Vector2(15.3, -2.4), Vector2(15.3, -8.0)],
	[Vector2(17.5, 0.0), Vector2(15.0, -2.4), Vector2(13.0, -4.6), Vector2(13.0, -10.1)],
	[Vector2(17.5, -0.9), Vector2(15.0, -2.4), Vector2(13.0, -4.6), Vector2(13.1, -12.1)],
	[Vector2(17.5, 0.9), Vector2(15.0, -2.4), Vector2(13.0, -4.6), Vector2(13.2, -14.2)],
	[Vector2(17.5, -0.3), Vector2(15.3, -2.4), Vector2(15.4, -9.7)],
	[Vector2(17.5, 0.3), Vector2(15.0, -2.4), Vector2(13.0, -4.6), Vector2(13.0, -7.4)],
	# out of the pub, the museum and the harbour office into the lane behind it
	[Vector2(31.7, 13.3), Vector2(29.5, 12.8), Vector2(30.2, 6.0)],
	[Vector2(31.2, -15.0), Vector2(30.4, -8.0)],
	[Vector2(41.6, -1.0), Vector2(31.5, 0.5)],
	[Vector2(31.7, 13.3), Vector2(29.5, 12.8), Vector2(29.8, 9.0), Vector2(31.4, 3.4)],
	[Vector2(31.2, -15.0), Vector2(31.7, -5.2)],
]
## which of the crew's faces the townsfolk borrow
const FOLK := [11, 7, 23, 42, 5, 31, 77]

var world: Node3D
var stats: Array = []
var crew: Array = []
var _t := 0.0
var _cam: Camera3D
var _pivot: Node3D
var _next_ring := 0.0
var _rings := 0
var _next_firework := 9.0
var _folk: Array[SailorModel] = []
var _agnes: SailorModel
var _credits: Control
var _credit_lines: VBoxContainer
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
	# [starts at, camera from, camera to, looking from, looking to], in the
	# quay's own space. Each shot is one slow drift, with a clean cut to the next.
	_shots = [
		[0.0, Vector3(8.0, 2.6, -16.0), Vector3(6.2, 4.0, -24.0), tower + Vector3(0, 12.0, 0), tower + Vector3(0, 12.6, 0)],
		# the crowd on the quay, from over the water
		[5.0, Vector3(7.2, 4.6, -0.5), Vector3(8.6, 3.9, -4.8), Vector3(14.6, 3.2, -11.5), Vector3(14.2, 3.2, -12.5)],
		[9.0, Vector3(9.0, 5.5, 18.0), Vector3(9.0, 7.2, 24.0), Vector3(28.0, 2.0, -2.0), Vector3(29.0, 2.4, -7.0)],
		# credits: from the quay edge, the tower on the right and the
		# fireworks out over the sea, the shop behind the camera
		[12.5, Vector3(9.0, 4.5, 18.0), Vector3(5.0, 7.0, 24.0), Vector3(-5.0, 22.0, -20.0), Vector3(-8.0, 24.0, -18.0)],
	]
	_spawn_townsfolk()
	_spawn_agnes()
	_build_credits()
	_place_camera(0.0)
	world.weather.dusk_want = 1.0
	tree_exiting.connect(func() -> void: world.weather.dusk_want = 0.0)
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
	# after a hitch, carry on from where it was rather than jump ahead
	delta = minf(delta, 0.05)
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
	# townsfolk out of the doors while the bell's swinging, then hopping about
	for i in _folk.size():
		var f := _folk[i]
		var path: PackedVector3Array = f.get_meta("path")
		var walked := maxf(_t - 2.5 - i * 0.12, 0.0) * WALK_SPEED
		var waiting := walked <= 0.0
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
		f.position = p
		# run out, then turn to the barge and cheer
		f.rotation.y = lerp_angle(f.rotation.y, atan2(-heading.x, -heading.z), 1.0 - exp(-8.0 * delta))
		var running := not arrived and not waiting
		f.animate(delta, 1.0 if running else 0.0, _t * 9.0 + i, -1.0, f.rotation.y, {
			"sprint": 0.6 if running else 0.0,
			"cheer_k": fposmod(_t * 0.5 + i * 0.37, 1.0) if arrived else -1.0})
	if _agnes != null:
		_agnes.animate(delta, 0.0, 0.0, -1.0, _agnes.rotation.y, {"cheer_k": fposmod(_t * 0.4, 1.0)})
	if _t >= _next_firework and _t < SECONDS - 3.0:
		_next_firework = _t + _rng.randf_range(0.35, 0.8)
		var colors := [Color(1.0, 0.3, 0.25), Color(1.0, 0.85, 0.3), Color(0.35, 0.8, 1.0), Color(0.5, 1.0, 0.5), Color(1.0, 0.5, 0.95)]
		var at := Vector3(_rng.randf_range(-50.0, -14.0), _rng.randf_range(24.0, 42.0), _rng.randf_range(-48.0, 4.0))
		Fx.firework(self, _to_world(at), colors[_rng.randi() % colors.size()])
		get_tree().create_timer(0.25).timeout.connect(func() -> void:
			Sfx.play("bang", null, -10.0, 0.25, "SFX", 0.55))
	if _t >= CREDITS_AT and not _credits.visible:
		_roll_credits()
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
	var i := _shots.size() - 1
	while i > 0 and t < float(_shots[i][0]):
		i -= 1
	var shot: Array = _shots[i]
	var until: float = _shots[i + 1][0] if i + 1 < _shots.size() else SECONDS
	var k := clampf((t - float(shot[0])) / (until - float(shot[0])), 0.0, 1.0)
	_cam.global_position = _to_world((shot[1] as Vector3).lerp(shot[2], k))
	_cam.look_at(_to_world((shot[3] as Vector3).lerp(shot[4], k)), Vector3.UP)


## The townsfolk who pour out of the rebuilt buildings onto the quay.
func _spawn_townsfolk() -> void:
	for i in ROUTES.size():
		var f := _person(FOLK[i % FOLK.size()], i % 6)
		var path := PackedVector3Array()
		for at: Vector2 in ROUTES[i]:
			path.append(Vector3(at.x, TownScene.DECK_Y, at.y))
		f.set_meta("path", path)
		f.position = path[0]
		_folk.append(f)


## One of the locals: the crew's bodies in their own hats, hands free to wave.
func _person(seed_value: int, hat: int) -> SailorModel:
	var m := SailorModel.new()
	world.scenery.world_root.add_child(m)
	m.build(seed_value, Color(0.4, 0.45, 0.5), false, -1, {"hat": hat})
	m.put_shovel_down()
	tree_exiting.connect(m.queue_free)
	return m


## Agnes Pike, very old now, in her harbourmaster's cap, waving from the belfry.
func _spawn_agnes() -> void:
	_agnes = _person(58, 1)
	_agnes.position = TownScene.TOWER_POS + Vector3(-2.0, 10.2, 0.9)
	_agnes.rotation.y = PI / 2
	for mi in _agnes.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for i in m3.mesh.get_surface_count():
			var hair := m3.mesh.surface_get_material(i) as BaseMaterial3D
			if hair != null and "hair" in hair.resource_name.to_lower():
				hair = hair.duplicate()
				hair.albedo_texture = null
				hair.albedo_color = Color(0.9, 0.9, 0.93)
				m3.set_surface_override_material(i, hair)


## Built up front and kept hidden, so nothing has to be made mid-shot.
func _build_credits() -> void:
	_credits = Control.new()
	_credits.visible = false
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
	_credit_lines = box


func _roll_credits() -> void:
	_credits.visible = true
	var box := _credit_lines
	for i in box.get_child_count():
		var c := box.get_child(i) as Control
		var tw := c.create_tween()
		tw.tween_interval(0.25 * i)
		tw.tween_property(c, "modulate:a", 1.0, 0.8)
