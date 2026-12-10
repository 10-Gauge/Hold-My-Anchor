extends Control
## The crew lobby: everyone picks which sailor they are, and the skipper
## (whoever's hosting) starts the voyage once the crew's sorted. Maritime law
## says nobody sails without at least one peg leg aboard, so the Start button
## stays shut until somebody's stumping about on one.
##
## Opens by itself when you come aboard, and later from the sea chest or [C]
## to swap sailors.

signal closed

const CARD_W := 290.0
const PREVIEW := Vector2(100, 150)
const BADGE_GOLD := Color(0.95, 0.75, 0.2)
const GOOD := Color(0.55, 0.85, 0.45)
const BAD := Color(1.0, 0.55, 0.4)

var _cards: Array = []  # [{root, button, status, preview}]
var _crew_label: Label
var _status: Label
var _start_btn: Button
var _refused := ""
var _refused_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.theme()
	add_child(UIKit.backdrop(Color(0, 0, 0, 0.55)))
	var p := UIKit.panel(CARD_W * 4 + 30)
	add_child(UIKit.centered(p))
	var box := UIKit.vbox(8)
	p.add_child(box)
	box.add_child(UIKit.title("Choose Your Sailor", 34))
	var sub := UIKit.label("By order of the Harbour Master: no barge leaves port without at least one peg leg aboard.", 14, UIKit.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for i in Crew.count():
		grid.add_child(_make_card(i))

	_crew_label = UIKit.label("", 15, UIKit.TEXT)
	_crew_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_crew_label)
	_status = UIKit.label("", 16, UIKit.ACCENT)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	_start_btn = UIKit.button("Start the voyage!", _on_start, 20)
	_start_btn.custom_minimum_size = Vector2(300, 50)
	buttons.add_child(_start_btn)
	var back := UIKit.button("Back to the deck  [C]", close, 18)
	back.custom_minimum_size = Vector2(260, 50)
	buttons.add_child(back)

	Net.roster_changed.connect(_refresh)
	Net.pick_refused.connect(_on_refused)
	_refresh()


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("crew"):
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	if _refused_t > 0.0:
		_refused_t -= delta
		if _refused_t <= 0.0:
			_refresh_status()
	var t := Time.get_ticks_msec() / 1000.0
	var mine := Net.my_character()
	for i in _cards.size():
		var c: Dictionary = _cards[i]
		var pivot: Node3D = c["pivot"]
		var model: SailorModel = c["model"]
		# a slow look about, a bit livelier for whoever's yours
		pivot.rotation.y = sin(t * 0.6 + i * 1.3) * 0.55
		var cheer := -1.0
		if i == mine:
			cheer = fmod(t * 0.45 + 0.2, 1.0)
		model.animate(delta, 0.0, 0.0, -1.0, pivot.rotation.y, {"cheer_k": cheer})


func _make_card(idx: int) -> Control:
	var info := Crew.info(idx)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(CARD_W, 0)
	card.add_theme_stylebox_override("panel", UIArt.box_from(UIArt.parchment(320, 320), 26, Vector4(12, 10, 12, 10)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	card.add_child(h)

	# a little live portrait of the sailor
	var vp := SubViewport.new()
	vp.size = Vector2i(PREVIEW * 2.0)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	card.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.82, 0.78)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 2.6, 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	var pivot := Node3D.new()
	vp.add_child(pivot)
	var model := SailorModel.new()
	pivot.add_child(model)
	model.build(int(info["seed"]), info["color"], false, 1 if info["peg"] else 0)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.transform = Transform3D(Basis(), Vector3(0.0, 1.12, -4.1)).looking_at(Vector3(0.0, 0.98, 0.0), Vector3.UP)
	vp.add_child(cam)
	cam.current = true
	var tex := TextureRect.new()
	tex.texture = vp.get_texture()
	tex.custom_minimum_size = PREVIEW
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(tex)

	var col := UIKit.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(col)
	var name_label := UIKit.label(str(info["name"]), 19, UIKit.INK)
	name_label.add_theme_font_override("font", UIKit.heading_font())
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	col.add_child(name_label)
	var badge := UIKit.label("PEG LEG" if info["peg"] else "two good legs", 12, Color(0.6, 0.12, 0.08) if info["peg"] else Color(0.2, 0.1, 0.04, 0.55))
	if info["peg"]:
		badge.add_theme_font_override("font", UIKit.heading_font())
	col.add_child(badge)
	var bio := UIKit.label(str(info["bio"]), 12, Color(0.2, 0.1, 0.04, 0.85))
	bio.custom_minimum_size = Vector2(CARD_W - PREVIEW.x - 32, 0)
	bio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(bio)
	var btn := UIKit.button("Pick", func() -> void: _pick(idx), 15)
	btn.custom_minimum_size = Vector2(0, 34)
	col.add_child(btn)
	_cards.append({"root": card, "button": btn, "pivot": pivot, "model": model})
	return card


func _pick(idx: int) -> void:
	Net.pick_character(idx)


func _on_start() -> void:
	Net.start_voyage()


func _on_refused(reason: String) -> void:
	_refused = reason
	_refused_t = 3.5
	_status.text = reason
	_status.add_theme_color_override("font_color", BAD)


func _refresh() -> void:
	if not is_inside_tree():
		return
	var me := multiplayer.get_unique_id()
	for i in _cards.size():
		var c: Dictionary = _cards[i]
		var btn: Button = c["button"]
		var card: Control = c["root"]
		var holder := Net.holder_of(i)
		if holder == me:
			btn.text = "That's you!"
			btn.disabled = true
			card.modulate = Color(1.08, 1.04, 0.92)
		elif holder != 0:
			btn.text = "Taken by %s" % Net.player_name(holder)
			btn.disabled = true
			card.modulate = Color(0.62, 0.62, 0.62)
		else:
			btn.text = "Pick" if Net.my_character() < 0 else "Swap to this one"
			btn.disabled = false
			card.modulate = Color.WHITE
	var parts := PackedStringArray()
	for id in Net.roster.keys():
		var ch := Net.character_of(id)
		var who := str(Net.roster[id]["name"])
		if Crew.valid(ch):
			parts.append("%s as %s%s" % [who, Crew.display(ch), " (peg leg)" if Crew.has_peg(ch) else ""])
		else:
			parts.append("%s (picking...)" % who)
	_crew_label.text = "Aboard:  " + "   ·   ".join(parts)
	_start_btn.visible = multiplayer.is_server() and not Net.crew_ready
	_start_btn.disabled = not Net.start_problem().is_empty()
	if _refused_t <= 0.0:
		_refresh_status()


func _refresh_status() -> void:
	var problem := Net.start_problem()
	var color := UIKit.ACCENT
	var text := ""
	if Net.crew_ready:
		text = "The voyage is on. Swap sailors any time at the sea chest on deck."
		color = GOOD
	elif problem.is_empty():
		text = "Crew's sorted and the law's satisfied. " + ("Start when you're ready!" if multiplayer.is_server() else "Waiting for the skipper to start.")
		color = GOOD
	else:
		text = problem
		if not multiplayer.is_server() and not problem.begins_with("Waiting"):
			text += " (The skipper starts the voyage.)"
		color = BAD if problem.begins_with("It's the law") else UIKit.ACCENT
	_status.text = text
	_status.add_theme_color_override("font_color", color)
