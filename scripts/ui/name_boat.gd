extends Control
## Painting a name on the stern: shown to whoever buys a new boat.

signal named(new_name: String)

var kind := "boat"
var suggestion := ""
var _edit: LineEdit


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.theme()
	add_child(UIKit.backdrop(Color(0, 0, 0, 0.5)))
	var p := UIKit.panel(560)
	add_child(UIKit.centered(p))
	var box := UIKit.vbox(12)
	p.add_child(box)
	box.add_child(UIKit.title("Name your %s" % kind, 32))
	var hint := UIKit.label("The signwriter's waiting with a pot of paint. What goes on her stern?", 17)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(500, 0)
	box.add_child(hint)
	_edit = LineEdit.new()
	_edit.max_length = 32
	_edit.text = suggestion
	_edit.placeholder_text = "The Optimist"
	_edit.custom_minimum_size = Vector2(500, 44)
	_edit.add_theme_font_size_override("font_size", 22)
	_edit.text_submitted.connect(func(_t: String) -> void: _done())
	box.add_child(_edit)
	box.add_child(UIKit.button("Paint it on", _done, 22))
	_edit.grab_focus.call_deferred()
	_edit.select_all.call_deferred()


func _done() -> void:
	var n := _edit.text.strip_edges()
	named.emit(n if not n.is_empty() else suggestion)
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_done()
