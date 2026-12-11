extends CanvasLayer
## In-game HUD: money, tide clock, bag, control hints, crane readout, hand
## signals, toasts and the end-of-tide report.

const FindsScript := preload("res://scripts/finds.gd")
const CraneGaugeScript := preload("res://scripts/ui/crane_gauge.gd")
const SalvageMeterScript := preload("res://scripts/ui/salvage_meter.gd")
const KeycapScript := preload("res://scripts/ui/keycap.gd")
const ControlsCardScript := preload("res://scripts/ui/controls_card.gd")

var _money: Label
var _hauls: Label
var _crew: Label
var _tide_panel: PanelContainer
var _tide_title: Label
var _tide_time: Label
var _tide_bar: ProgressBar
var _bag_panel: PanelContainer
var _bag_label: Label
var _hint_rows: VBoxContainer
var _last_hint := ""
var _key_re := RegEx.create_from_string("\\[([A-Za-z0-9 ]{1,12})\\]")
var _salvage: SalvageMeterScript
var _controls: ControlsCardScript
var _tip: PanelContainer
var _tip_title: Label
var _tip_body: Label
var _tip_price: Label
var _hint_panel: PanelContainer
var _crane_panel: PanelContainer
const CRANE_FONT := 23
var _crane_label: RichTextLabel
var _helm_panel: PanelContainer
var _helm_order: Label
var _helm_speed: Label
var _helm_body: RichTextLabel
var _helm_keys: RichTextLabel
const HELM_WIDTH := 350.0
var _gauge: CraneGaugeScript
var _danger: ColorRect
var _danger_k := 0.0
var _danger_want := 0.0
var _signal: Label
var _toasts: VBoxContainer
var _report: PanelContainer
var _report_label: Label
var _signal_t := 0.0
var _report_t := 0.0
var _t := 0.0
var _shown_money := 0.0
var _target_money := 0
var _tick_t := 0.0
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _health_bar: ProgressBar
var _health_fill: StyleBoxFlat
var _flash: ColorRect
var _splats: _Splats
var _ko: Control
var _ko_label: Label
var _feed: VBoxContainer
var _left: Label
var _left_was := Vector2i(-1, -1)
var _feed_rows := {}  # item name -> [row, count, time left]
var _full_bar: PanelContainer
var _full_was := false
var _cards: Array = []  # discovery cards waiting their turn
var _card_busy := false


func _ready() -> void:
	layer = 1

	# red creeping in round the edge of the screen when the crane's about to
	# let go; under everything else
	_danger = ColorRect.new()
	_danger.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge := ShaderMaterial.new()
	edge.shader = Shader.new()
	edge.shader.code = """shader_type canvas_item;
uniform float amount = 0.0;
uniform float beat = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// squarer than a circle, so it hugs the corners of a wide screen
	float d = pow(pow(abs(p.x), 3.0) + pow(abs(p.y), 3.0), 1.0 / 3.0);
	float rim = smoothstep(0.8, 1.12, d);
	COLOR = vec4(0.75, 0.06, 0.02, rim * amount * (0.24 + 0.14 * beat));
}"""
	_danger.material = edge
	_danger.visible = false
	add_child(_danger)

	# money and crew, top left, on a pane of glass
	var tl_panel := _pill()
	tl_panel.position = Vector2(16, 12)
	add_child(tl_panel)
	var tl := UIKit.vbox(1)
	tl_panel.add_child(tl)
	_money = _label(34, UIKit.ACCENT, true)
	tl.add_child(_money)
	_hauls = _label(16, UIKit.TEXT)
	tl.add_child(_hauls)
	_left = _label(16, Color(0.75, 0.9, 1.0))
	tl.add_child(_left)
	_crew = _label(14, UIKit.MUTED)
	tl.add_child(_crew)
	# health: a little red bar under the crew list
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	tl.add_child(hrow)
	var hl := _label(13, Color(1.0, 0.55, 0.5), true)
	hl.text = "HP"
	hrow.add_child(hl)
	_health_bar = ProgressBar.new()
	_health_bar.show_percentage = false
	_health_bar.custom_minimum_size = Vector2(150, 8)
	_health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hbg := StyleBoxFlat.new()
	hbg.bg_color = Color(1, 1, 1, 0.12)
	hbg.set_corner_radius_all(4)
	_health_fill = StyleBoxFlat.new()
	_health_fill.bg_color = Color(0.85, 0.22, 0.18)
	_health_fill.set_corner_radius_all(4)
	_health_bar.add_theme_stylebox_override("background", hbg)
	_health_bar.add_theme_stylebox_override("fill", _health_fill)
	_health_bar.max_value = 100
	_health_bar.value = 100
	hrow.add_child(_health_bar)

	# red flash when something hurts you, and gull mess on the "lens"
	_flash = ColorRect.new()
	_flash.color = Color(0.85, 0.05, 0.02, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_splats = _Splats.new()
	_splats.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_splats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_splats)

	# knocked out
	_ko = ColorRect.new()
	(_ko as ColorRect).color = Color(0.05, 0.02, 0.08, 0.55)
	_ko.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ko.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ko.visible = false
	add_child(_ko)
	_ko_label = UIKit.title("SEEING STARS...", 72)
	_ko_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_ko_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ko_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_ko_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ko.add_child(_ko_label)
	var ko_sub := _label(22, UIKit.TEXT)
	ko_sub.text = "Back on deck in a sec. You don't lose a thing."
	ko_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ko_sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ko_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ko_sub.position.y += 60
	_ko.add_child(ko_sub)

	# tide clock, top centre
	_tide_panel = _pill()
	_tide_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_tide_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tide_panel.position.y = 12
	_tide_panel.custom_minimum_size = Vector2(240, 0)
	add_child(_tide_panel)
	var tbox := UIKit.vbox(2)
	_tide_panel.add_child(tbox)
	_tide_title = _label(13, UIKit.MUTED, true)
	_tide_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tbox.add_child(_tide_title)
	_tide_time = _label(30, UIKit.ACCENT, true)
	_tide_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tbox.add_child(_tide_time)
	_tide_bar = ProgressBar.new()
	_tide_bar.show_percentage = false
	_tide_bar.custom_minimum_size = Vector2(0, 5)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(1, 1, 1, 0.12)
	bar_bg.set_corner_radius_all(3)
	var bar_fg := StyleBoxFlat.new()
	bar_fg.bg_color = Color(0.35, 0.7, 0.8)
	bar_fg.set_corner_radius_all(3)
	_tide_bar.add_theme_stylebox_override("background", bar_bg)
	_tide_bar.add_theme_stylebox_override("fill", bar_fg)
	tbox.add_child(_tide_bar)

	# toasts, top right
	# what you just picked up, stacked by the crosshair
	_feed = VBoxContainer.new()
	_feed.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_feed.position += Vector2(46, 18)
	_feed.add_theme_constant_override("separation", 0)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	# hazard tape across the bottom when the bag can't take any more
	_full_bar = PanelContainer.new()
	var tape := StyleBoxTexture.new()
	tape.texture = _hazard_texture()
	tape.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	tape.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	tape.content_margin_left = 34
	tape.content_margin_right = 34
	tape.content_margin_top = 6
	tape.content_margin_bottom = 6
	_full_bar.add_theme_stylebox_override("panel", tape)
	_full_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_full_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_full_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_full_bar.position.y -= 196
	_full_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full_bar.visible = false
	add_child(_full_bar)
	var full_l := _label(24, Color(1, 0.95, 0.85), true)
	full_l.text = "BAG FULL  ·  tip it in the FINDS crate"
	full_l.add_theme_constant_override("outline_size", 10)
	_full_bar.add_child(full_l)

	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toasts.position += Vector2(-20, 14)
	_toasts.custom_minimum_size = Vector2(368, 0)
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

	# what you can do with what you're looking at: a row per action, key
	# first, just below and right of the crosshair
	_hint_panel = PanelContainer.new()
	_hint_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hint_panel.offset_left = 30.0
	_hint_panel.offset_top = 26.0
	_hint_panel.offset_right = 30.0
	_hint_panel.offset_bottom = 26.0
	add_child(_hint_panel)
	_hint_rows = VBoxContainer.new()
	_hint_rows.add_theme_constant_override("separation", 6)
	_hint_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_child(_hint_rows)
	# the controls of whatever you're driving, laid out like the keyboard
	_controls = ControlsCardScript.new()
	_controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_controls.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_controls.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_controls.visible = false
	add_child(_controls)
	# the buried piece you're looking at, just above and right of the crosshair
	_salvage = SalvageMeterScript.new()
	_salvage.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_salvage.offset_left = 30.0
	_salvage.scale = Vector2.ONE * 1.3
	_salvage.offset_top = -SalvageMeterScript.H * 1.3 - 18.0
	add_child(_salvage)

	# crane and helm controls, front and centre above the prompt
	_crane_panel = _pill()
	_crane_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_crane_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_crane_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_crane_panel.position.y -= 104
	add_child(_crane_panel)
	_crane_label = _rich(CRANE_FONT)
	_crane_panel.add_child(_crane_label)

	# helm card, bottom left: order and speed on top, then where she's headed, then the keys
	_helm_panel = _pill()
	_helm_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_helm_panel.grow_horizontal = Control.GROW_DIRECTION_END
	_helm_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_helm_panel.offset_left = 20.0
	_helm_panel.offset_right = 20.0
	_helm_panel.offset_top = -20.0
	_helm_panel.offset_bottom = -20.0
	_helm_panel.visible = false
	add_child(_helm_panel)
	var helm_box := VBoxContainer.new()
	helm_box.add_theme_constant_override("separation", 3)
	helm_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_helm_panel.add_child(helm_box)
	var helm_top := HBoxContainer.new()
	helm_top.custom_minimum_size.x = HELM_WIDTH
	helm_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	helm_box.add_child(helm_top)
	_helm_order = _label(20, UIKit.ACCENT, true)
	_helm_order.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	helm_top.add_child(_helm_order)
	_helm_speed = _label(17, UIKit.TEXT, true)
	helm_top.add_child(_helm_speed)
	_helm_body = _rich(15)
	_helm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_helm_body.custom_minimum_size.x = HELM_WIDTH
	helm_box.add_child(_helm_body)
	_helm_keys = _rich(13)
	_helm_keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_helm_keys.custom_minimum_size.x = HELM_WIDTH
	_helm_keys.add_theme_color_override("default_color", UIKit.MUTED)
	helm_box.add_child(_helm_keys)

	# the crane's instruments, bottom right over the bag
	_gauge = CraneGaugeScript.new()
	_gauge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gauge.offset_right = -20.0
	_gauge.offset_bottom = -74.0
	add_child(_gauge)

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

	# big announcements
	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner.position.y -= 150
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	add_child(_banner)
	_banner_title = UIKit.title("", 84)
	_banner.add_child(_banner_title)
	_banner_sub = _label(24, UIKit.TEXT)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_sub)

	# the report: a pane of glass mid-screen
	_report.add_theme_stylebox_override("panel", glass_style(30.0, 22.0))
	_report_label.add_theme_color_override("font_color", UIKit.TEXT)
	_report_label.add_theme_constant_override("outline_size", 0)
	_report_label.add_theme_font_override("font", UIKit.heading_font())
	_report_label.add_theme_font_size_override("font_size", 22)

	# shop item card, right of centre, on a sheet of paper
	_tip = PanelContainer.new()
	_tip.add_theme_stylebox_override("panel", glass_style(22.0, 16.0))
	_tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_tip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tip.grow_vertical = Control.GROW_DIRECTION_BOTH
	_tip.position.x -= 60
	_tip.custom_minimum_size = Vector2(380, 0)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	add_child(_tip)
	var tip_box := UIKit.vbox(6)
	_tip.add_child(tip_box)
	_tip_title = _label(26, UIKit.TEXT, true)
	_tip_title.add_theme_constant_override("outline_size", 0)
	tip_box.add_child(_tip_title)
	_tip_body = _label(17, Color(0.95, 0.93, 0.88, 0.8))
	_tip_body.add_theme_constant_override("outline_size", 0)
	_tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_body.custom_minimum_size = Vector2(340, 0)
	tip_box.add_child(_tip_body)
	_tip_price = _label(24, UIKit.ACCENT, true)
	_tip_price.add_theme_constant_override("outline_size", 0)
	tip_box.add_child(_tip_price)

	set_crane("", false)
	set_hint("")
	for c in get_children():
		if c is Control:
			(c as Control).theme = UIKit.theme()


func _process(delta: float) -> void:
	_t += delta
	# money rolls up like a till, and the counter bumps when it does
	if absf(_shown_money - _target_money) > 0.5:
		var before := int(_shown_money)
		_shown_money = move_toward(_shown_money, _target_money, maxf(absf(_target_money - _shown_money) * 6.0, 40.0) * delta)
		_money.text = UIKit.cash(int(_shown_money))
		if int(_shown_money) != before and _target_money > before:
			_money.pivot_offset = Vector2(0, _money.size.y * 0.5)
			_money.scale = Vector2(1.12, 1.12)
			_money.modulate = Color(1.6, 1.4, 0.8)
			_tick_t -= delta
			if _tick_t <= 0.0:
				_tick_t = 0.06
				Sfx.play("coin", null, -18.0, 0.0, "SFX", 1.6 + randf() * 0.2)
	_money.scale = _money.scale.lerp(Vector2.ONE, 1.0 - exp(-10.0 * delta))
	_left.scale = _left.scale.lerp(Vector2.ONE, 1.0 - exp(-8.0 * delta))
	_left.modulate = _left.modulate.lerp(Color.WHITE, 1.0 - exp(-4.0 * delta))
	_money.modulate = _money.modulate.lerp(Color.WHITE, 1.0 - exp(-4.0 * delta))
	_flash.color.a = move_toward(_flash.color.a, 0.0, delta * 1.2)
	_danger_k = move_toward(_danger_k, _danger_want, delta * (3.0 if _danger_want > _danger_k else 1.5))
	_danger.visible = _danger_k > 0.005
	if _danger.visible:
		var edge := _danger.material as ShaderMaterial
		edge.set_shader_parameter("amount", _danger_k)
		edge.set_shader_parameter("beat", 0.5 + 0.5 * sin(_t * 7.0))
	_update_feed(delta)
	if _full_bar.visible:
		_full_bar.modulate = Color(1, 1, 1).lerp(Color(1.25, 1.1, 1.0), 0.5 + 0.5 * sin(_t * 5.0))
	if _ko.visible:
		_ko_label.rotation = sin(_t * 2.0) * 0.05
		_ko_label.pivot_offset = _ko_label.size * 0.5
	if _signal_t > 0.0:
		_signal_t -= delta
		_signal.visible = _signal_t > 0.0
	if _report_t > 0.0:
		_report_t -= delta
		_report.visible = _report_t > 0.0
		_report.modulate.a = clampf(_report_t, 0.0, 1.0)


## Little gold coins that fly from the middle of the screen into the money
## counter on a big payday.
func _fly_coins(count: int) -> void:
	var target: Vector2 = _money.global_position + Vector2(18, _money.size.y * 0.5)
	var centre: Vector2 = get_viewport().get_visible_rect().size * Vector2(0.5, 0.55)
	for i in count:
		var c := Label.new()
		c.text = "●"
		c.add_theme_font_size_override("font_size", 26)
		c.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
		c.add_theme_color_override("font_outline_color", Color(0.45, 0.25, 0.02))
		c.add_theme_constant_override("outline_size", 6)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		var start: Vector2 = centre + Vector2(randf_range(-80, 80), randf_range(-50, 50))
		c.position = start
		var mid: Vector2 = start.lerp(target, 0.5) + Vector2(randf_range(-120, 120), -140)
		var tw := c.create_tween()
		tw.tween_interval(i * 0.05)
		tw.tween_method(func(t: float) -> void:
			c.position = start.lerp(mid, t).lerp(mid.lerp(target, t), t), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(c.queue_free)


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
	p.add_theme_stylebox_override("panel", glass_style())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## The look of every readout: dark smoked glass with soft corners and a
## faint rim, so the world shows through.
static func glass_style(margin_x: float = 16.0, margin_y: float = 8.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.09, 0.6)
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.1)
	sb.content_margin_left = margin_x
	sb.content_margin_right = margin_x
	sb.content_margin_top = margin_y
	sb.content_margin_bottom = margin_y
	return sb


## Big title that slams in mid-screen: "LOW TIDE!"
func banner(title: String, subtitle: String) -> void:
	_banner_title.text = title
	_banner_sub.text = subtitle
	_banner.visible = true
	_banner.modulate.a = 1.0
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2(2.2, 2.2)
	var tw := _banner.create_tween()
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.8)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func() -> void: _banner.visible = false)


# --- Updates from the world -----------------------------------------------------------

func set_info(money: int, hauls: int, tide_number: int, crew: PackedStringArray) -> void:
	if _target_money == 0 and _shown_money == 0.0:
		_shown_money = money  # don't roll up from zero when loading a save
		_money.text = UIKit.cash(money)
	if money - _target_money >= 200 and _target_money > 0:
		_fly_coins(clampi((money - _target_money) / 600, 4, 16))
	_target_money = money
	if money < _shown_money:
		_shown_money = money  # spending is instant
		_money.text = UIKit.cash(money)
	_hauls.text = "Hauls %d   ·   Tide %d" % [hauls, tide_number]
	_crew.text = "Crew: " + ", ".join(crew)


## What's still out on the flats here, counting down as the crew clears it.
func set_left(finds_left: int, big_left: int, low_tide: bool) -> void:
	_left.visible = low_tide
	var now := Vector2i(finds_left, big_left)
	if now == _left_was:
		return
	if _left_was.x >= 0 and (now.x < _left_was.x or now.y < _left_was.y):
		_left.pivot_offset = Vector2(0, _left.size.y * 0.5)
		_left.scale = Vector2(1.15, 1.15)
		_left.modulate = Color(1.5, 1.5, 1.5)
	_left_was = now
	_left.text = "Out here: %d finds   ·   %d big %s" % [finds_left, big_left, "lift" if big_left == 1 else "lifts"]


func set_tide(state: String, time_left: float, total: float) -> void:
	match state:
		"high":
			_tide_title.text = "HIGH TIDE"
			_tide_time.text = "Ring the bell"
			_tide_time.add_theme_font_size_override("font_size", 20)
			_tide_bar.value = 100
			_tide_time.modulate = Color.WHITE
		"draining":
			_tide_title.text = "EBBING"
			_tide_time.text = "Sea's going out"
			_tide_time.add_theme_font_size_override("font_size", 20)
			_tide_bar.value = 100.0 * clampf(time_left / maxf(total, 0.01), 0.0, 1.0)
			_tide_time.modulate = Color.WHITE
		"low":
			_tide_title.text = "LOW TIDE"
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
			_tide_title.text = "FLOODING"
			_tide_time.text = "Get aboard!"
			_tide_time.add_theme_font_size_override("font_size", 22)
			_tide_bar.value = 0
			_tide_time.modulate = Color(1, 0.6, 0.5)


func set_bag(count: int, capacity: int, worth: int) -> void:
	_bag_label.text = "Bag %d / %d   ·   %s" % [count, capacity, UIKit.cash(worth)]
	_bag_label.add_theme_color_override("font_color", Color(1, 0.45, 0.35) if count >= capacity else UIKit.TEXT)
	var full := count >= capacity and capacity > 0
	_full_bar.visible = full
	if full and not _full_was:
		_full_bar.pivot_offset = _full_bar.size * 0.5
		_full_bar.scale = Vector2(1.25, 1.25)
		_full_bar.create_tween().tween_property(_full_bar, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Sfx.play("clunk", null, -8.0)
	_full_was = full


## "+1 Rusty bolt  $1" beside the crosshair; the same thing again just
## bumps the count.
func picked_up(item: String, value: int, color: Color = Color(1, 0.95, 0.85)) -> void:
	var nice := _nice_name(item)
	if _feed_rows.has(nice):
		var e: Array = _feed_rows[nice]
		var row: Label = e[0]
		e[1] = int(e[1]) + 1
		e[2] = 2.2
		e[3] = int(e[3]) + value
		row.text = "+%d %s   %s" % [e[1], nice, UIKit.cash(e[3])]
		row.modulate.a = 1.0
		row.pivot_offset = Vector2(0, row.size.y * 0.5)
		row.scale = Vector2(1.2, 1.2)
		return
	var l := _label(22, color, true)
	l.text = "+1 %s   %s" % [nice, UIKit.cash(value)]
	l.add_theme_constant_override("outline_size", 8)
	_feed.add_child(l)
	_feed.move_child(l, 0)
	l.pivot_offset = Vector2(0, 14)
	l.scale = Vector2(1.3, 1.3)
	_feed_rows[nice] = [l, 1, 2.2, value]
	while _feed.get_child_count() > 5:
		var old := _feed.get_child(_feed.get_child_count() - 1)
		for k in _feed_rows.keys():
			if _feed_rows[k][0] == old:
				_feed_rows.erase(k)
		_feed.remove_child(old)
		old.queue_free()


## "a rusty bolt" -> "Rusty bolt"
static func _nice_name(item: String) -> String:
	var t := item
	for art in ["a ", "an ", "some ", "the "]:
		if t.begins_with(art):
			t = t.substr(art.length())
			break
	return t.substr(0, 1).to_upper() + t.substr(1)


func _update_feed(delta: float) -> void:
	for k in _feed_rows.keys():
		var e: Array = _feed_rows[k]
		var row: Label = e[0]
		e[2] = float(e[2]) - delta
		row.scale = row.scale.lerp(Vector2.ONE, 1.0 - exp(-12.0 * delta))
		row.modulate.a = clampf(float(e[2]) / 0.5, 0.0, 1.0)
		if float(e[2]) <= 0.0:
			row.queue_free()
			_feed_rows.erase(k)


static func _hazard_texture() -> ImageTexture:
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 64:
			var band := int(floor((x + y) / 16.0)) % 2 == 0
			var c := Color(0.95, 0.75, 0.1) if band else Color(0.08, 0.07, 0.06)
			if y < 3 or y > 28:
				c = Color(0.08, 0.07, 0.06)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## A card that drops in from the top the first time the crew turns up a new
## kind of curio: the thing itself spinning, its name, and how many to go.
func discovery(kind: String, item: String, have: int, total: int, bonus: int) -> void:
	_cards.append([kind, item, have, total, bonus])
	if not _card_busy:
		_next_card()


## Same drop-in card for a page of the Saltmere Ledger.
func ledger_card(n: int, have: int, total: int) -> void:
	_cards.append(["", Story.title(n), have, total, -1])
	if not _card_busy:
		_next_card()


func _next_card() -> void:
	if _cards.is_empty():
		_card_busy = false
		return
	_card_busy = true
	# a big find's banner has the middle of the screen: wait for it to clear
	while _banner.visible:
		await get_tree().create_timer(0.2).timeout
	var c: Array = _cards.pop_front()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIArt.box_from(UIArt.parchment(420, 160, 7), 14, Vector4(18, 12, 22, 12)))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.custom_minimum_size = Vector2(120, 120)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(view)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	view.add_child(sv)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.05, 0.5)
	cam.fov = 30.0
	sv.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.6, 0)
	sun.light_energy = 1.4
	sv.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.8, 0.72)
	env.environment.ambient_light_energy = 0.8
	sv.add_child(env)
	var spin := Node3D.new()
	sv.add_child(spin)
	var is_page := str(c[0]).is_empty()
	var m: Node3D = _page_model() if is_page else FindsScript.model(str(c[0]))
	spin.add_child(m)
	# fit whatever it is into the little window
	var box := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var gi := mi as MeshInstance3D
		var b := gi.get_aabb()
		b = _xf_to(gi, m) * b
		box = b if first else box.merge(b)
		first = false
	var ext := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if ext > 0.0001:
		m.scale = Vector3.ONE * (0.2 / ext)
		m.position = -box.get_center() * m.scale.x
	var col := UIKit.vbox(2)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)
	var head := _label(18, Color(0.55, 0.25, 0.7), true)
	head.add_theme_constant_override("outline_size", 0)
	head.text = "LEDGER PAGE" if is_page else "NEW CURIO!"
	col.add_child(head)
	var name_l := _label(30, Color(0.22, 0.14, 0.08), true)
	name_l.add_theme_constant_override("outline_size", 0)
	name_l.text = str(c[1]) if is_page else _nice_name(str(c[1]))
	col.add_child(name_l)
	var sub := _label(17, Color(0.32, 0.24, 0.16))
	sub.add_theme_constant_override("outline_size", 0)
	sub.text = ("%d of %d pages   ·   read it with [L]" % [c[2], c[3]]) if is_page else ("Shelf %d of %d   ·   +%s" % [c[2], c[3], UIKit.cash(c[4])])
	col.add_child(sub)
	await get_tree().process_frame
	var vis := get_viewport().get_visible_rect().size
	var x := (vis.x - card.size.x) * 0.5
	card.position = Vector2(x, -card.size.y - 10)
	var tw := card.create_tween()
	tw.tween_property(card, "position:y", 132.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(t: float) -> void: spin.rotation.y = t * TAU * 1.5, 0.0, 1.0, 3.4)
	tw.tween_interval(2.6)
	tw.tween_property(card, "position:y", -card.size.y - 10, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(card.queue_free)
	tw.tween_callback(_next_card)
	Sfx.play("coin", null, -6.0, 0.0, "SFX", 0.8)


## A soggy folded page for the card window.
static func _page_model() -> Node3D:
	var n := Node3D.new()
	var sheet := Build.box_mesh(Vector3(0.16, 0.004, 0.21), Color(0.86, 0.8, 0.62))
	sheet.rotation = Vector3(0.9, 0.3, 0.15)
	n.add_child(sheet)
	for k in 5:
		var line := Build.box_mesh(Vector3(0.11, 0.0045, 0.006), Color(0.3, 0.22, 0.15))
		line.position = Vector3(0, 0.002, -0.07 + k * 0.03)
		sheet.add_child(line)
	return n


static func _xf_to(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## The card for whatever shop item you're looking at. Empty title hides it.
func set_tooltip(title: String, body: String = "", price: String = "") -> void:
	_tip.visible = not title.is_empty()
	if not _tip.visible:
		return
	_tip_title.text = title
	_tip_body.text = body
	_tip_price.text = price


## The prompt by the crosshair. Each [KEY] (or run of keys, "[W] or [E]")
## and the words after it make one row: keycap, then the verb. Anything before
## the first key, or a line with no keys at all, is a small note on top.
func set_hint(text: String) -> void:
	if text == _last_hint:
		return
	var was_empty := _last_hint.is_empty()
	_last_hint = text
	_hint_panel.visible = not text.is_empty()
	for c in _hint_rows.get_children():
		_hint_rows.remove_child(c)
		c.queue_free()
	if text.is_empty():
		return
	var first_key := ""
	var notes: PackedStringArray = []
	for line in text.split("\n"):
		var ms := _key_re.search_all(line)
		if ms.is_empty():
			_hint_rows.add_child(_note(line.strip_edges()))
			continue
		var head := line.substr(0, ms[0].get_start()).strip_edges().trim_suffix("·").strip_edges()
		if not head.is_empty():
			_hint_rows.add_child(_note(head))
		var keys: PackedStringArray = []
		for i in ms.size():
			keys.append(ms[i].get_string(1))
			var tail_end := ms[i + 1].get_start() if i + 1 < ms.size() else line.length()
			var tail := line.substr(ms[i].get_end(), tail_end - ms[i].get_end()).strip_edges()
			tail = tail.trim_suffix("·").strip_edges().trim_prefix("·").strip_edges()
			# "Take the wheel  ·  moored at Bonehulk Shoal": the verb, then a note
			var dot := tail.find("·")
			if dot > 0:
				notes.append(tail.substr(dot + 1).strip_edges())
				tail = tail.substr(0, dot).strip_edges()
			if tail.is_empty() or tail in ["or", "/", ",", "+", "&"]:
				continue  # more keys for the same action
			_hint_rows.add_child(_action_row(keys, tail, first_key.is_empty()))
			if first_key.is_empty():
				first_key = keys[0]
			keys = []
		if not keys.is_empty():
			_hint_rows.add_child(_action_row(keys, ""))
	for n in notes:
		_hint_rows.add_child(_note(n))
	# pop in whenever the prompt changes, a touch more if it just appeared
	_hint_panel.pivot_offset = Vector2.ZERO
	_hint_panel.scale = Vector2.ONE * (0.85 if was_empty else 0.95)
	_hint_panel.modulate.a = 0.0 if was_empty else 1.0
	var tw := _hint_panel.create_tween().set_parallel(true)
	tw.tween_property(_hint_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_hint_panel, "modulate:a", 1.0, 0.12)
	# shrink back to fit the new rows
	_hint_rows.reset_size()
	_hint_panel.reset_size()
	if not first_key.is_empty():
		Sfx.play_ui("hover", -14.0)


func _note(text: String) -> Label:
	var l := _label(17, Color(0.95, 0.93, 0.88, 0.85))
	l.text = text
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 5)
	if l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > 380.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 380.0
	return l


## One action: its key (the main one's golden and bigger), then the verb in
## shadowed type.
func _action_row(keys: PackedStringArray, verb: String, primary := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in keys:
		row.add_child(KeycapScript.new(k, primary, 56.0 if primary else 44.0))
	if not verb.is_empty():
		var l := _label(28 if primary else 23, Color(0.97, 0.95, 0.9), true)
		l.text = "  " + verb[0].to_upper() + verb.substr(1)
		l.add_theme_constant_override("outline_size", 0)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 5)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x > 420.0:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 420.0
		row.add_child(l)
	return row


## A keycap: a light key with a darker lip, the key's name on it. Mouse
## buttons and "Hold click" read as words on a wider cap.
func _make_keycap(font_size: int, key := "") -> PanelContainer:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.93, 0.92, 0.88)
	sb.border_color = Color(0.55, 0.53, 0.5)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	cap.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.add_theme_font_override("font", UIKit.heading_font())
	l.add_theme_font_size_override("font_size", font_size if key.length() <= 3 else font_size - 3)
	l.add_theme_color_override("font_color", Color(0.12, 0.11, 0.1))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = font_size * 0.9
	l.text = key.to_upper()
	cap.add_child(l)
	return cap


## The keys of whatever you're driving (see ControlsCard.set_layout).
func set_controls(layout: Dictionary) -> void:
	_controls.set_layout(layout)


## The buried piece by the crosshair (see SalvageMeter.set_state); {} hides it.
func set_salvage(state: Dictionary) -> void:
	_salvage.set_state(state)


func _rich(font_size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", font_size)
	r.add_theme_font_size_override("bold_font_size", font_size)
	r.add_theme_font_override("bold_font", UIKit.heading_font())
	r.add_theme_color_override("default_color", UIKit.TEXT)
	r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	r.add_theme_constant_override("outline_size", 6)
	return r


## Fills a rich label, turning [KEY] into inline keycaps, and sizes it to fit
## (RichTextLabel won't grow sideways on its own).
func _set_rich(r: RichTextLabel, text: String, font_size: int) -> void:
	var styled := _key_re.sub(text, "[outline_size=0][bgcolor=#ebe7de][color=#1c1a17][b] $1 [/b][/color][/bgcolor][/outline_size]", true)
	r.text = styled
	var font := r.get_theme_font("normal_font")
	var widest := 0.0
	for line in _key_re.sub(text, " $1 ", true).split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	# long ones wrap rather than run off the screen or under the bag counter
	var cap := get_viewport().get_visible_rect().size.x * 0.52
	if widest * 1.12 + 16.0 > cap:
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.custom_minimum_size.x = cap
	else:
		r.autowrap_mode = TextServer.AUTOWRAP_OFF
		r.custom_minimum_size.x = widest * 1.12 + 16.0


## Controls for whoever's at the wheel or in the crane. In the crane they sit
## on the left, clear of the dash and its load screen.
func set_crane(text: String, stalled: bool, on_left := false) -> void:
	_crane_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if on_left else Control.PRESET_CENTER_BOTTOM)
	_crane_panel.grow_horizontal = Control.GROW_DIRECTION_END if on_left else Control.GROW_DIRECTION_BOTH
	# no size of its own, so it always shrinks back to fit the text
	_crane_panel.offset_left = 20.0 if on_left else 0.0
	_crane_panel.offset_right = _crane_panel.offset_left
	_crane_panel.offset_top = -20.0 if on_left else -104.0
	_crane_panel.offset_bottom = _crane_panel.offset_top
	_set_rich(_crane_label, text, CRANE_FONT)
	_crane_panel.visible = not text.is_empty()
	_crane_label.add_theme_color_override("default_color", Color(1, 0.55, 0.45) if stalled else UIKit.TEXT)


## The helm card (see World.helm_state); an empty one hides it.
## order, speed: the top line. info: plain lines, shown muted. course: where
## she's headed. alert: anything that needs doing now. keys: the controls.
func set_helm(state: Dictionary) -> void:
	_helm_panel.visible = not state.is_empty()
	if state.is_empty():
		return
	_helm_order.text = str(state.get("order", ""))
	_helm_speed.text = str(state.get("speed", ""))
	var lines := PackedStringArray()
	var course := str(state.get("course", ""))
	if not course.is_empty():
		lines.append(course)
	for l in state.get("info", []):
		lines.append("[color=#%s]%s[/color]" % [UIKit.MUTED.to_html(), str(l)])
	var alert := str(state.get("alert", ""))
	if not alert.is_empty():
		lines.append("[color=#%s]%s[/color]" % [UIKit.ACCENT.to_html(false), _keycaps(alert)])
	_helm_body.text = "\n".join(lines)
	_helm_body.visible = not lines.is_empty()
	_helm_keys.text = _keycaps(str(state.get("keys", "")))
	_helm_keys.visible = not state.has("layout")  # drawn as real keys instead


## [KEY] marks as small inline keycaps.
func _keycaps(text: String) -> String:
	return _key_re.sub(text, "[outline_size=0][bgcolor=#ebe7de][color=#1c1a17][b] $1 [/b][/color][/bgcolor][/outline_size]", true)


## The crane's instrument cluster (see CraneGauge.set_state). pocket: the
## small one, for hands near the lift who aren't at the sticks.
func set_crane_gauge(state: Dictionary, pocket := false) -> void:
	_gauge.set_state(state, pocket)


## 0..1: how hard the edge of the screen glows red.
func set_danger(k: float) -> void:
	_danger_want = clampf(k, 0.0, 1.0)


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
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := glass_style(14.0, 8.0)
	sb.border_width_left = 3
	sb.border_color = Color(UIKit.ACCENT, 0.85)
	sb.border_width_top = 0
	sb.border_width_right = 0
	sb.border_width_bottom = 0
	p.add_theme_stylebox_override("panel", sb)
	var label := _label(16, UIKit.TEXT)
	label.add_theme_constant_override("outline_size", 0)
	label.text = Settings.filter_salty(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(340, 0)
	p.add_child(label)
	_toasts.add_child(p)
	p.modulate.a = 0.0
	var tween := p.create_tween()
	tween.tween_property(p, "modulate:a", 1.0, 0.15)
	tween.tween_interval(4.0)
	tween.tween_property(p, "modulate:a", 0.0, 0.8)
	tween.tween_callback(p.queue_free)
	while _toasts.get_child_count() > 4:
		_toasts.get_child(0).free()


func set_health(hp: int, max_hp: int) -> void:
	_health_bar.max_value = max_hp
	_health_bar.value = hp
	var k := float(hp) / maxf(max_hp, 1)
	_health_fill.bg_color = Color(0.85, 0.22, 0.18).lerp(Color(0.95, 0.75, 0.2), 0.0 if k > 0.35 else 0.5 + sin(_t * 8.0) * 0.5)


## A quick red flash over the screen.
func hurt() -> void:
	_flash.color.a = 0.35


## Bird mess on the camera. Wipes itself off over a few seconds.
func splat() -> void:
	_splats.add()


func knocked(on: bool) -> void:
	_ko.visible = on
	if on:
		_flash.color.a = 0.5


class _Splats extends Control:
	var _blobs: Array = []  # [centre, radius, age, seed]

	func add() -> void:
		var vp := get_viewport_rect().size
		# somewhere off to one side, so you can still just about see
		var side := -1.0 if randf() < 0.5 else 1.0
		var c := Vector2(vp.x * (0.5 + side * randf_range(0.12, 0.34)), vp.y * randf_range(0.18, 0.55))
		_blobs.append([c, randf_range(55.0, 85.0), 0.0, randi()])

	func _process(delta: float) -> void:
		for b in _blobs:
			b[2] += delta
		_blobs = _blobs.filter(func(b: Array) -> bool: return b[2] < 8.0)
		queue_redraw()

	func _draw() -> void:
		for b in _blobs:
			var c: Vector2 = b[0]
			var r: float = b[1]
			var age: float = b[2]
			var a := clampf(1.0 - (age - 5.0) / 3.0, 0.0, 1.0)
			var rng := RandomNumberGenerator.new()
			rng.seed = b[3]
			var white := Color(0.95, 0.95, 0.9, a)
			var grey := Color(0.72, 0.72, 0.66, a)
			# lumpy outline: a few bumps of different sizes round the edge
			var lumps := []
			for k in 7:
				lumps.append([rng.randf() * TAU, rng.randf_range(0.15, 0.45), rng.randf_range(2.0, 5.0)])
			var outline := PackedVector2Array()
			var steps := 48
			for i in steps:
				var ang := TAU * i / steps
				var rr := r
				for l in lumps:
					rr += r * float(l[1]) * pow(maxf(0.0, cos(ang - float(l[0]))), float(l[2]) * 4.0)
				outline.append(c + Vector2(cos(ang), sin(ang) * 0.85) * rr)
			# drips sliding down, drawn first so the blob sits over their tops
			for k in 4:
				var x := c.x + rng.randf_range(-0.65, 0.65) * r
				var length := minf(age * rng.randf_range(20.0, 45.0), r * 2.6)
				var w := rng.randf_range(9.0, 15.0)
				var top := c.y + r * 0.3
				draw_rect(Rect2(x - w * 0.5, top, w, length), white)
				draw_circle(Vector2(x, top + length), w * 0.62, white)
			draw_colored_polygon(outline, white)
			draw_polyline(outline + PackedVector2Array([outline[0]]), grey, 3.0, true)
			# the grey-green middle bit, and a glossy highlight
			var inner := PackedVector2Array()
			var ic := c + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.15, 0.1)) * r
			for i in 20:
				var ang := TAU * i / 20.0
				inner.append(ic + Vector2(cos(ang), sin(ang) * 0.7) * r * (0.32 + sin(ang * 3.0 + rng.randf()) * 0.06))
			draw_colored_polygon(inner, Color(0.5, 0.5, 0.36, a))
			draw_circle(c + Vector2(-0.35, -0.38) * r, r * 0.13, Color(1, 1, 1, a))
			draw_circle(c + Vector2(-0.18, -0.48) * r, r * 0.06, Color(1, 1, 1, a))
