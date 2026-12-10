extends Control
## In-game menu on Esc. The world keeps running underneath (it's online, the
## tide waits for no one), but your sailor stops taking input.

signal resume_requested
signal save_requested
signal leave_requested
signal quit_requested
signal invite_requested

const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")

var _menu: Control
var _save_btn: Button
var _info: Label
var _invite_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.theme()
	add_child(UIKit.backdrop(Color(0, 0, 0, 0.45)))

	var p := UIKit.panel(380)
	_menu = UIKit.centered(p)
	add_child(_menu)
	var box := UIKit.vbox(10)
	p.add_child(box)
	box.add_child(UIKit.title("Paused-ish", 32))
	_info = UIKit.label("", 14, UIKit.MUTED)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_info)

	var resume := UIKit.button("Resume", func() -> void: resume_requested.emit())
	box.add_child(resume)
	_save_btn = UIKit.button("Save Game", func() -> void: save_requested.emit())
	box.add_child(_save_btn)
	_invite_btn = UIKit.button("Invite Friends", func() -> void: invite_requested.emit())
	box.add_child(_invite_btn)
	box.add_child(UIKit.button("Settings", _open_settings))
	box.add_child(UIKit.button("Leave to Title", func() -> void: leave_requested.emit()))
	box.add_child(UIKit.button("Quit to Desktop", func() -> void: quit_requested.emit()))
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _on_visibility_changed() -> void:
	if not visible or _info == null:
		return
	var hosting := multiplayer.is_server()
	_save_btn.visible = hosting and not Saves.current_id.is_empty()
	_invite_btn.visible = SteamLink.in_lobby()
	if not hosting:
		_info.text = "The host saves the crew's progress."
	elif Saves.current_id.is_empty():
		_info.text = "This session isn't being saved."
	else:
		_info.text = "The game autosaves every couple of minutes and after every haul."
	_menu.visible = true
	if _save_btn.visible:
		_save_btn.grab_focus.call_deferred()


func _open_settings() -> void:
	_menu.visible = false
	var s: Control = SettingsMenu.new()
	s.closed.connect(func() -> void: _menu.visible = true)
	add_child(s)


func _unhandled_input(event: InputEvent) -> void:
	if visible and _menu.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()
