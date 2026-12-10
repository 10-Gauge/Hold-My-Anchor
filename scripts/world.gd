extends Node3D
## The test zone: a stretch of low-tide mud, the barge, its crane, and one
## buried car. Also owns the shared game state and all the host-side rules,
## and pushes a snapshot of it to clients 20 times a second.

const CraneScript := preload("res://scripts/crane.gd")
const SalvageScript := preload("res://scripts/salvage.gd")
const PlayerScript := preload("res://scripts/player.gd")

const DECK_Y := 2.0
const BARGE_SIZE := Vector3(10.0, 2.0, 16.0)
const CRANE_POS := Vector3(0.0, DECK_Y, -5.0)
const SNAPSHOT_RATE := 20.0
const DIG_PER_SHOVEL := 0.035
const DIG_COOLDOWN_MS := 300
const HOOK_REACH := 2.5
const CLIP_REACH := 2.0
const CAB_REACH := 2.2
const HAUL_VALUE := 600

const SMALL_FINDS := [
	["a bottle cap", 1], ["a bent fork", 2], ["a soggy boot", 1],
	["somebody's dentures", 4], ["half a doubloon", 8], ["a sand dollar", 3],
	["a rusty spanner", 3], ["a tin of mystery fish", 2], ["a glass eye", 6],
]
const BARKS_HOOKED := [
	"Hooked! Haul away, ya barnacles!",
	"She's clipped on. Don't you damn well drop her.",
	"Clipped! Hold my anchor...",
	"Hooked the bastard! Up she goes!",
]
const BARKS_FREE := [
	"SHLORRRP! The mud let go!",
	"She's loose! Bloody finally!",
	"Out she comes, stinkin' like hell!",
]
const BARKS_STALL := [
	"Winch is groaning! Dig the blasted thing out more!",
	"She won't budge. More shovels, less gawping, ya lazy arses!",
	"Bollocks, she's still stuck. Keep diggin'!",
]
const AUTOSAVE_SECONDS := 120.0

var crane: CraneScript
var car: SalvageScript
var players_root: Node3D
var money := 0
var hauls := 0
var playtime := 0.0
var hook_holder := 0  # peer holding the hook to guide it, 0 = nobody

var _hud: CanvasLayer
var _info_label: Label
var _hint_label: Label
var _crane_label: Label
var _signal_label: Label
var _toast_box: VBoxContainer
var _signal_timer := 0.0
var _snap_accum := 0.0
var _last_dig_ms: Dictionary = {}
var _delivering := false
var _last_stall_bark_ms := 0
var _autosave_accum := 0.0
var _sun: DirectionalLight3D

# client-side smoothing targets
var _net_hook_xf := Transform3D()
var _net_car_xf := Transform3D()
var _has_snapshot := false


func _ready() -> void:
	_build_environment()
	_build_seabed()
	_build_barge()
	_build_hud()

	crane = CraneScript.new()
	crane.name = "Crane"
	crane.position = CRANE_POS
	add_child(crane)

	car = SalvageScript.new()
	car.name = "Car"
	add_child(car)
	car.bury_at(Vector3(1.5, 0, -14.0), 0.35)
	car.broke_free.connect(_on_car_broke_free)

	players_root = Node3D.new()
	players_root.name = "Players"
	add_child(players_root)

	if not multiplayer.is_server():
		# clients never simulate; they follow the host's snapshots
		crane.hook.freeze = true
		car.freeze = true
	elif not Saves.current_id.is_empty():
		_load_from_save()

	Net.roster_changed.connect(_sync_players)
	_sync_players()


# --- World building ---------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.45, 0.62, 0.8)
	sky_mat.sky_horizon_color = Color(0.85, 0.8, 0.72)
	sky_mat.ground_horizon_color = Color(0.7, 0.65, 0.55)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.8, 0.8, 0.78)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-50, -35, 0)
	_sun.light_color = Color(1.0, 0.93, 0.8)
	_sun.shadow_enabled = Settings.shadows_enabled()
	add_child(_sun)
	Settings.changed.connect(func() -> void: _sun.shadow_enabled = Settings.shadows_enabled())


func _build_seabed() -> void:
	add_child(Build.static_box(Vector3(200, 2, 200), Vector3(0, -1, 0), Color(0.42, 0.34, 0.24), "Seabed"))

	# the sea, sulking out past the mudflats
	var sea := Build.box_mesh(Vector3(400, 0.1, 200), Color(0.2, 0.4, 0.5))
	sea.position = Vector3(0, 0.02, -160)
	add_child(sea)

	# scattered junk and rocks so the mud isn't a featureless brown void
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234  # same layout on every peer
	for i in 40:
		var pos := Vector3(rng.randf_range(-45, 45), 0, rng.randf_range(-45, 30))
		if absf(pos.x) < 8.0 and pos.z > -20.0:
			continue  # keep the barge and dig site clear
		var size := Vector3(rng.randf_range(0.3, 1.6), rng.randf_range(0.2, 0.9), rng.randf_range(0.3, 1.6))
		var shade := rng.randf_range(0.25, 0.5)
		var rock := Build.box_mesh(size, Color(shade, shade * 0.95, shade * 0.85))
		rock.position = pos + Vector3(0, size.y * 0.4, 0)
		rock.rotation.y = rng.randf() * TAU
		add_child(rock)


func _build_barge() -> void:
	var barge := Node3D.new()
	barge.name = "Barge"
	add_child(barge)
	var hull_color := Color(0.55, 0.22, 0.16)
	var deck_color := Color(0.45, 0.38, 0.3)
	barge.add_child(Build.static_box(BARGE_SIZE, Vector3(0, 1.0, 0), hull_color, "Hull"))
	var deck := Build.box_mesh(Vector3(BARGE_SIZE.x - 0.2, 0.05, BARGE_SIZE.z - 0.2), deck_color)
	deck.position = Vector3(0, DECK_Y + 0.025, 0)
	barge.add_child(deck)

	# low rails, with a gap on the ramp side
	var rail_color := Color(0.8, 0.75, 0.6)
	var hx := BARGE_SIZE.x * 0.5
	var hz := BARGE_SIZE.z * 0.5
	barge.add_child(Build.static_box(Vector3(BARGE_SIZE.x, 0.5, 0.15), Vector3(0, DECK_Y + 0.25, hz), rail_color))
	barge.add_child(Build.static_box(Vector3(BARGE_SIZE.x, 0.5, 0.15), Vector3(0, DECK_Y + 0.25, -hz), rail_color))
	barge.add_child(Build.static_box(Vector3(0.15, 0.5, BARGE_SIZE.z), Vector3(-hx, DECK_Y + 0.25, 0), rail_color))
	barge.add_child(Build.static_box(Vector3(0.15, 0.5, 5.0), Vector3(hx, DECK_Y + 0.25, -5.5), rail_color))
	barge.add_child(Build.static_box(Vector3(0.15, 0.5, 5.0), Vector3(hx, DECK_Y + 0.25, 5.5), rail_color))

	# ramp down to the mud on the starboard side
	var ramp := Build.static_box(Vector3(6.6, 0.3, 3.0), Vector3(hx + 3.0, 0.88, 0), Color(0.5, 0.42, 0.3), "Ramp")
	ramp.rotation.z = -atan2(DECK_Y, 6.0)
	barge.add_child(ramp)

	# painted drop zone on the aft deck
	var zone := Build.box_mesh(Vector3(7.0, 0.02, 7.0), Color(0.95, 0.85, 0.2, 1.0))
	zone.position = Vector3(0, DECK_Y + 0.06, 3.5)
	barge.add_child(zone)
	var zone_inner := Build.box_mesh(Vector3(6.4, 0.025, 6.4), deck_color.darkened(0.1))
	zone_inner.position = Vector3(0, DECK_Y + 0.065, 3.5)
	barge.add_child(zone_inner)
	var sign_label := Label3D.new()
	sign_label.text = "DROP SALVAGE HERE"
	sign_label.font_size = 72
	sign_label.pixel_size = 0.006
	sign_label.rotation_degrees = Vector3(-90, 0, 0)
	sign_label.position = Vector3(0, DECK_Y + 0.08, 6.6)
	sign_label.modulate = Color(0.95, 0.85, 0.2)
	barge.add_child(sign_label)

	# wheelhouse, mostly so the barge reads as a boat
	barge.add_child(Build.static_box(Vector3(3.0, 2.4, 2.2), Vector3(-2.8, DECK_Y + 1.2, -1.2), Color(0.85, 0.85, 0.8), "Wheelhouse"))
	var name_label := Label3D.new()
	name_label.text = "THE OPTIMIST"
	name_label.font_size = 96
	name_label.pixel_size = 0.008
	name_label.position = Vector3(0, 1.2, BARGE_SIZE.z * 0.5 + 0.02)
	name_label.modulate = Color(0.95, 0.9, 0.8)
	barge.add_child(name_label)


func _in_drop_zone(p: Vector3) -> bool:
	return absf(p.x) < 3.6 and p.z > -0.1 and p.z < 7.1 and p.y > DECK_Y - 0.5 and p.y < DECK_Y + 4.0


func spawn_point(peer_id: int) -> Vector3:
	var ids := Net.roster.keys()
	ids.sort()
	var index := maxi(ids.find(peer_id), 0)
	return Vector3(-1.5 + index * 1.2, DECK_Y + 0.1, 1.0)


# --- Players ----------------------------------------------------------------

func _sync_players() -> void:
	var names := PackedStringArray()
	for id in Net.roster.keys():
		names.append(Net.roster[id]["name"])
	print("Crew aboard: ", ", ".join(names))
	for child in players_root.get_children():
		if not Net.roster.has(int(String(child.name))):
			if hook_holder == int(String(child.name)):
				hook_holder = 0
			if multiplayer.is_server() and crane.operator_id == int(String(child.name)):
				crane.operator_id = 0
			child.queue_free()
	for id in Net.roster.keys():
		var node_name := str(id)
		if players_root.has_node(node_name):
			continue
		var p: PlayerScript = PlayerScript.new()
		p.name = node_name
		p.peer_id = id
		p.display_name = Net.roster[id]["name"]
		p.crew_color = Net.roster[id]["color"]
		p.world = self
		p.set_multiplayer_authority(id)
		p.position = spawn_point(id)
		players_root.add_child(p)


func player_node(id: int) -> PlayerScript:
	return players_root.get_node_or_null(str(id)) as PlayerScript


func local_player() -> PlayerScript:
	return player_node(multiplayer.get_unique_id())


# --- Host simulation --------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	playtime += delta
	_autosave_accum += delta
	if _autosave_accum >= AUTOSAVE_SECONDS:
		_autosave_accum = 0.0
		save_now(false)
		if not Saves.current_id.is_empty():
			_toast("Autosaved.")
	crane.server_step(delta)
	_server_hook_guiding()
	_server_check_break_free()
	_server_check_delivery()

	_snap_accum += delta
	if _snap_accum >= 1.0 / SNAPSHOT_RATE:
		_snap_accum = 0.0
		_send_snapshot()


func _server_hook_guiding() -> void:
	if hook_holder == 0 or crane.attached != null:
		return
	var p := player_node(hook_holder)
	if p == null:
		hook_holder = 0
		return
	var to: Vector3 = p.hand_position() - crane.hook.global_position
	if to.length() > 4.0:
		var who := Net.player_name(hook_holder)
		hook_holder = 0
		_toast.rpc("%s lost their grip on the hook." % who)
		return
	var m: float = crane.hook.mass
	crane.hook.apply_central_force(to * m * 30.0 - crane.hook.linear_velocity * m * 8.0)


func _server_check_break_free() -> void:
	if crane.attached != car or not car.buried:
		return
	var pull := minf(crane.tension_kg, CraneScript.CAPACITY_KG)
	if pull >= car.required_pull_kg():
		car.break_free()
	elif crane.stalled and Time.get_ticks_msec() - _last_stall_bark_ms > 5000:
		_last_stall_bark_ms = Time.get_ticks_msec()
		_toast.rpc(BARKS_STALL.pick_random())


func _server_check_delivery() -> void:
	if _delivering:
		return
	if car.global_position.y < -15.0:
		_respawn_car()
		return
	if car.buried or crane.attached == car:
		return
	if car.linear_velocity.length() > 0.3:
		return
	if not _in_drop_zone(car.global_position):
		return
	_delivering = true
	money += HAUL_VALUE
	hauls += 1
	_toast.rpc("Hauled the %s aboard! +$%d" % [car.item_name, HAUL_VALUE])
	save_now(false)
	get_tree().create_timer(3.0).timeout.connect(_respawn_car)


func _respawn_car(announce: bool = true) -> void:
	if crane.attached == car:
		crane.detach()
	var x := randf_range(-5.5, 5.5)
	var z := randf_range(-15.0, -11.5)
	car.bury_at(Vector3(x, 0, z), randf_range(-PI, PI))
	_delivering = false
	if announce:
		_toast.rpc("The tide coughed up another one. Get digging!")


func _on_car_broke_free() -> void:
	_toast.rpc(BARKS_FREE.pick_random())


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


@rpc("any_peer", "call_local", "unreliable_ordered")
func crane_input(v: Vector3) -> void:
	if not multiplayer.is_server():
		return
	if _sender() == crane.operator_id:
		crane.set_operator_input(v)


@rpc("any_peer", "call_local", "reliable")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var p := player_node(id)
	if p == null:
		return
	var who := Net.player_name(id)

	# 1. climb out of the cab
	if crane.operator_id == id:
		crane.operator_id = 0
		_toast.rpc("%s climbed out of the cab." % who)
		return

	# 2. climb into the cab
	if crane.operator_id == 0 and p.global_position.distance_to(crane.cab_seat_global()) < CAB_REACH:
		crane.operator_id = id
		if hook_holder == id:
			hook_holder = 0
		_toast.rpc("%s is on the crane. God help us." % who)
		return

	# 3. hook stuff
	var hand: Vector3 = p.hand_position()
	if hand.distance_to(crane.hook.global_position) > HOOK_REACH:
		return
	if crane.attached != null:
		crane.detach()
		_toast.rpc("%s unclipped the hook." % who)
		return
	if car.tow_ring_exposed() and crane.hook.global_position.distance_to(car.attach_point_global()) < CLIP_REACH:
		hook_holder = 0
		crane.attach(car)
		_toast.rpc("%s: %s" % [who, BARKS_HOOKED.pick_random()])
		return
	if hook_holder == id:
		hook_holder = 0
	else:
		hook_holder = id


@rpc("any_peer", "call_local", "reliable")
func request_let_go() -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	if id == crane.operator_id and crane.attached != null:
		crane.detach()
		_toast.rpc("%s let go of the load. Stand clear!" % Net.player_name(id))


@rpc("any_peer", "call_local", "reliable")
func request_dig() -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var now := Time.get_ticks_msec()
	if now - int(_last_dig_ms.get(id, 0)) < DIG_COOLDOWN_MS:
		return
	_last_dig_ms[id] = now
	var p := player_node(id)
	if p == null:
		return
	var flat := car.global_position - p.global_position
	flat.y = 0
	if flat.length() > 4.0:
		return
	var was_exposed: bool = car.tow_ring_exposed()
	if not car.add_dig(DIG_PER_SHOVEL):
		return
	var who := Net.player_name(id)
	if not was_exposed and car.tow_ring_exposed():
		_toast.rpc("%s found the tow ring! Get the hook over here!" % who)
	if randf() < 0.18:
		var find: Array = SMALL_FINDS.pick_random()
		money += int(find[1])
		_toast.rpc("%s dug up %s (+$%d)" % [who, find[0], find[1]])


# --- Saving ---------------------------------------------------------------------

func get_save_data() -> Dictionary:
	var data := {
		"money": money,
		"hauls": hauls,
		"crane": {"yaw": crane.yaw, "boom": crane.boom_length, "rope": crane.rope_length},
		"car": {},
	}
	# A car that's mid-payout gets a fresh one on load instead of paying twice.
	if not _delivering:
		var xf := car.global_transform
		var q := xf.basis.get_rotation_quaternion()
		data["car"] = {
			"pos": [xf.origin.x, xf.origin.y, xf.origin.z],
			"rot": [q.x, q.y, q.z, q.w],
			"dig": car.dig,
			"buried": car.buried,
		}
	return data


## Host only. Writes to the current save, if this session has one.
func save_now(announce: bool) -> void:
	if not multiplayer.is_server() or Saves.current_id.is_empty():
		return
	var ok := Saves.write_world(Saves.current_id, get_save_data(), playtime)
	if not ok:
		_toast("Couldn't save the game! Check your disk space.")
	elif announce:
		_toast("Game saved.")


func _load_from_save() -> void:
	var data := Saves.read(Saves.current_id)
	if data.is_empty():
		return
	var meta: Dictionary = data.get("meta", {})
	playtime = float(meta.get("playtime", 0.0))
	var w: Dictionary = data.get("world", {})
	if w.is_empty():
		_toast("Welcome aboard %s. Mind the mud." % str(meta.get("name", "the barge")))
		return
	money = int(w.get("money", 0))
	hauls = int(w.get("hauls", 0))

	var c: Dictionary = w.get("crane", {})
	if not c.is_empty():
		crane.yaw = float(c.get("yaw", 0.0))
		crane.boom_length = float(c.get("boom", 8.0))
		crane.rope_length = float(c.get("rope", 5.0))
		crane.reset_hook()

	var cd: Dictionary = w.get("car", {})
	if cd.is_empty() or not cd.has("pos"):
		_respawn_car(false)
	else:
		var p: Array = cd["pos"]
		var r: Array = cd.get("rot", [0, 0, 0, 1])
		car.global_transform = Transform3D(
			Basis(Quaternion(float(r[0]), float(r[1]), float(r[2]), float(r[3])).normalized()),
			Vector3(float(p[0]), float(p[1]), float(p[2])))
		car.buried = bool(cd.get("buried", true))
		car.dig = float(cd.get("dig", 0.0))
		car.freeze = car.buried
		car.refresh_visuals()
	_toast("Welcome back to %s." % str(meta.get("name", "the barge")))


# --- Snapshot ---------------------------------------------------------------

func _send_snapshot() -> void:
	var args := [
		crane.yaw, crane.boom_length, crane.rope_length,
		crane.hook.global_transform, car.global_transform,
		car.dig, car.buried, crane.attached != null,
		crane.operator_id, hook_holder, crane.tension_kg, crane.stalled, money,
		hauls,
	]
	for id in Net.roster.keys():
		if id == 1:
			continue
		_snapshot.rpc_id(id, args)


@rpc("authority", "call_remote", "unreliable_ordered")
func _snapshot(s: Array) -> void:
	crane.apply_snapshot(s[0], s[1], s[2])
	_net_hook_xf = s[3]
	_net_car_xf = s[4]
	car.dig = s[5]
	car.buried = s[6]
	var is_attached: bool = s[7]
	if is_attached and crane.attached == null:
		crane.attach(car)
	elif not is_attached and crane.attached != null:
		crane.detach()
	crane.operator_id = s[8]
	hook_holder = s[9]
	crane.tension_kg = s[10]
	crane.stalled = s[11]
	money = s[12]
	hauls = s[13]
	car.refresh_visuals()
	if not _has_snapshot:
		_has_snapshot = true
		crane.hook.global_transform = _net_hook_xf
		car.global_transform = _net_car_xf


# --- Presentation (all peers) -----------------------------------------------

func _process(delta: float) -> void:
	if not multiplayer.is_server() and _has_snapshot:
		var t := 1.0 - exp(-15.0 * delta)
		crane.hook.global_transform = crane.hook.global_transform.interpolate_with(_net_hook_xf, t)
		car.global_transform = car.global_transform.interpolate_with(_net_car_xf, t)
	_update_hud(delta)


@rpc("authority", "call_local", "reliable")
func _toast(text: String) -> void:
	var label := Label.new()
	label.text = Settings.filter_salty(text)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	_toast_box.add_child(label)
	var tween := label.create_tween()
	tween.tween_interval(3.5)
	tween.tween_property(label, "modulate:a", 0.0, 0.8)
	tween.tween_callback(label.queue_free)
	while _toast_box.get_child_count() > 6:
		_toast_box.get_child(0).free()


func on_hand_signal(who: String, text: String) -> void:
	_signal_label.text = "%s signals: %s" % [who, text]
	_signal_label.visible = true
	_signal_timer = 2.5


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "HUD"
	add_child(_hud)

	_info_label = _make_label(20)
	_info_label.position = Vector2(16, 12)
	_hud.add_child(_info_label)

	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toast_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast_box.position += Vector2(-16, 12)
	_toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_hud.add_child(_toast_box)

	var crosshair := _make_label(22)
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud.add_child(crosshair)

	_signal_label = _make_label(34)
	_signal_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_signal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_signal_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_signal_label.position.y = 70
	_signal_label.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	_signal_label.visible = false
	_hud.add_child(_signal_label)

	_hint_label = _make_label(20)
	_hint_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_label.position.y -= 40
	_hud.add_child(_hint_label)

	_crane_label = _make_label(18)
	_crane_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_crane_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_crane_label.position += Vector2(16, -16)
	_hud.add_child(_crane_label)


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _update_hud(delta: float) -> void:
	if _signal_timer > 0.0:
		_signal_timer -= delta
		if _signal_timer <= 0.0:
			_signal_label.visible = false

	var crew := PackedStringArray()
	for id in Net.roster.keys():
		crew.append(Net.roster[id]["name"])
	_info_label.text = "$%d      Hauls: %d      Crew: %s" % [money, hauls, ", ".join(crew)]

	var me := local_player()
	if me == null:
		_hint_label.text = ""
		_crane_label.text = ""
		return
	var my_id := multiplayer.get_unique_id()
	var load_t: float = crane.tension_kg / 1000.0
	var cap_t: float = CraneScript.CAPACITY_KG / 1000.0

	if crane.operator_id == my_id:
		var lines := PackedStringArray([
			"CRANE   A/D swing   W/S boom   R haul in   F pay out   X let go   E climb out",
			"Load %.1f t / %.1f t    Boom %.1f m    Rope %.1f m" % [load_t, cap_t, crane.boom_length, crane.rope_length],
		])
		if crane.stalled:
			lines.append("WINCH STALLED: too heavy. Tell 'em to dig!")
		_crane_label.text = "\n".join(lines)
	else:
		_crane_label.text = ""

	_hint_label.text = _context_hint(me, my_id) if Settings.show_hints() else ""


func _context_hint(me: PlayerScript, my_id: int) -> String:
	if crane.operator_id == my_id:
		return ""
	var hand: Vector3 = me.hand_position()
	var hook_near := hand.distance_to(crane.hook.global_position) <= HOOK_REACH
	var flat := car.global_position - me.global_position
	flat.y = 0
	var near_car := flat.length() <= 3.6

	if crane.operator_id == 0 and me.global_position.distance_to(crane.cab_seat_global()) < CAB_REACH:
		return "[E] Climb into the crane cab"
	if hook_near:
		if crane.attached != null:
			return "[E] Unclip the hook"
		if car.tow_ring_exposed() and crane.hook.global_position.distance_to(car.attach_point_global()) < CLIP_REACH:
			return "[E] Clip the hook to the tow ring"
		if hook_holder == my_id:
			return "Guiding the hook. Walk it to the tow ring.   [E] Let go"
		return "[E] Grab the hook and guide it"
	if near_car and car.buried:
		var stuck: float = car.required_pull_kg() / 1000.0
		var ring := "tow ring showing" if car.tow_ring_exposed() else "tow ring still buried"
		return "[Click] Dig   Stuck %.1f t vs crane %.1f t   Dug %d%%   (%s)" % [stuck, CraneScript.CAPACITY_KG / 1000.0, int(car.dig * 100.0), ring]
	return ""
