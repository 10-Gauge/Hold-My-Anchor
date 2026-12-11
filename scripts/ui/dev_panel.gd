extends Control
## Playtest dev panel [F8], host only: set the boat, buy everything, jump
## straight to any spot, flip the tide. Only opens with dev mode on in Settings.

signal closed

var world: Node


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.theme()
	add_child(UIKit.backdrop(Color(0, 0, 0, 0.45)))
	var p := UIKit.panel(720)
	add_child(UIKit.centered(p))
	var box := UIKit.vbox(8)
	p.add_child(box)
	box.add_child(UIKit.title("Dev mode", 32))
	var note := UIKit.label("The shop's free, fuel never runs out and every spot is open while dev mode is on.", 15)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(680, 0)
	box.add_child(note)

	box.add_child(UIKit.label("Boat", 18, UIKit.ACCENT))
	var boats := HBoxContainer.new()
	box.add_child(boats)
	for v in 4:
		boats.add_child(UIKit.button(["No boat", "Dinghy", "Fishing boat", "Barge"][v], world.dev_set_boat.bind(v), 16))

	box.add_child(UIKit.label("Barge size", 18, UIKit.ACCENT))
	var sizes := HBoxContainer.new()
	box.add_child(sizes)
	for lvl in 3:
		sizes.add_child(UIKit.button(["Starter", "Bow extension", "Heavy-lift deck"][lvl], world.dev_set_track.bind("barge", lvl), 16))

	box.add_child(UIKit.label("Go to", 18, UIKit.ACCENT))
	var spots := GridContainer.new()
	spots.columns = 4
	box.add_child(spots)
	for i in Sites.count():
		spots.add_child(UIKit.button(Sites.site_name(i), world.dev_go_to.bind(i), 15))

	box.add_child(UIKit.label("Everything else", 18, UIKit.ACCENT))
	var misc := GridContainer.new()
	misc.columns = 3
	box.add_child(misc)
	misc.add_child(UIKit.button("Max every upgrade", world.dev_max_upgrades, 15))
	misc.add_child(UIKit.button("Reset upgrades", world.dev_reset_upgrades, 15))
	misc.add_child(UIKit.button("+ $100,000", world.dev_add_money.bind(100000), 15))
	misc.add_child(UIKit.button("Low tide now", world.dev_tide.bind("low"), 15))
	misc.add_child(UIKit.button("High tide now", world.dev_tide.bind("high"), 15))
	misc.add_child(UIKit.button("Fill the tank", world.dev_refuel, 15))
	box.add_child(UIKit.button("Close  [F8]", close, 18))


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("dev_panel"):
		get_viewport().set_input_as_handled()
		close()
