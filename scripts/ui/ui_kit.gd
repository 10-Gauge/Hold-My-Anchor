class_name UIKit
## Shared look and small builders for the menus, so the title screen, pause
## menu and settings all feel like the same game.

const BG := Color(0.07, 0.1, 0.13, 0.96)
const PANEL := Color(0.13, 0.17, 0.2, 0.97)
const ACCENT := Color(0.95, 0.75, 0.2)
const TEXT := Color(0.95, 0.92, 0.85)
const MUTED := Color(0.95, 0.92, 0.85, 0.6)
const INK := Color(0.2, 0.1, 0.04)       # dark outline / text on paper
const WOOD_LIGHT := Color(0.6, 0.4, 0.22)
const WOOD_DARK := Color(0.3, 0.19, 0.11)

static var _theme: Theme
static var _body_font: Font
static var _heading_font: Font


## Money the way people write it: $1,250,000 (and -$300 when it's owed).
static func cash(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-$" if amount < 0 else "$") + digits + out


static func panel(min_width: float = 460.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(min_width, 0)
	p.add_theme_stylebox_override("panel", board_style())
	return p


## Dark stained board with a bevelled frame and brass nails.
static func board_style() -> StyleBoxTexture:
	return UIArt.box_from(UIArt.wood(384, 384, WOOD_DARK, 11, 48), 22, Vector4(30, 26, 30, 26))


## Old paper, for reports and notes. Use INK-coloured text on it.
static func paper_style() -> StyleBoxTexture:
	return UIArt.box_from(UIArt.parchment(320, 320), 26, Vector4(30, 24, 30, 24))


static func vbox(separation: int = 10) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", separation)
	return b


static func title(text: String, size: int = 40) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", heading_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ACCENT)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", maxi(6, size / 5))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", maxi(3, size / 12))
	l.add_theme_constant_override("shadow_outline_size", maxi(6, size / 5))
	return l


static func label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, on_press: Callable, size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(on_press)
	juice(b)
	return b


## Hover wiggle, press squash and sounds for any button.
static func juice(b: BaseButton) -> void:
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(func() -> void:
		if b.disabled:
			return
		Sfx.play_ui("hover", -10.0)
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(b, "rotation", randf_range(-0.025, 0.025), 0.08)
		tw.tween_property(b, "rotation", 0.0, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))
	b.mouse_exited.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.12)
		tw.parallel().tween_property(b, "rotation", 0.0, 0.12))
	b.button_down.connect(func() -> void:
		Sfx.play_ui("click", -6.0)
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.96, 0.94), 0.05)
		tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


static func centered(child: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(child)
	return c


static func backdrop(color: Color = BG) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r


## A "Label ........ control" row for settings screens.
static func row(text: String, control: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var l := label(text, 16)
	l.custom_minimum_size = Vector2(200, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	return h


static func body_font() -> Font:
	if _body_font == null:
		var base: Font = load("res://fonts/Nunito.ttf") if ResourceLoader.exists("res://fonts/Nunito.ttf") else null
		if base != null:
			var v := FontVariation.new()
			v.base_font = base
			v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 750}
			_body_font = v
		else:
			var f := SystemFont.new()
			f.font_names = PackedStringArray(["Trebuchet MS", "Segoe UI", "Verdana", "DejaVu Sans"])
			f.font_weight = 600
			_body_font = f
	return _body_font


static func heading_font() -> Font:
	if _heading_font == null:
		if ResourceLoader.exists("res://fonts/LilitaOne-Regular.ttf"):
			_heading_font = load("res://fonts/LilitaOne-Regular.ttf")
		else:
			var f := SystemFont.new()
			f.font_names = PackedStringArray(["Cooper Black", "Arial Rounded MT Bold", "Arial Black", "DejaVu Sans"])
			f.font_weight = 900
			_heading_font = f
	return _heading_font


static func _box(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


## The shared theme. Set it on each top-level Control: themes don't pass
## through CanvasLayers.
static func theme() -> Theme:
	if _theme == null:
		_theme = make_theme()
	return _theme


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 18

	var plank := func(base: Color, seed_value: int) -> StyleBoxTexture:
		return UIArt.box_from(UIArt.wood(320, 64, base, seed_value, 64, true, 3), 14, Vector4(22, 8, 22, 10))
	var normal: StyleBoxTexture = plank.call(WOOD_LIGHT, 3)
	var hover: StyleBoxTexture = plank.call(WOOD_LIGHT.lightened(0.18), 3)
	var pressed: StyleBoxTexture = plank.call(WOOD_LIGHT.darkened(0.25), 3)
	var disabled: StyleBoxTexture = plank.call(Color(0.38, 0.33, 0.29), 3)
	disabled.modulate_color = Color(1, 1, 1, 0.55)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = ACCENT
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(4)
	focus.set_expand_margin_all(3)

	for cls in ["Button", "OptionButton", "CheckButton", "MenuButton"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, hover)
		t.set_stylebox("disabled", cls, disabled)
		t.set_stylebox("focus", cls, focus)
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, Color(1.0, 0.88, 0.45))
		t.set_color("font_pressed_color", cls, Color(1.0, 0.95, 0.8))
		t.set_color("font_hover_pressed_color", cls, Color(1.0, 0.88, 0.45))
		t.set_color("font_focus_color", cls, TEXT)
		t.set_color("font_disabled_color", cls, Color(1, 1, 1, 0.45))
		t.set_color("font_outline_color", cls, INK)
		t.set_constant("outline_size", cls, 6)
		t.set_font("font", cls, heading_font())
	t.set_font_size("font_size", "Button", 22)
	t.set_font_size("font_size", "OptionButton", 18)
	t.set_font_size("font_size", "CheckButton", 18)
	t.set_icon("checked", "CheckButton", UIArt.toggle(true))
	t.set_icon("unchecked", "CheckButton", UIArt.toggle(false))
	# check buttons sit on the board without a plank behind them
	var clear := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(st, "CheckButton", clear)

	var slot := StyleBoxFlat.new()
	slot.bg_color = Color(0.1, 0.065, 0.04, 0.95)
	slot.border_color = Color(0.0, 0.0, 0.0, 0.6)
	slot.border_width_top = 3
	slot.border_width_left = 2
	slot.set_corner_radius_all(5)
	slot.content_margin_left = 12
	slot.content_margin_right = 12
	slot.content_margin_top = 8
	slot.content_margin_bottom = 8
	var slot_focus := slot.duplicate()
	slot_focus.border_color = ACCENT
	slot_focus.set_border_width_all(2)
	t.set_stylebox("normal", "LineEdit", slot)
	t.set_stylebox("focus", "LineEdit", slot_focus)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("selection_color", "LineEdit", Color(0.95, 0.75, 0.2, 0.35))

	t.set_stylebox("panel", "PanelContainer", board_style())
	t.set_stylebox("panel", "PopupMenu", board_style())
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", ACCENT)
	var popup_hover := StyleBoxFlat.new()
	popup_hover.bg_color = Color(1, 0.85, 0.4, 0.15)
	popup_hover.set_corner_radius_all(4)
	t.set_stylebox("hover", "PopupMenu", popup_hover)

	# tabs: wooden tabs on a dark board
	t.set_stylebox("panel", "TabContainer", UIArt.box_from(UIArt.wood(256, 256, WOOD_DARK.darkened(0.15), 21, 40, false), 10, Vector4(20, 18, 20, 18)))
	t.set_stylebox("tab_selected", "TabContainer", plank.call(Color(0.78, 0.55, 0.22), 5))
	t.set_stylebox("tab_unselected", "TabContainer", plank.call(WOOD_LIGHT.darkened(0.2), 6))
	t.set_stylebox("tab_hovered", "TabContainer", plank.call(WOOD_LIGHT.lightened(0.1), 6))
	t.set_font("font", "TabContainer", heading_font())
	t.set_font_size("font_size", "TabContainer", 20)
	t.set_color("font_selected_color", "TabContainer", Color(1, 0.96, 0.85))
	t.set_color("font_unselected_color", "TabContainer", Color(0.95, 0.88, 0.75, 0.8))
	t.set_color("font_hovered_color", "TabContainer", Color(1.0, 0.88, 0.45))
	t.set_color("font_outline_color", "TabContainer", INK)
	t.set_constant("outline_size", "TabContainer", 5)

	# sliders: a rope groove with a brass knob
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(0.1, 0.065, 0.04)
	groove.set_corner_radius_all(5)
	groove.content_margin_top = 4
	groove.content_margin_bottom = 4
	var filled := StyleBoxFlat.new()
	filled.bg_color = Color(0.85, 0.62, 0.2)
	filled.set_corner_radius_all(5)
	filled.content_margin_top = 4
	filled.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", UIArt.brass_knob(11))
	t.set_icon("grabber_highlight", "HSlider", UIArt.brass_knob(12))

	var scroll := StyleBoxFlat.new()
	scroll.bg_color = Color(0, 0, 0, 0.25)
	scroll.set_corner_radius_all(4)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.85, 0.62, 0.2, 0.85)
	grab.set_corner_radius_all(4)
	# flat boxes have no size of their own: without margins the bar came out
	# zero wide and long lists gave no sign they scroll
	scroll.content_margin_left = 4.0
	scroll.content_margin_right = 4.0
	grab.content_margin_left = 4.0
	grab.content_margin_right = 4.0
	grab.content_margin_top = 10.0
	grab.content_margin_bottom = 10.0
	t.set_stylebox("scroll", "VScrollBar", scroll)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0.1, 0.05, 0.02, 0.9))
	return t
