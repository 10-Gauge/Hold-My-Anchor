extends CanvasLayer
## In-game HUD: money, tide clock, bag, control hints, crane readout, hand
## signals, toasts and the end-of-tide report.

var _money: Label
var _hauls: Label
var _crew: Label
var _tide_panel: PanelContainer
var _tide_title: Label
var _tide_time: Label
var _tide_bar: ProgressBar
var _bag_panel: PanelContainer
var _bag_label: Label
var _hint: Label
var _hint_panel: PanelContainer
var _crane_panel: PanelContainer
var _crane_label: Label
var _signal: Label
var _toasts: VBoxContainer
var _report: PanelContainer
var _report_label: Label
var _signal_t := 0.0
var _report_t := 0.0
var _t := 0.0


func _ready() -> void:
	layer = 1

	# money and crew, top left
	var tl := UIKit.vbox(0)
	tl.position = Vector2(20, 14)
	add_child(tl)
	_money = _label(34, UIKit.ACCENT, true)
	tl.add_child(_money)
	_hauls = _label(16, UIKit.TEXT)
	tl.add_child(_hauls)
	_crew = _label(14, UIKit.MUTED)
	tl.add_child(_crew)

	# tide clock, top centre
	_tide_panel = _pill()
	_tide_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_tide_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tide_panel.position.y = 12
	_tide_panel.custom_minimum_size = Vector2(340, 0)
	add_child(_tide_panel)
	var tbox := UIKit.vbox(2)
	_tide_panel.add_child(tbox)
	_tide_title = _label(15, UIKit.TEXT)
	_tide_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tbox.add_child(_tide_title)
	_tide_time = _label(30, UIKit.ACCENT, true)
	_tide_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tbox.add_child(_tide_time)
	_tide_bar = ProgressBar.new()
	_tide_bar.show_percentage = false
	_tide_bar.custom_minimum_size = Vector2(0, 8)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0, 0, 0, 0.4)
	bar_bg.set_corner_radius_all(4)
	var bar_fg := StyleBoxFlat.new()
	bar_fg.bg_color = Color(0.35, 0.7, 0.8)
	bar_fg.set_corner_radius_all(4)
	_tide_bar.add_theme_stylebox_override("background", bar_bg)
	_tide_bar.add_theme_stylebox_override("fill", bar_fg)
	tbox.add_child(_tide_bar)

	# toasts, top right
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toasts.position += Vector2(-20, 14)
	_toasts.custom_minimum_size = Vector2(420, 0)
	_toasts.add_theme_constant_override("separation", 6)
	add_child(_toasts)

	# crosshair
	var cross := _label(22, Color(1, 1, 1, 0.8))
	cross.text = "·"
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cross.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cross.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(cross)

	# hand signals, upper middle
	_signal = _label(40, UIKit.ACCENT, true)
	_signal.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_signal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_signal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_signal.position.y = 130
	_signal.visible = false
	add_child(_signal)

	# context hint, bottom middle
	_hint_panel = _pill()
	_hint_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_panel.position.y -= 36
	add_child(_hint_panel)
	_hint = _label(18, UIKit.TEXT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_panel.add_child(_hint)

	# crane readout, bottom left
	_crane_panel = _pill()
	_crane_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_crane_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_crane_panel.position += Vector2(20, -20)
	add_child(_crane_panel)
	_crane_label = _label(16, UIKit.TEXT)
	_crane_panel.add_child(_crane_label)

	# bag, bottom right
	_bag_panel = _pill()
	_bag_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_bag_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bag_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bag_panel.position += Vector2(-20, -20)
	add_child(_bag_panel)
	_bag_label = _label(18, UIKit.TEXT)
	_bag_panel.add_child(_bag_label)

	# end-of-tide report
	_report = UIKit.panel(420)
	_report.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_report.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_report.grow_vertical = Control.GROW_DIRECTION_BOTH
	_report.visible = false
	add_child(_report)
	_report_label = _label(18, UIKit.TEXT)
	_report_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_report.add_child(_report_label)

	set_crane("", false)
	set_hint("")


func _process(delta: float) -> void:
	_t += delta
	if _signal_t > 0.0:
		_signal_t -= delta
		_signal.visible = _signal_t > 0.0
	if _report_t > 0.0:
		_report_t -= delta
		_report.visible = _report_t > 0.0
		_report.modulate.a = clampf(_report_t, 0.0, 1.0)


func _label(size: int, color: Color, heading: bool = false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6 if size < 30 else 9)
	if heading:
		l.add_theme_font_override("font", UIKit.heading_font())
	return l


func _pill() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.08, 0.62)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# --- Updates from the world -----------------------------------------------------------

func set_info(money: int, hauls: int, tide_number: int, crew: PackedStringArray) -> void:
	_money.text = "$%d" % money
	_hauls.text = "Hauls: %d   ·   Tide %d" % [hauls, tide_number]
	_crew.text = "Crew: " + ", ".join(crew)


func set_tide(state: String, time_left: float, total: float) -> void:
	match state:
		"high":
			_tide_title.text = "HIGH TIDE  ·  plan your haul"
			_tide_time.text = "Ring the tide bell to go"
			_tide_time.add_theme_font_size_override("font_size", 20)
			_tide_bar.value = 100
			_tide_time.modulate = Color.WHITE
		"draining":
			_tide_title.text = "The sea's going out..."
			_tide_time.text = "Low tide incoming"
			_tide_time.add_theme_font_size_override("font_size", 20)
			_tide_bar.value = 100.0 * clampf(time_left / maxf(total, 0.01), 0.0, 1.0)
			_tide_time.modulate = Color.WHITE
		"low":
			_tide_title.text = "LOW TIDE  ·  haul everything!"
			var secs := int(ceilf(time_left))
			_tide_time.text = "%d:%02d" % [secs / 60, secs % 60]
			_tide_time.add_theme_font_size_override("font_size", 30)
			_tide_bar.value = 100.0 * clampf(time_left / maxf(total, 0.01), 0.0, 1.0)
			if time_left < 60.0:
				var pulse := 0.5 + 0.5 * sin(_t * 8.0)
				_tide_time.modulate = Color(1, 0.4 + pulse * 0.6, 0.35 + pulse * 0.6)
			else:
				_tide_time.modulate = Color.WHITE
		"flooding":
			_tide_title.text = "Here comes the sea!"
			_tide_time.text = "Get aboard!"
			_tide_time.add_theme_font_size_override("font_size", 22)
			_tide_bar.value = 0
			_tide_time.modulate = Color(1, 0.6, 0.5)


func set_bag(count: int, capacity: int, worth: int) -> void:
	_bag_label.text = "Bag %d / %d   ·   $%d" % [count, capacity, worth]
	_bag_label.add_theme_color_override("font_color", Color(1, 0.6, 0.45) if count >= capacity else UIKit.TEXT)


func set_hint(text: String) -> void:
	_hint.text = text
	_hint_panel.visible = not text.is_empty()


func set_crane(text: String, stalled: bool) -> void:
	_crane_label.text = text
	_crane_panel.visible = not text.is_empty()
	_crane_label.add_theme_color_override("font_color", Color(1, 0.55, 0.45) if stalled else UIKit.TEXT)


func show_signal(who: String, text: String) -> void:
	_signal.text = "%s: %s" % [who, text]
	_signal.visible = true
	_signal_t = 2.5


func show_report(text: String) -> void:
	_report_label.text = text
	_report.visible = true
	_report.modulate.a = 1.0
	_report_t = 9.0


func toast(text: String) -> void:
	var p := _pill()
	var label := _label(17, UIKit.TEXT)
	label.text = Settings.filter_salty(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(380, 0)
	p.add_child(label)
	_toasts.add_child(p)
	var tween := p.create_tween()
	tween.tween_interval(4.0)
	tween.tween_property(p, "modulate:a", 0.0, 0.8)
	tween.tween_callback(p.queue_free)
	while _toasts.get_child_count() > 6:
		_toasts.get_child(0).free()
