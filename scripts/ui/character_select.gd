extends Control
## The crew lobby: everyone picks which sailor they are, and the skipper
## (whoever's hosting) starts the voyage once the crew's sorted. Maritime law
## says nobody sails without at least one peg leg aboard, so the Start button
## stays shut until somebody's stumping about on one.
##
## Opens by itself when you come aboard, and later from the sea chest or [C]
## to swap sailors. The Wardrobe tab is the sea chest proper: hats, pets and
## face bits the crew has earned (nothing in here is ever for sale).

signal closed

const CARD_W := 290.0
const PREVIEW := Vector2(100, 150)
const BADGE_GOLD := Color(0.95, 0.75, 0.2)
const GOOD := Color(0.55, 0.85, 0.45)
const BAD := Color(1.0, 0.55, 0.4)

var world: Node  # for the crew's progress (what's been earned)
var start_tab := "sailors"

var _cards: Array = []  # [{root, button, pivot, model}]
var _sailors_page: Control
var _wardrobe_page: Control
var _tab_sailors: Button
var _tab_wardrobe: Button
var _ward_vp: SubViewport
var _ward_pivot: Node3D
var _ward_model: SailorModel
var _ward_built := ""
var _ward_items: Array = []  # [{slot, idx, button, note}]
var _ward_title: Label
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
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 12)
	box.add_child(tabs)
	_tab_sailors = UIKit.button("Choose Your Sailor", func() -> void: _show_tab("sailors"), 22)
	_tab_sailors.custom_minimum_size = Vector2(300, 46)
	tabs.add_child(_tab_sailors)
	_tab_wardrobe = UIKit.button("Sea Chest Wardrobe", func() -> void: _show_tab("wardrobe"), 22)
	_tab_wardrobe.custom_minimum_size = Vector2(300, 46)
	tabs.add_child(_tab_wardrobe)

	_sailors_page = UIKit.vbox(8)
	box.add_child(_sailors_page)
	var sub := UIKit.label("By order of the Harbour Master: no barge leaves port without at least one peg leg aboard.", 14, UIKit.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sailors_page.add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_sailors_page.add_child(grid)
	for i in Crew.count():
		grid.add_child(_make_card(i))

	_wardrobe_page = _make_wardrobe()
	box.add_child(_wardrobe_page)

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
	_show_tab(start_tab)
	_refresh()


func _show_tab(tab: String) -> void:
	if tab == "wardrobe" and not Crew.valid(Net.my_character()):
		_on_refused("Pick a sailor first, then raid the sea chest.")
		tab = "sailors"
	_sailors_page.visible = tab == "sailors"
	_wardrobe_page.visible = tab == "wardrobe"
	_tab_sailors.modulate = Color.WHITE if tab == "sailors" else Color(0.65, 0.65, 0.65)
	_tab_wardrobe.modulate = Color.WHITE if tab == "wardrobe" else Color(0.65, 0.65, 0.65)
	if tab == "wardrobe":
		_refresh_wardrobe()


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
	if _ward_model != null and is_instance_valid(_ward_model) and _wardrobe_page.visible:
		_ward_pivot.rotation.y = sin(t * 0.5) * 0.7
		_ward_model.animate(delta, 0.0, 0.0, -1.0, _ward_pivot.rotation.y, {})


func _make_card(idx: int) -> Control:
	var info := Crew.info(idx)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(CARD_W, 0)
	card.add_theme_stylebox_override("panel", UIArt.box_from(UIArt.parchment(320, 320), 26, Vector4(12, 10, 12, 10)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	card.add_child(h)

	# a little live portrait of the sailor
	var vp := _portrait_viewport(PREVIEW)
	card.add_child(vp)
	var pivot := Node3D.new()
	vp.add_child(pivot)
	var model := SailorModel.new()
	pivot.add_child(model)
	model.build(int(info["seed"]), info["color"], false, 1 if info["peg"] else 0)
	h.add_child(_portrait_rect(vp, PREVIEW))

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


## An own-world viewport with a key light and a camera framing a sailor.
func _portrait_viewport(shown: Vector2) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(shown * 2.0)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
	var cam := Camera3D.new()
	cam.fov = 30
	# a touch further back than the height needs, so tall hats fit
	cam.transform = Transform3D(Basis(), Vector3(0.0, 1.18, -4.4)).looking_at(Vector3(0.0, 1.04, 0.0), Vector3.UP)
	vp.add_child(cam)
	cam.current = true
	return vp


func _portrait_rect(vp: SubViewport, shown: Vector2) -> TextureRect:
	var tex := TextureRect.new()
	tex.texture = vp.get_texture()
	tex.custom_minimum_size = shown
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return tex


# --- Wardrobe -------------------------------------------------------------------------

func _make_wardrobe() -> Control:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", UIArt.box_from(UIArt.parchment(320, 320), 26, Vector4(12, 10, 12, 10)))
	page.add_child(left)
	var lbox := UIKit.vbox(4)
	left.add_child(lbox)
	_ward_title = UIKit.label("", 22, UIKit.INK)
	_ward_title.add_theme_font_override("font", UIKit.heading_font())
	_ward_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbox.add_child(_ward_title)
	var shown := Vector2(230, 330)
	_ward_vp = _portrait_viewport(shown)
	left.add_child(_ward_vp)
	_ward_pivot = Node3D.new()
	_ward_vp.add_child(_ward_pivot)
	lbox.add_child(_portrait_rect(_ward_vp, shown))

	var right := UIKit.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(right)
	var sub := UIKit.label("Nothing in here's for sale. The crew earns it, then anyone aboard can wear it.", 14, UIKit.MUTED)
	right.add_child(sub)
	for slot in [["hat", "Hats", 5], ["pet", "Shoulder companions", 4], ["face", "Face", 4]]:
		right.add_child(UIKit.label(str(slot[1]), 18, UIKit.ACCENT))
		var grid := GridContainer.new()
		grid.columns = int(slot[2])
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		right.add_child(grid)
		var items := Cosmetics.slot_items(str(slot[0]))
		var first := -1 if slot[0] == "hat" else 0
		for i in range(first, items.size()):
			grid.add_child(_make_item(str(slot[0]), i))
	return page


func _make_item(slot: String, idx: int) -> Control:
	var cell := UIKit.vbox(0)
	var label := "Their own hat" if idx == -1 else str(Cosmetics.slot_items(slot)[idx]["name"])
	var btn := UIKit.button(label, func() -> void: _wear(slot, idx), 14)
	btn.custom_minimum_size = Vector2(150 if slot == "hat" else 186, 36)
	btn.clip_text = true
	cell.add_child(btn)
	var note := UIKit.label("", 11, UIKit.MUTED)
	note.custom_minimum_size = Vector2(btn.custom_minimum_size.x, 0)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(note)
	_ward_items.append({"slot": slot, "idx": idx, "button": btn, "note": note})
	return cell


func _stats() -> Dictionary:
	if world != null and world.has_method("cosmetic_stats"):
		return world.cosmetic_stats()
	return {}


func _current_look() -> Dictionary:
	var l := Net.look_of(multiplayer.get_unique_id())
	return {"hat": int(l.get("hat", -1)), "pet": int(l.get("pet", 0)), "face": int(l.get("face", 0))}


func _wear(slot: String, idx: int) -> void:
	var look := _current_look()
	look[slot] = idx
	Net.set_look(look)
	Sfx.play_ui("click", -4.0)


func _refresh_wardrobe() -> void:
	var ch := Net.my_character()
	if not Crew.valid(ch):
		return
	var look := _current_look()
	var stats := _stats()
	var key := "%d|%s" % [ch, str(look)]
	if key != _ward_built:
		_ward_built = key
		if _ward_model != null:
			_ward_model.queue_free()
		var info := Crew.info(ch)
		_ward_model = SailorModel.new()
		_ward_pivot.add_child(_ward_model)
		_ward_model.build(int(info["seed"]), info["color"], false, 1 if info["peg"] else 0, look)
	_ward_title.text = Crew.display(ch)
	for it in _ward_items:
		var slot: String = it["slot"]
		var idx: int = it["idx"]
		var btn: Button = it["button"]
		var note: Label = it["note"]
		var open := Cosmetics.unlocked(slot, idx, stats)
		var worn := int(look[slot]) == idx
		btn.disabled = not open or worn
		if worn:
			note.text = "wearing it"
			note.add_theme_color_override("font_color", GOOD)
			btn.modulate = Color(1.1, 1.05, 0.85)
		elif open:
			note.text = "earned" if idx >= 0 and not str(Cosmetics.slot_items(slot)[idx]["stat"]).is_empty() else ""
			note.add_theme_color_override("font_color", UIKit.ACCENT)
			btn.modulate = Color.WHITE
		else:
			note.text = Cosmetics.how_to_earn(slot, idx, stats)
			note.add_theme_color_override("font_color", UIKit.MUTED)
			btn.modulate = Color(0.7, 0.7, 0.7)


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
	if _wardrobe_page.visible:
		_refresh_wardrobe()
	_start_btn.visible = multiplayer.is_server() and not Net.crew_ready
	_start_btn.disabled = not Net.start_problem().is_empty()
	if _refused_t <= 0.0:
		_refresh_status()


func _refresh_status() -> void:
	var problem := Net.start_problem()
	var color := UIKit.ACCENT
	var text := ""
	if Net.crew_ready:
		text = "The voyage is on. Swap sailors any time at the sea chest in the wheelhouse."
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
