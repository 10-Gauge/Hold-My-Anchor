class_name UIKit
## Shared look and small builders for the menus, so the title screen, pause
## menu and settings all feel like the same game.

const BG := Color(0.07, 0.1, 0.13, 0.96)
const PANEL := Color(0.13, 0.17, 0.2, 0.97)
const ACCENT := Color(0.95, 0.75, 0.2)
const TEXT := Color(0.95, 0.92, 0.85)
const MUTED := Color(0.95, 0.92, 0.85, 0.6)


static func panel(min_width: float = 460.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(min_width, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.border_color = ACCENT.darkened(0.4)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(24)
	p.add_theme_stylebox_override("panel", sb)
	return p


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
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 8)
	return l


static func label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, on_press: Callable, size: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(on_press)
	return b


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
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Trebuchet MS", "Segoe UI", "Verdana", "Ubuntu", "DejaVu Sans", "Noto Sans"])
	f.font_weight = 600
	return f


static func heading_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Cooper Black", "Arial Rounded MT Bold", "Segoe UI Black", "Arial Black", "Impact", "DejaVu Sans"])
	f.font_weight = 900
	return f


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


## The game's UI theme, set on the root window so every menu picks it up.
static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 17

	var btn_bg := Color(0.16, 0.22, 0.27, 0.92)
	var btn_hover := Color(0.24, 0.32, 0.38, 0.95)
	t.set_stylebox("normal", "Button", _box(btn_bg, Color(1, 1, 1, 0.06), 1))
	t.set_stylebox("hover", "Button", _box(btn_hover, ACCENT.darkened(0.2), 2))
	t.set_stylebox("pressed", "Button", _box(ACCENT.darkened(0.25), ACCENT, 2))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), ACCENT, 2))
	t.set_stylebox("disabled", "Button", _box(Color(0.12, 0.14, 0.16, 0.6)))
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", ACCENT.lightened(0.3))
	t.set_color("font_pressed_color", "Button", Color(0.1, 0.08, 0.05))
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))

	for cls in ["OptionButton", "CheckButton"]:
		t.set_stylebox("normal", cls, _box(btn_bg, Color(1, 1, 1, 0.06), 1))
		t.set_stylebox("hover", cls, _box(btn_hover, ACCENT.darkened(0.2), 1))
		t.set_stylebox("pressed", cls, _box(btn_hover, ACCENT, 1))
		t.set_stylebox("focus", cls, _box(Color(0, 0, 0, 0), ACCENT, 1))
		t.set_color("font_color", cls, TEXT)

	t.set_stylebox("normal", "LineEdit", _box(Color(0.06, 0.08, 0.1, 0.9), Color(1, 1, 1, 0.1), 1))
	t.set_stylebox("focus", "LineEdit", _box(Color(0, 0, 0, 0), ACCENT, 2))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", ACCENT)

	t.set_stylebox("panel", "PanelContainer", _box(PANEL, ACCENT.darkened(0.45), 2, 8))
	t.set_stylebox("panel", "TabContainer", _box(Color(0.1, 0.13, 0.16, 0.9), Color(0, 0, 0, 0), 0, 4))
	t.set_stylebox("tab_selected", "TabContainer", _box(ACCENT.darkened(0.3), Color(0, 0, 0, 0), 0, 4))
	t.set_stylebox("tab_unselected", "TabContainer", _box(Color(0.14, 0.18, 0.22), Color(0, 0, 0, 0), 0, 4))
	t.set_stylebox("tab_hovered", "TabContainer", _box(Color(0.22, 0.28, 0.33), Color(0, 0, 0, 0), 0, 4))
	t.set_color("font_selected_color", "TabContainer", Color(0.08, 0.06, 0.04))
	t.set_color("font_unselected_color", "TabContainer", TEXT)

	var grabber_area := _box(ACCENT.darkened(0.15), Color(0, 0, 0, 0), 0, 3)
	grabber_area.content_margin_top = 3
	grabber_area.content_margin_bottom = 3
	var slider_bg := _box(Color(0.06, 0.08, 0.1), Color(0, 0, 0, 0), 0, 3)
	slider_bg.content_margin_top = 3
	slider_bg.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", grabber_area)
	t.set_stylebox("grabber_area_highlight", "HSlider", grabber_area)

	t.set_color("font_color", "Label", TEXT)
	return t
