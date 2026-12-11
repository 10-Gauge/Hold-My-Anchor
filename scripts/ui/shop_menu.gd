extends Control
## The shop board on deck. Anyone can buy; the money and upgrades belong to
## the whole crew.

signal buy_requested(track_id: String)
signal closed

var _money_label: Label
var _list: VBoxContainer
var _money := 0
var _levels: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.theme()
	add_child(UIKit.backdrop(Color(0, 0, 0, 0.5)))
	var p := UIKit.panel(760)
	add_child(UIKit.centered(p))
	var box := UIKit.vbox(10)
	p.add_child(box)
	box.add_child(UIKit.title("Harbour Supply Co.", 34))
	var sub := UIKit.label("\"If it floats, sinks or rusts, we've got a bit for it.\"", 14, UIKit.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	_money_label = UIKit.label("", 22, UIKit.ACCENT)
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_money_label)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = UIKit.vbox(8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var close_btn := UIKit.button("Back to work", close, 18)
	box.add_child(close_btn)
	_rebuild()


func refresh(money: int, levels: Dictionary) -> void:
	_money = money
	_levels = levels.duplicate()
	if is_inside_tree():
		_rebuild()


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()


func _rebuild() -> void:
	_money_label.text = "Crew funds: %s" % UIKit.cash(_money)
	for c in _list.get_children():
		c.queue_free()
	for t in Upgrades.TRACKS:
		_list.add_child(_row(t))


func _row(t: Dictionary) -> Control:
	var id: String = t["id"]
	var level := int(_levels.get(id, 0))
	var maxed := level >= Upgrades.max_level(id)
	var cost := Upgrades.next_cost(id, level)

	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.04)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	row.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	row.add_child(h)

	var info := UIKit.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	info.add_child(UIKit.label("%s   (tier %d of %d)" % [t["name"], level, Upgrades.max_level(id)], 18))
	info.add_child(UIKit.label(str(t["desc"]), 13, UIKit.MUTED))
	var now := "Now: %s (%s)" % [Upgrades.tier_name(id, level), Upgrades.format_value(id, Upgrades.value(id, level))]
	if not maxed:
		now += "    next: %s (%s)" % [Upgrades.tier_name(id, level + 1), Upgrades.format_value(id, Upgrades.value(id, level + 1))]
	info.add_child(UIKit.label(now, 14, UIKit.TEXT))

	var locked := Upgrades.locked_reason(id, _levels)
	if not locked.is_empty() and not maxed:
		info.add_child(UIKit.label(locked, 14, UIKit.ACCENT))
	var btn := UIKit.button("Maxed out" if maxed else "Buy  %s" % UIKit.cash(cost), func() -> void: buy_requested.emit(id), 17)
	btn.custom_minimum_size = Vector2(140, 48)
	btn.disabled = maxed or _money < cost or not locked.is_empty()
	h.add_child(btn)
	return row
