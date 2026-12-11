extends Control
## The Saltmere Ledger: every page the crew has pulled out of the mud, in
## order, with the ones still missing shown as blanks. Opened with [L].

signal closed

var pages: Array = []  # page numbers found
var _list: VBoxContainer
var _title: Label
var _entry: Label
var _picked := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.theme()
	add_child(UIKit.backdrop(Color(0, 0, 0, 0.5)))
	var p := UIKit.panel(860)
	add_child(UIKit.centered(p))
	var box := UIKit.vbox(10)
	p.add_child(box)
	box.add_child(UIKit.title("The Saltmere Ledger", 34))
	var count := UIKit.label("%d of %d pages found" % [pages.size(), Story.PAGE_COUNT], 16, UIKit.ACCENT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(count)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	_list = UIKit.vbox(4)
	_list.custom_minimum_size = Vector2(250, 0)
	row.add_child(_list)
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", UIKit.paper_style())
	paper.custom_minimum_size = Vector2(540, 380)
	row.add_child(paper)
	var col := UIKit.vbox(12)
	paper.add_child(col)
	_title = UIKit.label("", 24, Color(0.25, 0.15, 0.08))
	_title.add_theme_font_override("font", UIKit.heading_font())
	col.add_child(_title)
	_entry = UIKit.label("", 19, Color(0.22, 0.16, 0.1))
	_entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_entry.custom_minimum_size = Vector2(500, 0)
	col.add_child(_entry)

	for n in range(1, Story.PAGE_COUNT + 1):
		var found := pages.has(n)
		var b := UIKit.button(Story.title(n) if found else "Page %d: ???" % n, _show.bind(n), 15)
		b.disabled = not found
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_list.add_child(b)
	box.add_child(UIKit.button("Close the ledger  [L]", close, 18))
	var newest := 0
	for n in pages:
		newest = maxi(newest, int(n))
	_show(newest)


func _show(n: int) -> void:
	_picked = n
	if n <= 0:
		_title.text = "Nothing yet"
		_entry.text = "Agnes Pike's ledger went down with Saltmere. Its pages turn up in the mud near big salvage, and inside things you land. Keep digging."
		return
	_title.text = Story.title(n)
	_entry.text = Story.entry(n)


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ledger"):
		get_viewport().set_input_as_handled()
		close()
